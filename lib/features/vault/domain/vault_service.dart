import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../../core/crypto/kdf.dart';
import '../../../core/crypto/key_wrap.dart';
import '../../../core/crypto/recovery_phrase.dart';
import '../../../core/crypto/secure_random.dart';
import '../../../core/db/database.dart';
import '../../../core/platform/biometric_gate.dart';
import '../../../core/platform/key_vault.dart';

import 'package:flutter/services.dart' show PlatformException;

/// The device has no screen lock, so the key cannot be bound to the user.
class DeviceNotSecureException implements Exception {
  const DeviceNotSecureException();
}

/// The user failed or cancelled authentication.
class AuthFailedException implements Exception {
  const AuthFailedException(this.result);
  final AuthResult result;
}

/// Metadata stored next to the database. Holds no secret in clear: only the
/// DEK wrapped with the recovery phrase.
class VaultMeta {
  const VaultMeta({required this.createdAt, required this.recoveryWrap});

  final DateTime createdAt;
  final WrappedKey recoveryWrap;

  Map<String, Object> toJson() => {
    'format': 'cofre-vault',
    'v': 1,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'recovery': recoveryWrap.toJson(),
  };

  factory VaultMeta.fromJson(Map<String, Object?> json) {
    if (json['format'] != 'cofre-vault' || json['v'] != 1) {
      throw const FormatException('Not a Cofre vault metadata file');
    }
    return VaultMeta(
      createdAt: DateTime.parse(json['createdAt']! as String),
      recoveryWrap: WrappedKey.fromJson(
        (json['recovery']! as Map).cast<String, Object?>(),
      ),
    );
  }
}

/// Opens a database for a given key. Swappable in tests.
typedef DatabaseOpener = AppDatabase Function(File file, Uint8List key);

/// Result of a successful unlock or creation.
class OpenVault {
  OpenVault(this.db, this.unlockMs);
  final AppDatabase db;

  /// Time from successful authentication to the first query answered.
  final int unlockMs;
}

/// Creates, unlocks, recovers and locks the encrypted vault.
///
/// Key hierarchy:
/// - DEK: random 256-bit key of the SQLite3MultipleCiphers database.
/// - Copy 1: in Keystore/Keychain, released only after user authentication.
/// - Copy 2: wrapped with Argon2id(recovery phrase) in `vault.meta.json`.
class VaultService {
  VaultService({
    required this.directory,
    required this.keyVault,
    required this.gate,
    DatabaseOpener? opener,
    this.kdf = KdfParams.standard,
  }) : _opener = opener ?? AppDatabase.openEncrypted;

  final Directory directory;
  final KeyVault keyVault;
  final BiometricGate gate;
  final KdfParams kdf;
  final DatabaseOpener _opener;

  File get dbFile => File('${directory.path}${Platform.pathSeparator}vault.db');
  File get metaFile =>
      File('${directory.path}${Platform.pathSeparator}vault.meta.json');

  Future<bool> exists() => metaFile.exists();

  Future<VaultMeta> readMeta() async {
    final json = jsonDecode(await metaFile.readAsString());
    return VaultMeta.fromJson((json as Map).cast<String, Object?>());
  }

  Future<void> writeMeta(VaultMeta meta) async {
    await directory.create(recursive: true);
    final tmp = File('${metaFile.path}.tmp');
    await tmp.writeAsString(jsonEncode(meta.toJson()), flush: true);
    await tmp.rename(metaFile.path);
  }

  /// Creates a new vault protected by [phrase]. The phrase must already have
  /// been shown to and confirmed by the user.
  Future<OpenVault> create(RecoveryPhrase phrase) async {
    final caps = await gate.capabilities();
    if (!caps.deviceSecure) throw const DeviceNotSecureException();

    await directory.create(recursive: true);
    await deleteDatabaseFiles();

    final dek = randomBytes(32);
    AppDatabase? db;
    try {
      final wrap = await WrappedKey.wrap(dek, phrase.canonical, kdf: kdf);
      final sw = Stopwatch()..start();
      db = _opener(dbFile, dek);
      await db.customSelect('SELECT count(*) FROM sqlite_master').get();
      try {
        await keyVault.writeKey(dek);
      } on PlatformException {
        // e.g. API 28-29 with only a PIN: the Keystore refuses the key.
        throw const DeviceNotSecureException();
      }
      await writeMeta(VaultMeta(createdAt: DateTime.now(), recoveryWrap: wrap));
      return OpenVault(db, sw.elapsedMilliseconds);
    } catch (_) {
      await db?.close();
      await deleteDatabaseFiles();
      rethrow;
    } finally {
      wipe(dek);
    }
  }

  /// Authenticates the user and opens the database with the hardware-held
  /// key. Throws [KeyInvalidatedException] when recovery is needed.
  Future<OpenVault> unlock({String reason = 'Abre tu bóveda'}) async {
    if (!keyVault.authOnRead) {
      final result = await gate.authenticate(reason);
      if (result != AuthResult.success) throw AuthFailedException(result);
    }
    final dek = await keyVault.readKey();
    if (dek == null) throw const KeyInvalidatedException('missing');
    try {
      return await _open(dek);
    } on DatabaseKeyException {
      throw const KeyInvalidatedException('db-key-mismatch');
    } finally {
      wipe(dek);
    }
  }

  /// Unwraps the DEK with the recovery phrase, checks it against the
  /// database and stores it again in the Keystore/Keychain under the
  /// current biometrics. Throws [WrongPassphraseException].
  Future<OpenVault> recover(RecoveryPhrase phrase) async {
    final meta = await readMeta();
    final dek = await meta.recoveryWrap.unwrap(phrase.canonical);
    try {
      final open = await _open(dek);
      try {
        // Overwrites the broken entry; keeps it if the user cancels.
        await keyVault.writeKey(dek);
      } catch (_) {
        await open.db.close();
        rethrow;
      }
      return open;
    } finally {
      wipe(dek);
    }
  }

  /// Re-wraps the DEK with a new recovery phrase. Needs the current one.
  Future<void> changePhrase(RecoveryPhrase current, RecoveryPhrase next) async {
    final meta = await readMeta();
    final dek = await meta.recoveryWrap.unwrap(current.canonical);
    try {
      final wrap = await WrappedKey.wrap(dek, next.canonical, kdf: kdf);
      await writeMeta(VaultMeta(createdAt: meta.createdAt, recoveryWrap: wrap));
    } finally {
      wipe(dek);
    }
  }

  /// Deletes the database, its metadata and the hardware-held key.
  Future<void> destroy() async {
    await keyVault.deleteKey();
    await deleteDatabaseFiles();
    if (await metaFile.exists()) await metaFile.delete();
  }

  /// The database plus SQLite side files: a leftover journal encrypted with
  /// another key must never be replayed onto a new database.
  Future<void> deleteDatabaseFiles() async {
    for (final suffix in ['', '-journal', '-wal', '-shm']) {
      final f = File('${dbFile.path}$suffix');
      if (await f.exists()) await f.delete();
    }
  }

  Future<OpenVault> _open(Uint8List dek) async {
    final sw = Stopwatch()..start();
    final db = _opener(dbFile, dek);
    try {
      await db.customSelect('SELECT count(*) FROM sqlite_master').get();
    } catch (e) {
      await db.close().catchError((_) {});
      if (e is DatabaseKeyException) rethrow;
      throw const DatabaseKeyException('Wrong key or corrupted file');
    }
    return OpenVault(db, sw.elapsedMilliseconds);
  }
}
