import 'dart:typed_data';

import 'package:cofre/core/design/design.dart';
import 'package:cofre/core/platform/receipt_capture.dart';
import 'package:cofre/features/insights/presentation/home_screen.dart';
import 'package:cofre/features/ledger/presentation/budgets_screen.dart';
import 'package:cofre/features/ledger/presentation/transactions_screen.dart';
import 'package:cofre/features/nfc/presentation/nfc_providers.dart';
import 'package:cofre/features/nfc/presentation/nfc_screen.dart';
import 'package:cofre/features/receipts/domain/receipt_service.dart';
import 'package:cofre/features/receipts/presentation/receipt_providers.dart';
import 'package:cofre/features/receipts/presentation/scan_screen.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_nfc.dart';
import '../support/harness.dart';
import 'receipts/receipt_pipeline_test.dart' show FakeRecognizer;
import 'receipts/receipt_screens_test.dart' show FakeCapture, demoJpeg;

GoRoute _marker(String path, String text) =>
    GoRoute(path: path, builder: (_, _) => Text(text));

/// Scan screen whose capture always returns [photo] and OCR reads [ocr].
List<Override> scanOverrides(
  FakeCapture capture, {
  String ocr = '',
  bool unreadable = true,
}) => [
  receiptCaptureProvider.overrideWithValue(capture),
  receiptServiceProvider.overrideWithValue(
    ReceiptService(
      recognizer: FakeRecognizer(ocr),
      sanitize: (b) async => unreadable ? null : b,
    ),
  ),
];

void main() {
  testWidgets('EmptyState shows art, texts and both actions', (tester) async {
    var primary = 0;
    var secondary = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCofreTheme(Brightness.dark),
        home: Scaffold(
          body: EmptyState(
            art: CofreArt.brokenReceipt,
            title: 'Título',
            message: 'Una línea.',
            action: EmptyStateAction('Uno', () => primary++),
            secondaryAction: EmptyStateAction('Dos', () => secondary++),
          ),
        ),
      ),
    );
    expect(find.byType(CofreIllustration), findsOneWidget);
    expect(find.text('Título'), findsOneWidget);
    expect(find.text('Una línea.'), findsOneWidget);
    await tester.tap(find.text('Uno'));
    await tester.tap(find.text('Dos'));
    expect((primary, secondary), (1, 1));
  });

  testWidgets('no transactions this month offers "Agregar gasto"', (
    tester,
  ) async {
    final db = await openTestDb(tester, demo: false);
    await pumpScreen(
      tester,
      db,
      const TransactionsScreen(),
      extraRoutes: [_marker('/tx/new', 'NEW')],
    );
    expect(find.byKey(const Key('tx-empty-month')), findsOneWidget);
    expect(find.text('Agregar gasto'), findsOneWidget);
    await tester.tap(find.byKey(const Key('tx-empty-add')));
    await tester.pumpAndSettle();
    expect(find.text('NEW'), findsOneWidget);
  });

  testWidgets('empty states fit a small phone with text at 200 %', (
    tester,
  ) async {
    final db = await openTestDb(tester, demo: false);
    await pumpScreen(
      tester,
      db,
      const TransactionsScreen(),
      size: const Size(360, 690),
      textScaler: const TextScaler.linear(2),
    );
    expect(find.byKey(const Key('tx-empty-month')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('filters with no results offer "Quitar filtros"', (tester) async {
    final db = await openTestDb(tester, demo: false);
    await pumpScreen(tester, db, const TransactionsScreen());
    await tester.tap(find.byKey(const Key('filter-category')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Comida').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tx-empty-filtered')), findsOneWidget);

    await tester.tap(find.byKey(const Key('tx-clear-filters')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tx-empty-filtered')), findsNothing);
    expect(find.byKey(const Key('tx-empty-month')), findsOneWidget);
  });

  testWidgets('no budgets offers "Crear presupuesto"; no data, no chart', (
    tester,
  ) async {
    final db = await openTestDb(tester, demo: false);
    await pumpScreen(tester, db, const BudgetsScreen());
    expect(find.byKey(const Key('analytics-empty')), findsOneWidget);
    expect(find.byKey(const Key('budgets-empty')), findsOneWidget);
    expect(find.byType(RingsChart), findsNothing);

    await tester.ensureVisible(find.byKey(const Key('budget-create')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('budget-create')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('budget-input')), '300');
    await tester.tap(find.byKey(const Key('budget-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('budgets-empty')), findsNothing);
  });

  testWidgets('home without spending shows the analytics empty state', (
    tester,
  ) async {
    final db = await openTestDb(tester, demo: false);
    await pumpScreen(
      tester,
      db,
      const HomeScreen(animateChart: false),
      extraRoutes: [_marker('/tx/new', 'NEW')],
    );
    await tester.ensureVisible(find.byKey(const Key('home-empty-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-empty-add')));
    await tester.pumpAndSettle();
    expect(find.text('NEW'), findsOneWidget);
  });

  testWidgets('no NFC templates offers "Crear etiqueta"', (tester) async {
    final db = await openTestDb(tester, demo: false);
    await pumpScreen(
      tester,
      db,
      const NfcScreen(),
      extraRoutes: [_marker('/nfc/new', 'NEW TAG')],
      overrides: [nfcTagServiceProvider.overrideWithValue(FakeNfcService())],
    );
    expect(find.byKey(const Key('nfc-empty')), findsOneWidget);
    await tester.tap(find.byKey(const Key('nfc-empty-create')));
    await tester.pumpAndSettle();
    expect(find.text('NEW TAG'), findsOneWidget);
  });

  group('scan failure', () {
    testWidgets('unreadable photo: retry runs the same source again', (
      tester,
    ) async {
      final db = await openTestDb(tester, demo: false);
      final capture = FakeCapture(Uint8List.fromList([1, 2]));
      await pumpScreen(
        tester,
        db,
        const ScanScreen(),
        overrides: scanOverrides(capture),
      );
      await tester.tap(find.byKey(const Key('scan-gallery')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('scan-error')), findsOneWidget);
      expect(find.text('Registrar a mano'), findsOneWidget);

      await tester.tap(find.byKey(const Key('scan-retry')));
      await tester.pumpAndSettle();
      expect(capture.calls, [CaptureSource.gallery, CaptureSource.gallery]);
      expect(find.byKey(const Key('scan-error')), findsOneWidget);
    });

    testWidgets('nothing read on the receipt shows the error state', (
      tester,
    ) async {
      final db = await openTestDb(tester, demo: false);
      await pumpScreen(
        tester,
        db,
        const ScanScreen(),
        extraRoutes: [_marker('/scan/review', 'REVIEW')],
        overrides: scanOverrides(
          FakeCapture(demoJpeg()),
          ocr: '  ',
          unreadable: false,
        ),
      );
      await tester.tap(find.byKey(const Key('scan-camera')));
      await tester.pumpAndSettle();
      expect(find.text('REVIEW'), findsNothing);
      expect(find.text('No encontramos texto en la foto.'), findsOneWidget);
    });
  });
}
