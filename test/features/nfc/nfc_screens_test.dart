import 'package:cofre/core/db/database.dart';
import 'package:cofre/core/platform/nfc_tag_service.dart';
import 'package:cofre/features/ledger/data/ledger_repository.dart';
import 'package:cofre/features/nfc/data/nfc_repository.dart';
import 'package:cofre/features/nfc/domain/nfc_uri.dart';
import 'package:cofre/features/nfc/presentation/nfc_providers.dart';
import 'package:cofre/features/nfc/presentation/nfc_screen.dart';
import 'package:cofre/features/nfc/presentation/nfc_tap_screen.dart';
import 'package:cofre/features/nfc/presentation/nfc_template_form.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_nfc.dart';
import '../../support/harness.dart';

Future<void> pumpNfc(
  WidgetTester tester,
  AppDatabase db,
  Widget screen,
  FakeNfcService nfc, {
  List<RouteBase> extra = const [],
}) async {
  tester.view.physicalSize = const Size(430, 932) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...dbOverrides(db),
        nfcTagServiceProvider.overrideWithValue(nfc),
      ],
      child: MaterialApp.router(
        routerConfig: GoRouter(
          routes: [
            GoRoute(path: '/', builder: (_, _) => screen),
            GoRoute(path: '/done', builder: (_, _) => const Text('DONE')),
            ...extra,
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<NfcTemplateRow> addTemplate(WidgetTester tester, AppDatabase db) async {
  final ledger = LedgerRepository(db);
  final r = await tester.runAsync(() async {
    final account = (await ledger.watchAccounts().first).first.id;
    final cat = (await ledger.categories())
        .firstWhere((c) => c.name == 'Comida')
        .id;
    return NfcRepository(db).create(
      name: 'Café',
      accountId: account,
      categoryId: cat,
      amountCents: 650,
    );
  });
  return r!;
}

void main() {
  testWidgets('without NFC: banner and in-app quick add', (tester) async {
    final db = await openTestDb(tester, demo: false);
    await addTemplate(tester, db);
    await pumpNfc(
      tester,
      db,
      const NfcScreen(),
      FakeNfcService(nfcState: NfcState.unsupported),
    );
    expect(find.byKey(const Key('nfc-unavailable')), findsOneWidget);
    expect(find.byKey(const Key('nfc-read')), findsNothing);

    await tester.tap(find.byIcon(Icons.bolt));
    await tester.pumpAndSettle();
    expect(find.textContaining('registrado'), findsOneWidget);
    final txs = await tester.runAsync(() => db.select(db.transactions).get());
    expect(txs!.single.source, TxSource.nfc);
  });

  testWidgets('read tag in app registers the expense', (tester) async {
    final db = await openTestDb(tester, demo: false);
    final t = await addTemplate(tester, db);
    final nfc = FakeNfcService(nextRead: CofreTagUri.build(t.tagUuid));
    await pumpNfc(tester, db, const NfcScreen(), nfc);
    await tester.tap(find.byKey(const Key('nfc-read')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Café'), findsWidgets);
    expect(find.textContaining('registrado'), findsOneWidget);
  });

  testWidgets('foreign tag is rejected', (tester) async {
    final db = await openTestDb(tester, demo: false);
    final nfc = FakeNfcService(nextRead: 'https://example.org');
    await pumpNfc(tester, db, const NfcScreen(), nfc);
    await tester.tap(find.byKey(const Key('nfc-read')));
    await tester.pumpAndSettle();
    expect(find.text('No es una etiqueta de Cofre.'), findsOneWidget);
  });

  testWidgets('new template is saved and written to the tag', (tester) async {
    final db = await openTestDb(tester, demo: false);
    final nfc = FakeNfcService();
    await pumpNfc(
      tester,
      db,
      Builder(
        builder: (c) => TextButton(
          onPressed: () => c.push('/new'),
          child: const Text('open'),
        ),
      ),
      nfc,
      extra: [
        GoRoute(path: '/new', builder: (_, _) => const NfcTemplateFormScreen()),
      ],
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('nfc-name')), 'Café');
    await tester.enterText(find.byKey(const Key('nfc-amount')), '6.50');
    await tester.tap(find.byKey(const Key('nfc-category')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Comida').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('nfc-save')));
    await tester.pumpAndSettle();

    final rows = await tester.runAsync(() => db.select(db.nfcTemplates).get());
    expect(rows!.single.amountCents, 650);
    expect(nfc.written.single, CofreTagUri.build(rows.single.tagUuid));
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('write failure keeps the template and explains', (tester) async {
    final db = await openTestDb(tester, demo: false);
    final nfc = FakeNfcService()
      ..nextError = const NfcTagException('No se detectó ninguna etiqueta.');
    await pumpNfc(tester, db, const NfcTemplateFormScreen(), nfc);
    await tester.enterText(find.byKey(const Key('nfc-name')), 'Taxi');
    await tester.enterText(find.byKey(const Key('nfc-amount')), '10');
    await tester.tap(find.byKey(const Key('nfc-category')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transporte').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('nfc-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('nfc-status')), findsOneWidget);
    final rows = await tester.runAsync(() => db.select(db.nfcTemplates).get());
    expect(rows, hasLength(1));
  });

  testWidgets('deep link landing creates the expense once', (tester) async {
    final db = await openTestDb(tester, demo: false);
    final t = await addTemplate(tester, db);
    await pumpNfc(
      tester,
      db,
      NfcTapScreen(tagUuid: t.tagUuid, nonce: 'n-1'),
      FakeNfcService(),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tap-message')), findsOneWidget);
    expect(find.textContaining('registrado'), findsOneWidget);
    final txs = await tester.runAsync(() => db.select(db.transactions).get());
    expect(txs, hasLength(1));

    // Same read shown again (e.g. route restored after lock → unlock).
    await tester.pumpWidget(const SizedBox());
    await pumpNfc(
      tester,
      db,
      NfcTapScreen(tagUuid: t.tagUuid, nonce: 'n-1'),
      FakeNfcService(),
    );
    expect(find.text('Este toque ya se registró.'), findsOneWidget);
    final again = await tester.runAsync(() => db.select(db.transactions).get());
    expect(again, hasLength(1));
  });

  testWidgets('deep link with unknown tag is ignored', (tester) async {
    final db = await openTestDb(tester, demo: false);
    await pumpNfc(
      tester,
      db,
      const NfcTapScreen(
        tagUuid: '3f2b8c1e-9d4a-4e6f-8a1b-2c3d4e5f6a7b',
        nonce: 'n-2',
      ),
      FakeNfcService(),
    );
    await tester.pumpAndSettle();
    expect(find.text('Etiqueta desconocida: se ignoró.'), findsOneWidget);
  });
}
