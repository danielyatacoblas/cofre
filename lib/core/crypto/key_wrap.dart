import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import 'kdf.dart';
import 'secure_random.dart';

/// Thrown when a passphrase does not unwrap a key (wrong phrase or tampering).
class WrongPassphraseException implements Exception {
  const WrongPassphraseException();
  @override
  String toString() => 'WrongPassphraseException';
}

final _aes = AesGcm.with256bits();

/// Encrypts [plain] with AES-256-GCM. Output: nonce(12) | ciphertext | mac(16).
Future<Uint8List> aesGcmEncrypt(List<int> plain, List<int> key) async {
  final nonce = randomBytes(12);
  final box = await _aes.encrypt(
    plain,
    secretKey: SecretKey(key),
    nonce: nonce,
  );
  return Uint8List.fromList(box.concatenation());
}

/// Inverse of [aesGcmEncrypt]. Throws [WrongPassphraseException] on bad MAC.
Future<Uint8List> aesGcmDecrypt(List<int> sealed, List<int> key) async {
  if (sealed.length < 12 + 16) throw const WrongPassphraseException();
  final box = SecretBox.fromConcatenation(
    sealed,
    nonceLength: 12,
    macLength: 16,
  );
  try {
    final clear = await _aes.decrypt(box, secretKey: SecretKey(key));
    return Uint8List.fromList(clear);
  } on SecretBoxAuthenticationError {
    throw const WrongPassphraseException();
  }
}

/// A data-encryption key wrapped with a passphrase-derived key.
class WrappedKey {
  const WrappedKey({
    required this.kdf,
    required this.salt,
    required this.sealed,
  });

  final KdfParams kdf;
  final Uint8List salt;
  final Uint8List sealed;

  static Future<WrappedKey> wrap(
    Uint8List secret,
    String passphrase, {
    KdfParams kdf = KdfParams.standard,
  }) async {
    final salt = randomBytes(16);
    final kek = await deriveKey(passphrase, salt, kdf);
    try {
      final sealed = await aesGcmEncrypt(secret, kek);
      return WrappedKey(kdf: kdf, salt: salt, sealed: sealed);
    } finally {
      wipe(kek);
    }
  }

  Future<Uint8List> unwrap(String passphrase) async {
    final kek = await deriveKey(passphrase, salt, kdf);
    try {
      return await aesGcmDecrypt(sealed, kek);
    } finally {
      wipe(kek);
    }
  }

  Map<String, Object> toJson() => {
    'v': 1,
    'kdf': kdf.toJson(),
    'salt': base64Encode(salt),
    'sealed': base64Encode(sealed),
  };

  factory WrappedKey.fromJson(Map<String, Object?> json) {
    if (json['v'] != 1) {
      throw FormatException('Unsupported wrapped key version: ${json['v']}');
    }
    return WrappedKey(
      kdf: KdfParams.fromJson((json['kdf']! as Map).cast<String, Object?>()),
      salt: base64Decode(json['salt']! as String),
      sealed: base64Decode(json['sealed']! as String),
    );
  }
}
