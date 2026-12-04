import 'dart:typed_data';

import 'package:cofre/core/db/database.dart';
import 'package:cofre/core/platform/receipt_capture.dart';
import 'package:cofre/features/receipts/domain/receipt_parser.dart';
import 'package:cofre/features/receipts/domain/receipt_service.dart';
import 'package:cofre/features/receipts/presentation/receipt_providers.dart';
import 'package:cofre/features/receipts/presentation/review_screen.dart';
import 'package:cofre/features/receipts/presentation/scan_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

import '../../support/harness.dart';
import 'receipt_pipeline_test.dart' show FakeRecognizer;

class FakeCapture implements ReceiptCapture {
  FakeCapture(this.result);
  final Uint8List? result;
  final calls = <CaptureSource>[];

  @override
  List<CaptureSource> get availableSources => CaptureSource.values;

  @override
  Future<Uint8List?> capture(CaptureSource source) async {
    calls.add(source);
    return result;
  }
}

Uint8List demoJpeg() {
  final image = img.Image(width: 60, height: 90);
  img.fill(image, color: img.ColorRgb8(240, 240, 235));
  return img.encodeJpg(image);
}

ReceiptScan demoScan({ParsedReceipt? parsed}) => ReceiptScan(
  image: demoJpeg(),
  ocrText: 'BOTICA BIENESTAR\nTOTAL S/ 23.90',
  ocrMs: 312,
  parsed:
      parsed ??
      ParsedReceipt(
        totalCents: 2390,
        date: DateTime(2026, 12, 1),
        merchant: 'BOTICA BIENESTAR',
        totalConfidence: 0.9,
        dateConfidence: 0.9,
        merchantConfidence: 0.4,
      ),
);

Future<void> pumpReview(
  WidgetTester tester,
  AppDatabase db,
  ReceiptScan scan, {
  Brightness brightness = Brightness.light,
}) => pumpScreen(
  tester,
  db,
  ReceiptReviewScreen(scan: scan),
  size: const Size(430, 1400),
  brightness: brightness,
  extraRoutes: [GoRoute(path: '/tx', builder: (_, _) => const Text('LIST'))],
);

void main() {
  testWidgets('Review prefills fields and flags low confidence', (
    tester,
  ) async {
    final db = await openTestDb(tester, demo: false);
    await pumpReview(tester, db, demoScan());
    await tester.pumpAndSettle();

    expect(find.text('23.90'), findsOneWidget);
    expect(find.text('BOTICA BIENESTAR'), findsOneWidget);
    // Merchant confidence 0.4 → flagged; total 0.9 → read OK.
    expect(find.text('Revisa este dato'), findsOneWidget);
    expect(find.text('Leído del recibo'), findsOneWidget);
    // Category suggested from the "botica" rule.
    expect(find.text('Salud'), findsOneWidget);
  });

  testWidgets('Missing total must be typed before saving', (tester) async {
    final db = await openTestDb(tester, demo: false);
    await pumpReview(
      tester,
      db,
      demoScan(parsed: const ParsedReceipt(merchant: 'BODEGA EL SOL')),
    );
    await tester.pumpAndSettle();
    expect(find.text('No se leyó: complétalo'), findsOneWidget);
    await tester.tap(find.byKey(const Key('review-save')));
    await tester.pumpAndSettle();
    expect(find.text('Ingresa el total del recibo'), findsOneWidget);
  });

  testWidgets('Save stores an OCR transaction, photo discarded by default', (
    tester,
  ) async {
    final db = await openTestDb(tester, demo: false);
    await pumpReview(tester, db, demoScan());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('review-save')));
    await tester.pumpAndSettle();

    final txs = await tester.runAsync(() => db.select(db.transactions).get());
    final receipts = await tester.runAsync(() => db.select(db.receipts).get());
    final metrics = await tester.runAsync(() => db.select(db.metrics).get());
    expect(txs!.single.source, TxSource.ocr);
    expect(txs.single.amountCents, -2390);
    expect(txs.single.receiptId, receipts!.single.id);
    expect(receipts.single.image, isNull);
    expect(metrics!.single.kind, 'ocr_ms');
    expect(find.text('LIST'), findsOneWidget);
  });

  testWidgets('Keeping the photo stores it inside the vault', (tester) async {
    final db = await openTestDb(tester, demo: false);
    await pumpReview(tester, db, demoScan());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('review-keep-image')));
    await tester.tap(find.byKey(const Key('review-save')));
    await tester.pumpAndSettle();
    final receipts = await tester.runAsync(() => db.select(db.receipts).get());
    expect(receipts!.single.image, isNotEmpty);
  });

  group('Scan screen', () {
    Future<void> pumpScan(
      WidgetTester tester,
      AppDatabase db,
      FakeCapture capture,
      FakeRecognizer ocr,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...dbOverrides(db),
            receiptCaptureProvider.overrideWithValue(capture),
            receiptServiceProvider.overrideWithValue(
              ReceiptService(
                recognizer: ocr,
                sanitize: (b) async => b.length < 10 ? null : b,
              ),
            ),
          ],
          child: MaterialApp.router(
            routerConfig: GoRouter(
              routes: [
                GoRoute(path: '/', builder: (_, _) => const ScanScreen()),
                GoRoute(
                  path: '/scan/review',
                  builder: (_, s) =>
                      Text('REVIEW ${(s.extra! as ReceiptScan).ocrMs}'),
                ),
                GoRoute(
                  path: '/tx/new',
                  builder: (_, _) => const Text('MANUAL'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('capture → OCR → review', (tester) async {
      final db = await openTestDb(tester, demo: false);
      final capture = FakeCapture(demoJpeg());
      await pumpScan(tester, db, capture, FakeRecognizer('TOTAL 5.00'));
      await tester.tap(find.byKey(const Key('scan-camera')));
      await tester.pumpAndSettle();
      expect(capture.calls, [CaptureSource.camera]);
      expect(find.text('REVIEW 42'), findsOneWidget);
    });

    testWidgets('cancel stays on the screen', (tester) async {
      final db = await openTestDb(tester, demo: false);
      await pumpScan(tester, db, FakeCapture(null), FakeRecognizer(''));
      await tester.tap(find.byKey(const Key('scan-gallery')));
      await tester.pumpAndSettle();
      expect(find.text('Escanear recibo'), findsOneWidget);
      expect(find.byKey(const Key('scan-error')), findsNothing);
    });

    testWidgets('unreadable image offers manual entry', (tester) async {
      final db = await openTestDb(tester, demo: false);
      await pumpScan(
        tester,
        db,
        FakeCapture(Uint8List.fromList([1, 2])),
        FakeRecognizer(''),
      );
      await tester.tap(find.byKey(const Key('scan-documentScanner')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('scan-error')), findsOneWidget);
      await tester.tap(find.byKey(const Key('scan-manual')));
      await tester.pumpAndSettle();
      expect(find.text('MANUAL'), findsOneWidget);
    });
  });
}
