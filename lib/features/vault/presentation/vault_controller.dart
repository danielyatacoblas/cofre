import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/crypto/key_wrap.dart';
import '../../../core/crypto/recovery_phrase.dart';
import '../../../core/db/database.dart';
import '../../../core/platform/biometric_gate.dart';
import '../../../core/platform/haptics.dart';
import '../../../core/platform/key_vault.dart';
import '../../settings/presentation/appearance_providers.dart';
import '../domain/vault_service.dart';

enum VaultStatus { loading, absent, locked, unlocked, needsRecovery }

class VaultState {
  const VaultState(this.status, {this.db, this.message});

  final VaultStatus status;
  final AppDatabase? db;

  /// Last user-facing error, if any.
  final String? message;

  bool get isOpen => status == VaultStatus.unlocked && db != null;
}

final biometricGateProvider = Provider<BiometricGate>(
  (ref) => LocalAuthBiometricGate(),
);

final keyVaultProvider = Provider<KeyVault>((ref) => SecureStorageKeyVault());

final vaultDirectoryProvider = FutureProvider<Directory>((ref) async {
  final base = await getApplicationSupportDirectory();
  return Directory('${base.path}${Platform.pathSeparator}vault');
});

final vaultServiceProvider = FutureProvider<VaultService>((ref) async {
  final dir = await ref.watch(vaultDirectoryProvider.future);
  return VaultService(
    directory: dir,
    keyVault: ref.watch(keyVaultProvider),
    gate: ref.watch(biometricGateProvider),
  );
});

/// Hook called right after the vault opens (seeding, metrics...).
typedef OnVaultOpened = Future<void> Function(AppDatabase db, int unlockMs);

/// Demo build only: onboarding creates the vault right away (no phrase
/// steps) and leaves it locked, so a video shows intro → unlock → home.
final demoOnboardingProvider = Provider<bool>((ref) => false);

final onVaultOpenedProvider = Provider<OnVaultOpened>(
  (ref) =>
      (db, ms) => Future.value(),
);

class VaultController extends Notifier<VaultState> {
  AppDatabase? _db;

  /// Bumped by [lock]: an unlock that finishes after a lock is discarded.
  int _generation = 0;
  Future<void>? _unlocking;

  @override
  VaultState build() {
    _init();
    ref.onDispose(() => _db?.close());
    return const VaultState(VaultStatus.loading);
  }

  Haptics get _haptics => ref.read(hapticsProvider);

  Future<VaultService> get _service => ref.read(vaultServiceProvider.future);

  Future<void> _init() async {
    final exists = await (await _service).exists();
    state = VaultState(exists ? VaultStatus.locked : VaultStatus.absent);
  }

  Future<void> create(RecoveryPhrase phrase) async {
    try {
      final open = await (await _service).create(phrase);
      await _opened(open);
    } on DeviceNotSecureException {
      state = const VaultState(
        VaultStatus.absent,
        message:
            'Configura un bloqueo de pantalla y registra tu huella o tu '
            'rostro para crear la bóveda.',
      );
    }
  }

  Future<void> unlock() {
    if (state.isOpen) return Future.value();
    return _unlocking ??= _unlock().whenComplete(() => _unlocking = null);
  }

  Future<void> _unlock() async {
    final generation = _generation;
    try {
      final open = await (await _service).unlock();
      await _opened(open, generation);
      if (state.isOpen) _haptics.light();
    } on KeyInvalidatedException {
      _haptics.error();
      state = const VaultState(
        VaultStatus.needsRecovery,
        message:
            'La llave del equipo ya no es válida (¿cambiaste tu huella?). '
            'Usa tu frase de recuperación.',
      );
    } on KeyAccessCancelledException {
      state = const VaultState(VaultStatus.locked, message: 'Cancelado.');
    } on KeyAccessLockedOutException {
      _haptics.error();
      state = const VaultState(
        VaultStatus.locked,
        message: 'Demasiados intentos. Espera un momento.',
      );
    } on AuthFailedException catch (e) {
      if (e.result != AuthResult.cancelled) _haptics.error();
      state = VaultState(
        VaultStatus.locked,
        message: switch (e.result) {
          AuthResult.lockedOut => 'Demasiados intentos. Espera un momento.',
          AuthResult.notAvailable => 'Configura un bloqueo de pantalla y registra tu huella o tu rostro.',
          _ => 'No se pudo verificar tu identidad.',
        },
      );
    }
  }

  /// Returns false when the phrase is wrong.
  Future<bool> recover(RecoveryPhrase phrase) async {
    try {
      final open = await (await _service).recover(phrase);
      await _opened(open);
      _haptics.light();
      return true;
    } on WrongPassphraseException {
      _haptics.error();
      return false;
    }
  }

  Future<void> lock() async {
    _generation++;
    final db = _db;
    if (db == null) return;
    _db = null;
    state = const VaultState(VaultStatus.locked);
    await db.close();
  }

  /// Closes the vault and forgets it (used before importing a backup).
  Future<void> destroy() async {
    await _db?.close();
    _db = null;
    await (await _service).destroy();
    state = const VaultState(VaultStatus.absent);
  }

  /// Reloads status from disk (after an import replaced the files).
  Future<void> reload() async {
    await _db?.close();
    _db = null;
    state = const VaultState(VaultStatus.loading);
    await _init();
  }

  Future<void> _opened(OpenVault open, [int? startedAt]) async {
    final generation = startedAt ?? _generation;
    await ref.read(onVaultOpenedProvider)(open.db, open.unlockMs);
    if (generation != _generation) {
      // The app went to the background while opening: stay locked.
      await open.db.close();
      return;
    }
    await _db?.close();
    _db = open.db;
    state = VaultState(VaultStatus.unlocked, db: open.db);
  }
}

final vaultControllerProvider = NotifierProvider<VaultController, VaultState>(
  VaultController.new,
);

/// The open database. Only read it from screens behind the unlock guard.
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = ref.watch(vaultControllerProvider.select((s) => s.db));
  if (db == null) throw StateError('Vault is locked');
  return db;
});
