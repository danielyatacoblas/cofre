import 'package:cofre/core/db/database.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:cofre/features/insights/presentation/home_screen.dart';
import 'package:cofre/features/ledger/data/ledger_repository.dart';
import 'package:cofre/features/ledger/presentation/budgets_screen.dart';
import 'package:cofre/features/ledger/presentation/transactions_screen.dart';
import 'package:cofre/features/ledger/presentation/tx_form_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/harness.dart';

void main() {
  testWidgets('Home shows balance and category breakdown', (tester) async {
    final db = await openTestDb(tester);
    await pumpScreen(
      tester,
      db,
      const HomeScreen(animateChart: false),
      extraRoutes: [
        GoRoute(path: '/tx/new', builder: (_, _) => const Text('NEW')),
      ],
    );
    expect(find.text('Diciembre 2026'), findsOneWidget);
    expect(find.byKey(const Key('home-balance')), findsOneWidget);
    expect(find.text('Gasto por categoría'), findsOneWidget);

    await tester.tap(find.byKey(const Key('home-add')));
    await tester.pumpAndSettle();
    expect(find.text('NEW'), findsOneWidget);
  });

  testWidgets('Home empty month shows the empty state', (tester) async {
    final db = await openTestDb(tester, demo: false);
    await pumpScreen(tester, db, const HomeScreen(animateChart: false));
    expect(find.byKey(const Key('home-empty-analytics')), findsOneWidget);
    expect(find.text('S/ 0.00'), findsWidgets);
  });

  testWidgets('Transactions list filters by category', (tester) async {
    final db = await openTestDb(tester);
    await pumpScreen(tester, db, const TransactionsScreen());
    final repo = LedgerRepository(db);
    final all = await tester.runAsync(
      () => repo.transactions((
        month: DateTime(2026, 12),
        accountId: null,
        categoryId: null,
      )),
    );
    expect(find.byType(TxTile), findsWidgets);

    await tester.tap(find.byKey(const Key('filter-category')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sueldo').last);
    await tester.pumpAndSettle();
    expect(find.byType(TxTile), findsOneWidget);
    expect(all!.length, greaterThan(1));
  });

  testWidgets('New transaction form validates and saves', (tester) async {
    final db = await openTestDb(tester, demo: false);
    await pumpScreen(
      tester,
      db,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => context.push('/tx/new'),
          child: const Text('open'),
        ),
      ),
      extraRoutes: [
        GoRoute(path: '/tx/new', builder: (_, _) => const TxFormScreen()),
      ],
      size: const Size(430, 932),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // Empty amount and no category → validation errors.
    await tester.ensureVisible(find.byKey(const Key('tx-save')));
    await tester.tap(find.byKey(const Key('tx-save')));
    await tester.pumpAndSettle();
    expect(find.text('Ingresa un monto mayor a 0'), findsOneWidget);
    expect(find.text('Elige una categoría'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('tx-amount')), '12,50');
    await tester.ensureVisible(find.byKey(const Key('tx-category')));
    await tester.tap(find.byKey(const Key('tx-category')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Comida').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('tx-merchant')),
      'Cafetería La Esquina',
    );
    await tester.ensureVisible(find.byKey(const Key('tx-save')));
    await tester.tap(find.byKey(const Key('tx-save')));
    await tester.pumpAndSettle();

    final rows = await tester.runAsync(() => db.select(db.transactions).get());
    expect(rows!.single.amountCents, -1250);
    expect(rows.single.merchant, 'Cafetería La Esquina');
    expect(rows.single.source, TxSource.manual);
    expect(find.text('open'), findsOneWidget); // popped back
  });

  testWidgets('Editing an income keeps its kind and can delete', (
    tester,
  ) async {
    final db = await openTestDb(tester);
    final income = await tester.runAsync(
      () =>
          (db.select(db.transactions)
                ..where((t) => t.amountCents.isBiggerThanValue(0))
                ..limit(1))
              .getSingle(),
    );
    await pumpScreen(
      tester,
      db,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => context.push('/tx/${income!.id}'),
          child: const Text('open'),
        ),
      ),
      extraRoutes: [
        GoRoute(
          path: '/tx/:id',
          builder: (_, s) =>
              TxFormScreen(txId: int.parse(s.pathParameters['id']!)),
        ),
      ],
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Editar movimiento'), findsOneWidget);
    expect(find.text('4200.00'), findsOneWidget);

    await tester.tap(find.byKey(const Key('tx-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-delete')));
    await tester.pumpAndSettle();
    final gone = await tester.runAsync(
      () => LedgerRepository(db).transaction(income!.id),
    );
    expect(gone, isNull);
  });

  testWidgets('Budgets: set a limit from the dialog', (tester) async {
    final db = await openTestDb(tester, demo: false);
    await pumpScreen(tester, db, const BudgetsScreen());

    final cats = await tester.runAsync(
      () => LedgerRepository(db).categories(kind: CategoryKind.expense),
    );
    final hogar = cats!.firstWhere((c) => c.name == 'Hogar');
    // The empty states come first; the tiles are further down.
    final tile = find.byKey(Key('budget-${hogar.id}'));
    await tester.scrollUntilVisible(tile, 200);
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    expect(find.textContaining('Sin límite'), findsWidgets);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('budget-input')), '300');
    await tester.tap(find.byKey(const Key('budget-save')));
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    // The "no budgets" card is gone, so the list got shorter: scroll back.
    await tester.scrollUntilVisible(find.text('Quedan S/ 300.00'), -200);
    expect(find.text('Quedan S/ 300.00'), findsOneWidget);
  });
}
