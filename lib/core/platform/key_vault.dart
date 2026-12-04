import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The hardware-held copy of the DEK can no longer be read: biometrics
/// changed, the Keystore entry was wiped, or a backup was restored on a new
/// device. The vault must be recovered with the recovery phrase.
class KeyInvalidatedException implements Exception {
  const KeyInvalidatedException([this.detail]);
  final String? detail;
  @override
  String toString() => 'KeyInvalidatedException($detail)';
}

/// The user cancelled the system authentication prompt.
class KeyAccessCancelledException implements Exception {
  const KeyAccessCancelledException();
}

/// Too many failed biometric attempts; try again later. Not an invalid key.
class KeyAccessLockedOutException implements Exception {
  const KeyAccessLockedOutException();
}

/// Stores the database key (DEK) in Android Keystore / iOS Keychain.
abstract interface class KeyVault {
  /// True when reading the key itself shows the system biometric/credential
  /// prompt, so no extra `BiometricGate` prompt is needed.
  bool get authOnRead;

  /// Returns null if no key is stored. Throws [KeyInvalidatedException] if a
  /// key exists but cannot be decrypted, and [KeyAccessCancelledException]
  /// if the user dismissed the prompt.
  Future<Uint8List?> readKey();

  Future<void> writeKey(Uint8List key);

  Future<void> deleteKey();
}

class SecureStorageKeyVault implements KeyVault {
  SecureStorageKeyVault({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(aOptions: _android, iOptions: _ios);

  static const _keyName = 'cofre.dek.v1';

  /// Keystore AES key that requires user authentication for every read.
  /// `resetOnError: false` so a broken key surfaces as an error instead of
  /// silently wiping storage.
  static const _android = AndroidOptions.biometric(
    enforceBiometrics: true,
    requireBiometricsPerOperation: true,
    resetOnError: false,
    biometricPromptTitle: 'Abrir Cofre',
    biometricPromptSubtitle: 'Confirma que eres tú',
    storageNamespace: 'cofre_vault',
  );

  /// Keychain item bound to the current biometric set or the device
  /// passcode, never synced and never restored to another device.
  static const _ios = IOSOptions(
    accessibility: KeychainAccessibility.passcode,
    accessControlFlags: [
      AccessControlFlag.biometryCurrentSet,
      AccessControlFlag.or,
      AccessControlFlag.devicePasscode,
    ],
  );

  final FlutterSecureStorage _storage;

  @override
  bool get authOnRead => true;

  @override
  Future<Uint8List?> readKey() async {
    String? value;
    try {
      value = await _storage.read(key: _keyName);
    } on PlatformException catch (e) {
      final msg = '${e.code} ${e.message}'.toLowerCase();
      if (msg.contains('cancel')) throw const KeyAccessCancelledException();
      if (msg.contains('lockout') || msg.contains('locked out')) {
        throw const KeyAccessLockedOutException();
      }
      throw KeyInvalidatedException(e.code);
    }
    return value == null ? null : base64Decode(value);
  }

  @override
  Future<void> writeKey(Uint8List key) async {
    await _storage.write(key: _keyName, value: base64Encode(key));
  }

  @override
  Future<void> deleteKey() async {
    try {
      await _storage.delete(key: _keyName);
    } on PlatformException {
      // Nothing to delete or the entry is already unusable.
    }
  }
}
