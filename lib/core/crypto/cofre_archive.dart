import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart' as hash;
import 'package:cryptography/cryptography.dart';

import 'kdf.dart';
import 'key_wrap.dart' show WrongPassphraseException;
import 'secure_random.dart';

class CorruptArchiveException implements Exception {
  const CorruptArchiveException(this.message);
  final String message;
  @override
  String toString() => 'CorruptArchiveException: $message';
}

/// `.cofre` backup file:
///
/// ```
/// "COFRE1\n" | u32 big-endian header length | header JSON | sealed
/// header = {v, createdAt, kdf, salt, sha256}
/// sealed = AES-256-GCM(key = Argon2id(passphrase, salt), aad = header bytes)
///          over a ZIP with the vault files
/// ```
///
/// GCM authenticates both the ZIP and the header (as AAD), and the SHA-256
/// of the ZIP is checked again after decryption.
class CofreArchive {
  CofreArchive._();

  static const magic = 'COFRE1\n';
  static const minPassphraseLength = 10;

  static Future<Uint8List> seal(
    Map<String, Uint8List> files,
    String passphrase, {
    KdfParams kdf = KdfParams.standard,
    DateTime? now,
  }) async {
    if (passphrase.length < minPassphraseLength) {
      throw ArgumentError('passphrase too short');
    }
    final archive = Archive();
    for (final e in files.entries) {
      archive.addFile(ArchiveFile.bytes(e.key, e.value));
    }
    final zip = Uint8List.fromList(ZipEncoder().encode(archive));
    final salt = randomBytes(16);
    final header = utf8.encode(
      jsonEncode({
        'v': 1,
        'createdAt': (now ?? DateTime.now()).toUtc().toIso8601String(),
        'kdf': kdf.toJson(),
        'salt': base64Encode(salt),
        'sha256': hash.sha256.convert(zip).toString(),
      }),
    );
    final key = await deriveKey(passphrase, salt, kdf);
    try {
      final nonce = randomBytes(12);
      final box = await AesGcm.with256bits().encrypt(
        zip,
        secretKey: SecretKey(key),
        nonce: nonce,
        aad: header,
      );
      final out = BytesBuilder(copy: false)
        ..add(ascii.encode(magic))
        ..add(_u32(header.length))
        ..add(header)
        ..add(box.concatenation());
      return out.toBytes();
    } finally {
      wipe(key);
    }
  }

  /// Throws [WrongPassphraseException] or [CorruptArchiveException].
  static Future<Map<String, Uint8List>> open(
    Uint8List bytes,
    String passphrase,
  ) async {
    final m = ascii.encode(magic);
    if (bytes.length < m.length + 4 ||
        !constantTimeEquals(bytes.sublist(0, m.length), m)) {
      throw const CorruptArchiveException('Not a .cofre file');
    }
    var at = m.length;
    final headerLen = ByteData.sublistView(bytes, at, at + 4).getUint32(0);
    at += 4;
    if (headerLen > 4096 || at + headerLen > bytes.length) {
      throw const CorruptArchiveException('Bad header length');
    }
    final header = bytes.sublist(at, at + headerLen);
    at += headerLen;
    final Map<String, Object?> json;
    try {
      json = (jsonDecode(utf8.decode(header)) as Map).cast<String, Object?>();
    } on FormatException {
      throw const CorruptArchiveException('Bad header');
    }
    if (json['v'] != 1) {
      throw CorruptArchiveException('Unsupported version ${json['v']}');
    }
    final KdfParams kdf;
    final Uint8List salt;
    try {
      kdf = KdfParams.fromJson((json['kdf']! as Map).cast<String, Object?>());
      salt = base64Decode(json['salt']! as String);
      if (salt.length != 16 || json['sha256'] is! String) {
        throw const FormatException('bad salt or hash');
      }
    } on Object catch (e) {
      if (e is CorruptArchiveException) rethrow;
      throw CorruptArchiveException('Bad header: $e');
    }
    final key = await deriveKey(passphrase, salt, kdf);
    final Uint8List zip;
    try {
      final box = SecretBox.fromConcatenation(
        bytes.sublist(at),
        nonceLength: 12,
        macLength: 16,
      );
      zip = Uint8List.fromList(
        await AesGcm.with256bits().decrypt(
          box,
          secretKey: SecretKey(key),
          aad: header,
        ),
      );
    } on SecretBoxAuthenticationError {
      throw const WrongPassphraseException();
    } on ArgumentError {
      throw const CorruptArchiveException('Truncated file');
    } finally {
      wipe(key);
    }
    final digest = hash.sha256.convert(zip).toString();
    if (digest != json['sha256']) {
      throw const CorruptArchiveException('SHA-256 mismatch');
    }
    final archive = ZipDecoder().decodeBytes(zip);
    return {
      for (final f in archive.files)
        if (f.isFile) f.name: Uint8List.fromList(f.content),
    };
  }

  static Uint8List _u32(int v) =>
      (ByteData(4)..setUint32(0, v)).buffer.asUint8List();
}
