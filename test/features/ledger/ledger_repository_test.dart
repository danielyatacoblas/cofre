import 'package:cofre/core/db/database.dart';
import 'package:cofre/features/ledger/data/ledger_repository.dart';
import 'package:cofre/features/ledger/data/seed.dart';
import 'package:cofre/features/ledger/domain/ledger_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late LedgerRepository repo;
  late int cash;
  late int bank;
  late Map<String, int> cat;

  setUp(() async {
    db = AppDatabase.memory();
    repo = LedgerRepository(db);
    await seedDefaults(db);
    final accounts = await repo.watchAccounts().first;
    cash = accounts[0].id;
    bank = accounts[1].id;
    cat = {for (final c in await repo.categories()) c.name: c.id};
  });

  tearDown(() => db.close());

  final dec = DateTime(2026, 12);

  test('seedDefaults is idempotent', () async {
    await seedDefaults(db);
    expect(await repo.categories(), hasLength(10));
    expect(await repo.watchAccounts().first, hasLength(2));
  });

  test('expense amounts are stored negative, income positive', () async {
    final e = await repo.addTransaction(
      accountId: cash,
      categoryId: cat['Comida']!,
      amountCents: 1250,
      date: DateTime(2026, 12, 2),
    );
    final i = await repo.addTransaction(
      accountId: bank,
      categoryId: cat['Sueldo']!,
      amountCents: 300000,
      date: DateTime(2026, 12, 1),
    );
    expect((await repo.transaction(e))!.amountCents, -1250);
    expect((await repo.transaction(i))!.amountCents, 300000);
  });

  test('rejects zero or negative amounts', () async {
    expect(
      () => repo.addTransaction(
        accountId: cash,
        categoryId: cat['Comida']!,
        amountCents: 0,
        date: dec,
      ),
      throwsArgumentError,
    );
  });

  test('update and delete', () async {
    final id = await repo.addTransaction(
      accountId: cash,
      categoryId: cat['Comida']!,
      amountCents: 1000,
      date: DateTime(2026, 12, 2),
      merchant: '  Cafetería  ',
    );
    expect((await repo.transaction(id))!.merchant, 'Cafetería');

    await repo.updateTransaction(
      id: id,
      accountId: bank,
      categoryId: cat['Otros ingresos']!,
      amountCents: 500,
      date: DateTime(2026, 12, 3),
      merchant: '',
    );
    final tx = (await repo.transaction(id))!;
    expect(tx.amountCents, 500);
    expect(tx.accountId, bank);
    expect(tx.merchant, isNull);

    await repo.deleteTransaction(id);
    expect(await repo.transaction(id), isNull);
  });

  test('filters by month, account and category', () async {
    Future<void> add(int acc, String c, int cents, DateTime d) =>
        repo.addTransaction(
          accountId: acc,
          categoryId: cat[c]!,
          amountCents: cents,
          date: d,
        );
    await add(cash, 'Comida', 100, DateTime(2026, 12, 1));
    await add(bank, 'Comida', 200, DateTime(2026, 12, 31, 23, 59));
    await add(cash, 'Transporte', 300, DateTime(2026, 12, 15));
    await add(cash, 'Comida', 400, DateTime(2026, 11, 30));
    await add(cash, 'Comida', 500, DateTime(2027, 1, 1));

    final all = await repo.watchTransactions((
      month: dec,
      accountId: null,
      categoryId: null,
    )).first;
    expect(all.map((t) => -t.tx.amountCents), [200, 300, 100]);

    final cashOnly = await repo.watchTransactions((
      month: dec,
      accountId: cash,
      categoryId: null,
    )).first;
    expect(cashOnly, hasLength(2));

    final food = await repo.watchTransactions((
      month: dec,
      accountId: null,
      categoryId: cat['Comida'],
    )).first;
    expect(food, hasLength(2));
    expect(food.first.category.name, 'Comida');
    expect(food.first.account.name, 'Cuenta sueldo');
  });

  test('month summary aggregates by category, largest first', () async {
    await repo.addTransaction(
      accountId: bank,
      categoryId: cat['Sueldo']!,
      amountCents: 100000,
      date: DateTime(2026, 12, 1),
    );
    for (final (c, cents) in [
      ('Comida', 1500),
      ('Transporte', 9000),
      ('Comida', 2500),
    ]) {
      await repo.addTransaction(
        accountId: cash,
        categoryId: cat[c]!,
        amountCents: cents,
        date: DateTime(2026, 12, 5),
      );
    }
    final s = await repo.watchMonthSummary(dec).first;
    expect(s.incomeCents, 100000);
    expect(s.expenseCents, 13000);
    expect(s.balanceCents, 87000);
    expect(s.byCategory.map((c) => c.category.name), ['Transporte', 'Comida']);
    expect(s.byCategory.last.totalCents, 4000);
  });

  test('account balance includes opening balance', () async {
    final id = await repo.addAccount(
      name: 'Ahorros',
      kind: AccountKind.bank,
      openingBalanceCents: 10000,
    );
    await repo.addTransaction(
      accountId: id,
      categoryId: cat['Comida']!,
      amountCents: 2500,
      date: dec,
    );
    expect(await repo.accountBalance(id), 7500);
  });

  test('budgets: upsert, progress, clear', () async {
    await repo.setBudget(cat['Comida']!, DateTime(2026, 12, 20), 10000);
    await repo.setBudget(cat['Comida']!, dec, 5000); // upsert
    await repo.addTransaction(
      accountId: cash,
      categoryId: cat['Comida']!,
      amountCents: 4500,
      date: DateTime(2026, 12, 3),
    );

    var list = await repo.budgets(dec);
    final food = list.first;
    expect(food.category.name, 'Comida');
    expect(food.limitCents, 5000);
    expect(food.spentCents, 4500);
    expect(food.status, BudgetStatus.warning);
    expect(list.where((b) => b.limitCents != null), hasLength(1));
    // Income categories never appear.
    expect(list.any((b) => b.category.name == 'Sueldo'), isFalse);

    await repo.clearBudget(cat['Comida']!, dec);
    list = await repo.budgets(dec);
    expect(list.every((b) => b.limitCents == null), isTrue);
  });

  test('watchBudgets re-emits when a transaction is added', () async {
    await repo.setBudget(cat['Ocio']!, dec, 1000);
    final emissions = <int>[];
    final sub = repo
        .watchBudgets(dec)
        .listen(
          (l) => emissions.add(
            l.firstWhere((b) => b.category.id == cat['Ocio']).spentCents,
          ),
        );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await repo.addTransaction(
      accountId: cash,
      categoryId: cat['Ocio']!,
      amountCents: 1200,
      date: DateTime(2026, 12, 9),
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await sub.cancel();
    expect(emissions.first, 0);
    expect(emissions.last, 1200);
  });

  test('demo data is fictional and deterministic', () async {
    await seedDemoData(db, now: DateTime(2026, 12, 3));
    final s = await repo.watchMonthSummary(dec).first;
    expect(s.incomeCents, 420000);
    expect(s.expenseCents, greaterThan(0));
    final budgets = await repo.budgets(dec);
    expect(budgets.where((b) => b.limitCents != null), hasLength(4));
  });
}
