import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:image_picker/image_picker.dart';

import 'lock_guard.dart';

enum CaptureSource {
  /// ML Kit document scanner: crop and perspective fix. Android only, via
  /// Google Play services; the app itself needs no camera permission.
  documentScanner,

  /// System camera app through image_picker (no CAMERA permission either).
  camera,
  gallery,
}

/// Gets a receipt photo from the user.
abstract interface class ReceiptCapture {
  List<CaptureSource> get availableSources;

  /// Returns JPEG/PNG bytes, or null if the user cancelled.
  Future<Uint8List?> capture(CaptureSource source);
}

class DeviceReceiptCapture implements ReceiptCapture {
  final _picker = ImagePicker();

  @override
  List<CaptureSource> get availableSources => [
    if (!kIsWeb && Platform.isAndroid) CaptureSource.documentScanner,
    CaptureSource.camera,
    CaptureSource.gallery,
  ];

  @override
  Future<Uint8List?> capture(CaptureSource source) =>
      LockGuard.runExternal(() async {
        switch (source) {
          case CaptureSource.documentScanner:
            final scanner = DocumentScanner(
              options: DocumentScannerOptions(
                documentFormats: const {DocumentFormat.jpeg},
                mode: ScannerMode.filter,
                pageLimit: 1,
                isGalleryImport: true,
              ),
            );
            try {
              final result = await scanner.scanDocument();
              final path = result.images?.firstOrNull;
              if (path == null) return null;
              final file = File(path);
              final bytes = await file.readAsBytes();
              await file.delete().catchError((_) => file);
              return bytes;
            } finally {
              await scanner.close();
            }
          case CaptureSource.camera:
          case CaptureSource.gallery:
            final picked = await _picker.pickImage(
              source: source == CaptureSource.camera
                  ? ImageSource.camera
                  : ImageSource.gallery,
              maxWidth: 2000,
              requestFullMetadata: false,
            );
            if (picked == null) return null;
            final bytes = await picked.readAsBytes();
            if (source == CaptureSource.camera) {
              // Camera output lives in the app cache: remove the clear copy.
              await File(picked.path).delete().catchError((_) => File(''));
            }
            return bytes;
        }
      });
}
