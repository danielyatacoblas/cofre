import 'package:flutter/foundation.dart';

import '../../../core/platform/text_recognizer.dart';
import 'image_sanitizer.dart';
import 'receipt_parser.dart';

/// Everything the review screen needs. Nothing is saved yet.
class ReceiptScan {
  const ReceiptScan({
    required this.image,
    required this.ocrText,
    required this.ocrMs,
    required this.parsed,
  });

  /// Sanitized JPEG (no EXIF).
  final Uint8List image;
  final String ocrText;
  final int ocrMs;
  final ParsedReceipt parsed;
}

class UnreadableImageException implements Exception {
  const UnreadableImageException();
}

/// Photo → sanitized JPEG → on-device OCR → rule-based parse.
class ReceiptService {
  ReceiptService({
    required this.recognizer,
    this.parser = const ReceiptParser(),
    this.sanitize = _sanitizeInIsolate,
  });

  /// Pure-Dart JPEG decoding is slow: keep it off the UI thread.
  static Future<Uint8List?> _sanitizeInIsolate(Uint8List bytes) =>
      compute(sanitizeReceiptImage, bytes);

  final TextRecognizer recognizer;
  final ReceiptParser parser;
  final Future<Uint8List?> Function(Uint8List) sanitize;

  Future<ReceiptScan> process(Uint8List photo, {DateTime? now}) async {
    final clean = await sanitize(photo);
    if (clean == null) throw const UnreadableImageException();
    final ocr = await recognizer.recognize(clean);
    return ReceiptScan(
      image: clean,
      ocrText: ocr.text,
      ocrMs: ocr.elapsedMs,
      parsed: parser.parse(ocr.text, now: now),
    );
  }
}
