import 'dart:async';

import 'package:drift/drift.dart';

import '../../../core/db/database.dart';
import '../domain/ledger_models.dart';

/// Accounts, categories, transactions and budgets on top of drift.
class LedgerRepository {
  LedgerRepository(this.db);
  final AppDatabase db;

  // ---------------------------------------------------------------- accounts

  Stream<List<AccountRow>> watchAccounts() =>
      (db.select(db.accounts)
            ..where((a) => a.archived.equals(false))
            ..orderBy([(a) => OrderingTerm.asc(a.id)]))
          .watch();

  Future<int> addAccount({
    required String name,
    required AccountKind kind,
    String currency = 'PEN',
    int openingBalanceCents = 0,
  }) => db
      .into(db.accounts)
      .insert(
        AccountsCompanion.insert(
          name: name,
          kind: kind,
          currency: currency,
          openingBalanceCents: Value(openingBalanceCents),
        ),
      );

  /// Opening balance plus every transaction in the account.
  Future<int> accountBalance(int accountId) async {
    final account = await (db.select(
      db.accounts,
    )..where((a) => a.id.equals(accountId))).getSingle();
    final sum = db.transactions.amountCents.sum();
    final row =
        await (db.selectOnly(db.transactions)
              ..addColumns([sum])
              ..where(db.transactions.accountId.equals(accountId)))
            .getSingle();
    return account.openingBalanceCents + (row.read(sum) ?? 0);
  }

  // -------------------------------------------------------------- categories

  Stream<List<CategoryRow>> watchCategories({CategoryKind? kind}) {
    final q = db.select(db.categories)
      ..orderBy([(c) => OrderingTerm.asc(c.name)]);
    if (kind != null) q.where((c) => c.kind.equalsValue(kind));
    return q.watch();
  }

  Future<List<CategoryRow>> categories({CategoryKind? kind}) {
    final q = db.select(db.categories)
      ..orderBy([(c) => OrderingTerm.asc(c.name)]);
    if (kind != null) q.where((c) => c.kind.equalsValue(kind));
    return q.get();
  }

  Future<int> addCategory({
    required String name,
    required String icon,
    required int color,
    required CategoryKind kind,
  }) => db
      .into(db.categories)
      .insert(
        CategoriesCompanion.insert(
          name: name,
          icon: icon,
          color: color,
          kind: kind,
        ),
      );

  // ------------------------------------------------------------ transactions

  /// Saves a transaction. [amountCents] is positive; the sign comes from the
  /// category kind (expense → negative).
  Future<int> addTransaction({
    required int accountId,
    required int categoryId,
    required int amountCents,
    required DateTime date,
    String? merchant,
    String? note,
    TxSource source = TxSource.manual,
    int? receiptId,
  }) async {
    final signed = await _signed(categoryId, amountCents);
    return db
        .into(db.transactions)
        .insert(
          TransactionsCompanion.insert(
            accountId: accountId,
            categoryId: categoryId,
            amountCents: signed,
            date: date,
            merchant: Value(_clean(merchant)),
            note: Value(_clean(note)),
            source: source,
            receiptId: Value(receiptId),
          ),
        );
  }

  Future<void> updateTransaction({
    required int id,
    required int accountId,
    required int categoryId,
    required int amountCents,
    required DateTime date,
    String? merchant,
    String? note,
  }) async {
    final signed = await _signed(categoryId, amountCents);
    await (db.update(db.transactions)..where((t) => t.id.equals(id))).write(
      TransactionsCompanion(
        accountId: Value(accountId),
        categoryId: Value(categoryId),
        amountCents: Value(signed),
        date: Value(date),
        merchant: Value(_clean(merchant)),
        note: Value(_clean(note)),
      ),
    );
  }

  Future<void> deleteTransaction(int id) =>
      (db.delete(db.transactions)..where((t) => t.id.equals(id))).go();

  Future<TxRow?> transaction(int id) => (db.select(
    db.transactions,
  )..where((t) => t.id.equals(id))).getSingleOrNull();

  JoinedSelectStatement<HasResultSet, dynamic> _txQuery(TxFilter filter) {
    final start = monthOf(filter.month);
    final end = nextMonth(start);
    final q =
        db.select(db.transactions).join([
            innerJoin(
              db.accounts,
              db.accounts.id.equalsExp(db.transactions.accountId),
            ),
            innerJoin(
              db.categories,
              db.categories.id.equalsExp(db.transactions.categoryId),
            ),
          ])
          ..where(
            db.transactions.date.isBiggerOrEqualValue(start) &
                db.transactions.date.isSmallerThanValue(end),
          )
          ..orderBy([
            OrderingTerm.desc(db.transactions.date),
            OrderingTerm.desc(db.transactions.id),
          ]);
    if (filter.accountId != null) {
      q.where(db.transactions.accountId.equals(filter.accountId!));
    }
    if (filter.categoryId != null) {
      q.where(db.transactions.categoryId.equals(filter.categoryId!));
    }
    return q;
  }

  List<TxView> _views(List<TypedResult> rows) => [
    for (final r in rows)
      TxView(
        tx: r.readTable(db.transactions),
        account: r.readTable(db.accounts),
        category: r.readTable(db.categories),
      ),
  ];

  Stream<List<TxView>> watchTransactions(TxFilter filter) =>
      _txQuery(filter).watch().map(_views);

  Future<List<TxView>> transactions(TxFilter filter) async =>
      _views(await _txQuery(filter).get());

  Stream<MonthSummary> watchMonthSummary(DateTime month) =>
      watchTransactions((month: month, accountId: null, categoryId: null))
          .map((txs) => summarize(month, txs));

  /// Pure aggregation, unit-tested on its own.
  static MonthSummary summarize(DateTime month, List<TxView> txs) {
    var income = 0;
    var expense = 0;
    final byCat = <int, CategoryTotal>{};
    for (final t in txs) {
      final amount = t.tx.amountCents;
      if (amount >= 0) {
        income += amount;
      } else {
        expense += -amount;
        final prev = byCat[t.category.id];
        byCat[t.category.id] = CategoryTotal(
          category: t.category,
          totalCents: (prev?.totalCents ?? 0) - amount,
        );
      }
    }
    final list = byCat.values.toList()
      ..sort((a, b) => b.totalCents.compareTo(a.totalCents));
    return MonthSummary(
      month: monthOf(month),
      incomeCents: income,
      expenseCents: expense,
      byCategory: list,
    );
  }

  // ----------------------------------------------------------------- budgets

  Future<void> setBudget(int categoryId, DateTime month, int limitCents) => db
      .into(db.budgets)
      .insert(
        BudgetsCompanion.insert(
          categoryId: categoryId,
          month: monthOf(month),
          limitCents: limitCents,
        ),
        onConflict: DoUpdate(
          (_) => BudgetsCompanion(limitCents: Value(limitCents)),
          target: [db.budgets.categoryId, db.budgets.month],
        ),
      );

  Future<void> clearBudget(int categoryId, DateTime month) =>
      (db.delete(db.budgets)..where(
            (b) =>
                b.categoryId.equals(categoryId) &
                b.month.equals(monthOf(month)),
          ))
          .go();

  /// Every expense category with its limit (if any) and what was spent.
  /// Re-emits whenever budgets, transactions or categories change.
  Stream<List<BudgetProgress>> watchBudgets(DateTime month) {
    late final StreamController<List<BudgetProgress>> controller;
    StreamSubscription<Object?>? updates;
    Future<void> emit() async {
      final value = await budgets(month);
      if (!controller.isClosed) controller.add(value);
    }

    controller = StreamController(
      onListen: () {
        emit();
        updates = db
            .tableUpdates(
              TableUpdateQuery.onAllTables([
                db.budgets,
                db.transactions,
                db.categories,
              ]),
            )
            .listen((_) => emit());
      },
      onCancel: () => updates?.cancel(),
    );
    return controller.stream;
  }

  Future<List<BudgetProgress>> budgets(DateTime month) async {
    final m = monthOf(month);
    final limits = await (db.select(
      db.budgets,
    )..where((b) => b.month.equals(m))).get();
    final summary = summarize(
      m,
      await transactions((month: m, accountId: null, categoryId: null)),
    );
    final cats =
        await (db.select(db.categories)
              ..where((c) => c.kind.equalsValue(CategoryKind.expense))
              ..orderBy([(c) => OrderingTerm.asc(c.name)]))
            .get();
    final spent = {
      for (final c in summary.byCategory) c.category.id: c.totalCents,
    };
    final limitBy = {for (final b in limits) b.categoryId: b.limitCents};
    final list = [
      for (final c in cats)
        BudgetProgress(
          category: c,
          limitCents: limitBy[c.id],
          spentCents: spent[c.id] ?? 0,
        ),
    ];
    list.sort((a, b) {
      // Budgeted first, then by share used.
      if ((a.limitCents == null) != (b.limitCents == null)) {
        return a.limitCents == null ? 1 : -1;
      }
      return b.ratio.compareTo(a.ratio);
    });
    return list;
  }

  // ----------------------------------------------------------------- helpers

  Future<int> _signed(int categoryId, int amountCents) async {
    if (amountCents <= 0) {
      throw ArgumentError.value(amountCents, 'amountCents', 'must be > 0');
    }
    final cat = await (db.select(
      db.categories,
    )..where((c) => c.id.equals(categoryId))).getSingle();
    return cat.kind == CategoryKind.expense ? -amountCents : amountCents;
  }

  static String? _clean(String? s) {
    final t = s?.trim();
    return (t == null || t.isEmpty) ? null : t;
  }
}
