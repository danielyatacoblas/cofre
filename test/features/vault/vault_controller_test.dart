import 'dart:io';

import 'package:cofre/core/crypto/kdf.dart';
import 'package:cofre/core/crypto/recovery_phrase.dart';
import 'package:cofre/features/vault/domain/vault_service.dart';
import 'package:cofre/features/vault/presentation/vault_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fakes.dart';

void main() {
  late Directory dir;
  late FakeKeyVault keys;
  late FakeBiometricGate gate;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('cofre_ctrl_test');
    keys = FakeKeyVault();
    gate = FakeBiometricGate();
  });

  tearDown(() => dir.delete(recursive: true));

  ProviderContainer makeContainer() {
    final c = ProviderContainer(
      overrides: [
        vaultServiceProvider.overrideWith(
          (ref) async => VaultService(
            directory: dir,
            keyVault: keys,
            gate: gate,
            kdf: KdfParams.testing,
          ),
        ),
      ],
    );
    addTearDown(() async {
      await c.read(vaultControllerProvider.notifier).lock();
      c.dispose();
    });
    return c;
  }

  Future<VaultState> settle(ProviderContainer c) async {
    for (var i = 0; i < 50; i++) {
      final s = c.read(vaultControllerProvider);
      if (s.status != VaultStatus.loading) return s;
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    return c.read(vaultControllerProvider);
  }

  test('full lifecycle: absent → create → lock → unlock', () async {
    final c = makeContainer();
    expect((await settle(c)).status, VaultStatus.absent);

    final ctrl = c.read(vaultControllerProvider.notifier);
    await ctrl.create(RecoveryPhrase.generate());
    expect(c.read(vaultControllerProvider).isOpen, isTrue);
    expect(c.read(databaseProvider), isNotNull);

    await ctrl.lock();
    expect(c.read(vaultControllerProvider).status, VaultStatus.locked);
    expect(() => c.read(databaseProvider), throwsA(anything));

    await ctrl.unlock();
    expect(c.read(vaultControllerProvider).isOpen, isTrue);
  });

  test('existing vault starts locked', () async {
    final first = makeContainer();
    await settle(first);
    await first
        .read(vaultControllerProvider.notifier)
        .create(RecoveryPhrase.generate());
    await first.read(vaultControllerProvider.notifier).lock();

    final second = makeContainer();
    expect((await settle(second)).status, VaultStatus.locked);
  });

  test('insecure device shows a message and stays absent', () async {
    gate.deviceSecure = false;
    final c = makeContainer();
    await settle(c);
    await c
        .read(vaultControllerProvider.notifier)
        .create(RecoveryPhrase.generate());
    final s = c.read(vaultControllerProvider);
    expect(s.status, VaultStatus.absent);
    expect(s.message, contains('bloqueo de pantalla'));
  });

  test('invalidated key → needsRecovery → recover with phrase', () async {
    final c = makeContainer();
    await settle(c);
    final ctrl = c.read(vaultControllerProvider.notifier);
    final phrase = RecoveryPhrase.generate();
    await ctrl.create(phrase);
    await ctrl.lock();

    keys.invalidate();
    await ctrl.unlock();
    expect(c.read(vaultControllerProvider).status, VaultStatus.needsRecovery);

    expect(await ctrl.recover(RecoveryPhrase.generate()), isFalse);
    expect(await ctrl.recover(phrase), isTrue);
    expect(c.read(vaultControllerProvider).isOpen, isTrue);
  });

  test('lock during an unlock in progress wins', () async {
    final c = makeContainer();
    await settle(c);
    final ctrl = c.read(vaultControllerProvider.notifier);
    await ctrl.create(RecoveryPhrase.generate());
    await ctrl.lock();

    final unlocking = ctrl.unlock();
    // A second call joins the first instead of opening another connection.
    expect(identical(ctrl.unlock(), unlocking), isTrue);
    await ctrl.lock(); // app sent to background mid-unlock
    await unlocking;
    expect(c.read(vaultControllerProvider).status, VaultStatus.locked);
    expect(c.read(vaultControllerProvider).db, isNull);
  });

  test('cancelled prompt keeps the vault locked with a message', () async {
    final c = makeContainer();
    await settle(c);
    final ctrl = c.read(vaultControllerProvider.notifier);
    await ctrl.create(RecoveryPhrase.generate());
    await ctrl.lock();

    keys.cancelNext = true;
    await ctrl.unlock();
    final s = c.read(vaultControllerProvider);
    expect(s.status, VaultStatus.locked);
    expect(s.message, 'Cancelado.');
  });
}
