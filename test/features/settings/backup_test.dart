import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cofre/core/crypto/cofre_archive.dart';
import 'package:cofre/core/crypto/kdf.dart';
import 'package:cofre/core/crypto/key_wrap.dart';
import 'package:cofre/core/crypto/recovery_phrase.dart';
import 'package:cofre/core/db/database.dart';
import 'package:cofre/features/ledger/data/ledger_repository.dart';
import 'package:cofre/features/ledger/data/seed.dart';
import 'package:cofre/features/settings/domain/backup_service.dart';
import 'package:cofre/features/vault/domain/vault_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fakes.dart';

const pass = 'una-clave-larga';

class ThrowingWriteKeyVault extends FakeKeyVault {
  bool failWrites = false;

  @override
  Future<void> writeKey(Uint8List key) async {
    if (failWrites) throw Exception('prompt cancelled');
    return super.writeKey(key);
  }
}

void main() {
  group('CofreArchive', () {
    final files = {
      'a.txt': Uint8List.fromList(utf8.encode('hola')),
      'b.bin': Uint8List.fromList(List.generate(300, (i) => i % 256)),
    };

    test('seal → open round trip', () async {
      final sealed = await CofreArchive.seal(
        files,
        pass,
        kdf: KdfParams.testing,
      );
      expect(ascii.decode(sealed.sublist(0, 7)), CofreArchive.magic);
      expect(latin1.decode(sealed).contains('hola'), isFalse);
      final back = await CofreArchive.open(sealed, pass);
      expect(back['a.txt'], files['a.txt']);
      expect(back['b.bin'], files['b.bin']);
    });

    test('wrong passphrase', () async {
      final sealed = await CofreArchive.seal(
        files,
        pass,
        kdf: KdfParams.testing,
      );
      expect(
        () => CofreArchive.open(sealed, 'otra-clave-larga'),
        throwsA(isA<WrongPassphraseException>()),
      );
    });

    test('tampered header or body is rejected', () async {
      final sealed = await CofreArchive.seal(
        files,
        pass,
        kdf: KdfParams.testing,
        now: DateTime.utc(2026, 12, 3),
      );
      // Flip one byte of the header date (authenticated as AAD).
      final s = latin1.decode(sealed);
      final i = s.indexOf('2026-12-03');
      final header = Uint8List.fromList(sealed)..[i] = '3'.codeUnitAt(0);
      expect(
        () => CofreArchive.open(header, pass),
        throwsA(isA<WrongPassphraseException>()),
      );
      final body = Uint8List.fromList(sealed)..[sealed.length - 20] ^= 1;
      expect(
        () => CofreArchive.open(body, pass),
        throwsA(isA<WrongPassphraseException>()),
      );
    });

    test('hostile header is reported as corrupt, not crashing', () async {
      final sealed = await CofreArchive.seal(
        files,
        pass,
        kdf: KdfParams.testing,
      );
      final s = latin1.decode(sealed).replaceFirst('"m":64', '"m":99999999');
      expect(
        () => CofreArchive.open(Uint8List.fromList(latin1.encode(s)), pass),
        throwsA(isA<CorruptArchiveException>()),
      );
    });

    test('not a .cofre file / truncated', () async {
      expect(
        () => CofreArchive.open(Uint8List.fromList(utf8.encode('PK..')), pass),
        throwsA(isA<CorruptArchiveException>()),
      );
      final sealed = await CofreArchive.seal(
        files,
        pass,
        kdf: KdfParams.testing,
      );
      expect(
        () => CofreArchive.open(sealed.sublist(0, 30), pass),
        throwsA(isA<CorruptArchiveException>()),
      );
    });

    test('short passphrase is refused', () {
      expect(
        () => CofreArchive.seal(files, 'corta', kdf: KdfParams.testing),
        throwsArgumentError,
      );
    });
  });

  group('BackupService', () {
    late Directory dirA;
    late Directory dirB;

    setUp(() async {
      dirA = await Directory.systemTemp.createTemp('cofre_a');
      dirB = await Directory.systemTemp.createTemp('cofre_b');
    });
    tearDown(() async {
      await dirA.delete(recursive: true);
      await dirB.delete(recursive: true);
    });

    VaultService vaultAt(Directory d, FakeKeyVault keys) => VaultService(
      directory: d,
      keyVault: keys,
      gate: FakeBiometricGate(),
      kdf: KdfParams.testing,
    );

    test('export → import on another "phone" restores everything', () async {
      final keysA = FakeKeyVault();
      final vaultA = vaultAt(dirA, keysA);
      final phrase = RecoveryPhrase.generate();
      final open = await vaultA.create(phrase);
      await seedDemoData(open.db, now: DateTime(2026, 12, 3));
      final before = await LedgerRepository(open.db)
          .watchMonthSummary(DateTime(2026, 12))
          .first;
      final backupA = BackupService(
        vault: vaultA,
        keyVault: keysA,
        kdf: KdfParams.testing,
      );
      final bytes = await backupA.export(open.db, pass);
      await open.db.close();

      // Fresh install: different directory, empty Keystore.
      final keysB = FakeKeyVault();
      final vaultB = vaultAt(dirB, keysB);
      final backupB = BackupService(
        vault: vaultB,
        keyVault: keysB,
        kdf: KdfParams.testing,
      );
      expect(
        () => backupB.inspect(bytes, 'clave-equivocada'),
        throwsA(isA<WrongPassphraseException>()),
      );
      final files = await backupB.inspect(bytes, pass);
      await backupB.replaceVault(files);

      final restored = await vaultB.unlock();
      final after = await LedgerRepository(restored.db)
          .watchMonthSummary(DateTime(2026, 12))
          .first;
      expect(after.expenseCents, before.expenseCents);
      expect(after.incomeCents, before.incomeCents);
      await restored.db.close();

      // The original recovery phrase still works on the restored vault.
      keysB.invalidate();
      await (await vaultB.recover(phrase)).db.close();
    });

    test(
      'cancelled key prompt during import keeps the current vault',
      () async {
        final keysA = FakeKeyVault();
        final vaultA = vaultAt(dirA, keysA);
        final openA = await vaultA.create(RecoveryPhrase.generate());
        await seedDemoData(openA.db, now: DateTime(2026, 12, 3));
        final bytes = await BackupService(
          vault: vaultA,
          keyVault: keysA,
          kdf: KdfParams.testing,
        ).export(openA.db, pass);
        await openA.db.close();

        final keysB = ThrowingWriteKeyVault();
        final vaultB = vaultAt(dirB, keysB);
        final openB = await vaultB.create(RecoveryPhrase.generate());
        await openB.db.close();
        final before = await vaultB.dbFile.readAsBytes();

        final service = BackupService(
          vault: vaultB,
          keyVault: keysB,
          kdf: KdfParams.testing,
        );
        final files = await service.inspect(bytes, pass);
        keysB.failWrites = true;
        await expectLater(service.replaceVault(files), throwsA(anything));
        expect(await vaultB.dbFile.readAsBytes(), before);
        expect(
          dirB.listSync().where((f) => f.path.endsWith('.import')),
          isEmpty,
        );
        keysB.failWrites = false;
        await (await vaultB.unlock()).db.close();
      },
    );

    test('export needs the hardware key', () async {
      final keys = FakeKeyVault();
      final vault = vaultAt(dirA, keys);
      final open = await vault.create(RecoveryPhrase.generate());
      keys.cancelNext = true;
      final service = BackupService(
        vault: vault,
        keyVault: keys,
        kdf: KdfParams.testing,
      );
      await expectLater(service.export(open.db, pass), throwsA(anything));
      await open.db.close();
    });
  });

  group('CSV', () {
    test('header, rows, quoting and formula guard', () async {
      final db = AppDatabase.memory();
      await seedDefaults(db);
      final repo = LedgerRepository(db);
      final acc = (await repo.watchAccounts().first).first.id;
      final cats = {for (final c in await repo.categories()) c.name: c.id};
      await repo.addTransaction(
        accountId: acc,
        categoryId: cats['Comida']!,
        amountCents: 1250,
        date: DateTime(2026, 12, 2),
        merchant: 'Café "La Esquina", Lima',
        note: '=HYPERLINK("x")',
      );
      await repo.addTransaction(
        accountId: acc,
        categoryId: cats['Sueldo']!,
        amountCents: 300000,
        date: DateTime(2026, 12, 1),
      );
      final csv = await transactionsCsv(db);
      final lines = csv.trim().split('\r\n');
      expect(
        lines.first,
        'date,amount,currency,account,category,merchant,note,source',
      );
      expect(lines[1], '2026-12-01,3000.00,PEN,Efectivo,Sueldo,,,manual');
      expect(
        lines[2],
        '2026-12-02,-12.50,PEN,Efectivo,Comida,'
        '"Café ""La Esquina"", Lima","\'=HYPERLINK(""x"")",manual',
      );
      await db.close();
    });
  });
}
