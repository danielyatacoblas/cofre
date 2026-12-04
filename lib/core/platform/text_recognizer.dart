import 'dart:io';
import 'dart:typed_data';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart'
    as mlkit;
import 'package:path_provider/path_provider.dart';

class OcrResult {
  const OcrResult(this.text, this.elapsedMs);
  final String text;
  final int elapsedMs;
}

/// On-device OCR. No image or text ever leaves the phone.
abstract interface class TextRecognizer {
  Future<OcrResult> recognize(Uint8List jpeg);
}

class MlKitTextRecognizer implements TextRecognizer {
  @override
  Future<OcrResult> recognize(Uint8List jpeg) async {
    // ML Kit reads from a file; use a temp file and delete it right after.
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}${Platform.pathSeparator}ocr_${DateTime.now().microsecondsSinceEpoch}.jpg',
    );
    final recognizer = mlkit.TextRecognizer(
      script: mlkit.TextRecognitionScript.latin,
    );
    try {
      await file.writeAsBytes(jpeg, flush: true);
      final sw = Stopwatch()..start();
      final result = await recognizer.processImage(
        mlkit.InputImage.fromFilePath(file.path),
      );
      return OcrResult(result.text, sw.elapsedMilliseconds);
    } finally {
      await recognizer.close();
      if (await file.exists()) await file.delete();
    }
  }
}
