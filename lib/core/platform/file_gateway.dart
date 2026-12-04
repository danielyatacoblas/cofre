import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import 'lock_guard.dart';

/// System file dialogs (Storage Access Framework / Files app). Cofre never
/// picks a location itself: the user decides where a backup goes.
abstract interface class FileGateway {
  /// Returns false if the user cancelled.
  Future<bool> save(String fileName, Uint8List bytes, {String mimeType});

  /// Returns null if the user cancelled.
  Future<Uint8List?> pick();
}

class SystemFileGateway implements FileGateway {
  @override
  Future<bool> save(
    String fileName,
    Uint8List bytes, {
    String mimeType = 'application/octet-stream',
  }) => LockGuard.runExternal(() async {
    final uri = await FilePicker.saveFile(
      fileName: fileName,
      bytes: bytes,
      mimeType: mimeType,
    );
    return uri != null;
  });

  @override
  Future<Uint8List?> pick() => LockGuard.runExternal(() async {
    final files = await FilePicker.pickFiles();
    if (files.isEmpty) return null;
    return files.first.readAsBytes();
  });
}
