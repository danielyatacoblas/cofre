import 'dart:io';

import 'package:cofre/core/crypto/kdf.dart';
import 'package:cofre/core/crypto/key_wrap.dart';
import 'package:cofre/core/crypto/recovery_phrase.dart';
import 'package:cofre/core/db/database.dart';
import 'package:cofre/core/platform/biometric_gate.dart';
import 'package:cofre/core/platform/key_vault.dart';
import 'package:cofre/features/vault/domain/vault_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter/services.dart';

import '../../support/fakes.dart';

class _RefusingKeyVault extends FakeKeyVault {
  @override
  Future<void> writeKey(Uint8List key) async =>
      throw PlatformException(code: 'KeyStoreException');
}

void main() {
  late Directory dir;
  late FakeKeyVault keys;
  late FakeBiometricGate gate;
  late VaultService service;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('cofre_vault_test');
    keys = FakeKeyVault();
    gate = FakeBiometricGate();
    service = VaultService(
      directory: dir,
      keyVault: keys,
      gate: gate,
      kdf: KdfParams.testing,
    );
  });

  tearDown(() => dir.delete(recursive: true));

  Future<void> addAccount(AppDatabase db) => db
      .into(db.accounts)
      .insert(
        AccountsCompanion.insert(
          name: 'Billetera',
          kind: AccountKind.cash,
          currency: 'PEN',
        ),
      );

  test('create stores the key and writes no secret in clear', () async {
    final phrase = RecoveryPhrase.generate();
    final open = await service.create(phrase);
    await addAccount(open.db);
    await open.db.close();

    expect(await service.exists(), isTrue);
    expect(keys.stored, hasLength(32));
    final meta = await service.metaFile.readAsString();
    for (final w in phrase.words) {
      expect(meta.contains('"$w"'), isFalse);
    }
  });

  test('create refuses a device without screen lock', () async {
    gate.deviceSecure = false;
    expect(
      () => service.create(RecoveryPhrase.generate()),
      throwsA(isA<DeviceNotSecureException>()),
    );
  });

  test('unlock opens the same data with the hardware key', () async {
    final open = await service.create(RecoveryPhrase.generate());
    await addAccount(open.db);
    await open.db.close();

    final again = await service.unlock();
    final rows = await again.db.select(again.db.accounts).get();
    expect(rows.single.name, 'Billetera');
    expect(again.unlockMs, greaterThanOrEqualTo(0));
    // authOnRead: the Keystore read is the prompt, no extra gate prompt.
    expect(gate.prompts, 0);
    await again.db.close();
  });

  test('gate is used when the key store does not prompt', () async {
    keys = FakeKeyVault(authOnRead: false);
    service = VaultService(
      directory: dir,
      keyVault: keys,
      gate: gate,
      kdf: KdfParams.testing,
    );
    await (await service.create(RecoveryPhrase.generate())).db.close();

    gate.result = AuthResult.failed;
    expect(service.unlock, throwsA(isA<AuthFailedException>()));
    expect(keys.reads, 0);

    gate.result = AuthResult.success;
    await (await service.unlock()).db.close();
    expect(gate.prompts, 2);
  });

  test('invalidated key requires recovery, then works again', () async {
    final phrase = RecoveryPhrase.generate();
    final open = await service.create(phrase);
    await addAccount(open.db);
    await open.db.close();

    keys.invalidate();
    expect(service.unlock, throwsA(isA<KeyInvalidatedException>()));

    final recovered = await service.recover(
      RecoveryPhrase.tryParse(phrase.canonical)!,
    );
    expect(
      (await recovered.db.select(recovered.db.accounts).get()),
      hasLength(1),
    );
    await recovered.db.close();

    // The key was stored again under the "new biometrics".
    await (await service.unlock()).db.close();
  });

  test('missing key is treated as invalidated', () async {
    await (await service.create(RecoveryPhrase.generate())).db.close();
    await keys.deleteKey();
    expect(service.unlock, throwsA(isA<KeyInvalidatedException>()));
  });

  test('wrong recovery phrase is rejected', () async {
    await (await service.create(RecoveryPhrase.generate())).db.close();
    expect(
      () => service.recover(RecoveryPhrase.generate()),
      throwsA(isA<WrongPassphraseException>()),
    );
  });

  test('changePhrase: old phrase stops working, new one recovers', () async {
    final oldPhrase = RecoveryPhrase.generate();
    final newPhrase = RecoveryPhrase.generate();
    await (await service.create(oldPhrase)).db.close();

    await service.changePhrase(oldPhrase, newPhrase);
    expect(
      () => service.recover(oldPhrase),
      throwsA(isA<WrongPassphraseException>()),
    );
    await (await service.recover(newPhrase)).db.close();
  });

  test('keystore refusing the key aborts creation cleanly', () async {
    final failing = _RefusingKeyVault();
    service = VaultService(
      directory: dir,
      keyVault: failing,
      gate: gate,
      kdf: KdfParams.testing,
    );
    await expectLater(
      service.create(RecoveryPhrase.generate()),
      throwsA(isA<DeviceNotSecureException>()),
    );
    expect(await service.exists(), isFalse);
    expect(await service.dbFile.exists(), isFalse);
  });

  test('destroy removes files and key', () async {
    await (await service.create(RecoveryPhrase.generate())).db.close();
    await service.destroy();
    expect(await service.exists(), isFalse);
    expect(await service.dbFile.exists(), isFalse);
    expect(keys.stored, isNull);
  });
}
