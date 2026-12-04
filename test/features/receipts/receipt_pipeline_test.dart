import 'dart:typed_data';

import 'package:cofre/core/db/database.dart';
import 'package:cofre/core/platform/text_recognizer.dart';
import 'package:cofre/features/ledger/data/seed.dart';
import 'package:cofre/features/receipts/data/receipt_repository.dart';
import 'package:cofre/features/receipts/domain/image_sanitizer.dart';
import 'package:cofre/features/receipts/domain/receipt_parser.dart';
import 'package:cofre/features/receipts/domain/receipt_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

class FakeRecognizer implements TextRecognizer {
  FakeRecognizer(this.text);
  final String text;
  Uint8List? lastInput;

  @override
  Future<OcrResult> recognize(Uint8List jpeg) async {
    lastInput = jpeg;
    return OcrResult(text, 42);
  }
}

/// JPEG with EXIF: camera model, GPS position and an orientation tag.
Uint8List photoWithExif({int w = 40, int h = 20, int orientation = 1}) {
  final image = img.Image(width: w, height: h);
  img.fill(image, color: img.ColorRgb8(200, 200, 200));
  image.exif.imageIfd['Model'] = 'Telefono Demo';
  image.exif.imageIfd['Orientation'] = orientation;
  image.exif.gpsIfd['GPSLatitudeRef'] = 'S';
  image.exif.gpsIfd['GPSLatitude'] = [12.0, 3.0, 0.0];
  return img.encodeJpg(image);
}

void main() {
  group('sanitizeReceiptImage', () {
    test('drops EXIF (GPS, model)', () {
      final photo = photoWithExif();
      expect(jpegHasExif(photo), isTrue);
      final clean = sanitizeReceiptImage(photo)!;
      expect(jpegHasExif(clean), isFalse);
      expect(String.fromCharCodes(clean).contains('Telefono Demo'), isFalse);
      final decoded = img.decodeJpg(clean)!;
      expect(decoded.exif.isEmpty, isTrue);
    });

    test('applies orientation before dropping the tag', () {
      final clean = sanitizeReceiptImage(photoWithExif(orientation: 6))!;
      final decoded = img.decodeJpg(clean)!;
      expect((decoded.width, decoded.height), (20, 40));
    });

    test('downscales large photos keeping aspect ratio', () {
      final clean = sanitizeReceiptImage(
        photoWithExif(w: 3000, h: 1500),
        maxSide: 1600,
      )!;
      final decoded = img.decodeJpg(clean)!;
      expect((decoded.width, decoded.height), (1600, 800));
    });

    test('returns null for non-images', () {
      expect(sanitizeReceiptImage(Uint8List.fromList([1, 2, 3])), isNull);
    });
  });

  group('ReceiptService', () {
    test('sanitizes before OCR and parses the text', () async {
      final ocr = FakeRecognizer(
        'CAFETERIA LA ESQUINA\nFECHA: 28/11/2026\nTOTAL S/ 12.50',
      );
      final service = ReceiptService(
        recognizer: ocr,
        sanitize: (b) async => sanitizeReceiptImage(b),
      );
      final scan = await service.process(
        photoWithExif(),
        now: DateTime(2026, 12, 3),
      );
      expect(jpegHasExif(ocr.lastInput!), isFalse);
      expect(scan.ocrMs, 42);
      expect(scan.parsed.totalCents, 1250);
      expect(scan.parsed.date, DateTime(2026, 11, 28));
      expect(scan.parsed.merchant, 'CAFETERIA LA ESQUINA');
    });

    test('unreadable image throws', () async {
      final service = ReceiptService(
        recognizer: FakeRecognizer(''),
        sanitize: (b) async => null,
      );
      expect(
        () => service.process(Uint8List(0)),
        throwsA(isA<UnreadableImageException>()),
      );
    });
  });

  group('ReceiptRepository', () {
    late AppDatabase db;
    late ReceiptRepository repo;

    setUp(() async {
      db = AppDatabase.memory();
      await seedDefaults(db);
      repo = ReceiptRepository(db);
    });
    tearDown(() => db.close());

    Future<String> categoryName(int? id) async => (await (db.select(
      db.categories,
    )..where((c) => c.id.equals(id!))).getSingle()).name;

    test('suggests categories from merchant keywords', () async {
      expect(
        await categoryName(await repo.suggestCategory('BOTICA SALUD+')),
        'Salud',
      );
      expect(
        await categoryName(await repo.suggestCategory('Pollería Don Ernesto')),
        'Comida',
      );
      expect(
        await categoryName(await repo.suggestCategory('GRIFO ANDINO')),
        'Transporte',
      );
      expect(await repo.suggestCategory('ZAPATERIA XYZ'), isNull);
      expect(await repo.suggestCategory(null), isNull);
    });

    test('saves OCR data with or without the image', () async {
      const parsed = ParsedReceipt(
        totalCents: 990,
        date: null,
        merchant: 'BODEGA',
        totalConfidence: 0.9,
        dateConfidence: 0,
        merchantConfidence: 0.7,
      );
      final a = await repo.save(ocrText: 'x', parsed: parsed, ocrMs: 120);
      final b = await repo.save(
        ocrText: 'y',
        parsed: parsed,
        ocrMs: 80,
        image: Uint8List.fromList([1, 2, 3]),
      );
      expect((await repo.receipt(a))!.image, isNull);
      expect((await repo.receipt(b))!.image, [1, 2, 3]);
      expect((await repo.receipt(a))!.confidence, closeTo(0.625, 1e-9));
    });
  });
}
