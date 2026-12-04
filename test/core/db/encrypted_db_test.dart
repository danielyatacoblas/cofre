import 'dart:convert';
import 'dart:io';

import 'package:cofre/core/crypto/secure_random.dart';
import 'package:cofre/core/db/database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as s3;

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('cofre_db_test');
  });

  tearDown(() async {
    await dir.delete(recursive: true);
  });

  test('database file is encrypted at rest and reopens with the key', () async {
    final file = File('${dir.path}/vault.db');
    final key = randomBytes(32);

    final db = AppDatabase.openEncrypted(file, key);
    await db
        .into(db.accounts)
        .insert(
          AccountsCompanion.insert(
            name: 'Efectivo',
            kind: AccountKind.cash,
            currency: 'PEN',
          ),
        );
    await db.close();

    // 1. The raw file has no SQLite header and no plaintext.
    final bytes = await file.readAsBytes();
    expect(
      ascii.decode(bytes.sublist(0, 15), allowInvalid: true),
      isNot('SQLite format 3'),
    );
    expect(latin1.decode(bytes).contains('Efectivo'), isFalse);

    // 2. A plain SQLite reader cannot open it without the key.
    final plain = s3.sqlite3.open(file.path);
    expect(() => plain.select('SELECT * FROM accounts'), throwsA(anything));
    plain.close();

    // 3. Reopening with the right key works.
    final again = AppDatabase.openEncrypted(file, key);
    final rows = await again.select(again.accounts).get();
    expect(rows.single.name, 'Efectivo');
    await again.close();
  });

  test('wrong key is rejected', () async {
    final file = File('${dir.path}/vault.db');
    final db = AppDatabase.openEncrypted(file, randomBytes(32));
    await db.customSelect('SELECT 1').get();
    await db.close();

    final wrong = AppDatabase.openEncrypted(file, randomBytes(32));
    await expectLater(
      wrong.customSelect('SELECT count(*) FROM accounts').get(),
      throwsA(anything),
    );
    await wrong.close().catchError((_) {});
  });

  test('rekey keeps data readable with the new key only', () async {
    final file = File('${dir.path}/vault.db');
    final k1 = randomBytes(32);
    final k2 = randomBytes(32);
    final db = AppDatabase.openEncrypted(file, k1);
    await db
        .into(db.metrics)
        .insert(
          MetricsCompanion.insert(
            kind: 'unlock_ms',
            value: 42,
            at: DateTime(2026, 12, 3),
          ),
        );
    await db.rekey(k2);
    await db.close();

    final again = AppDatabase.openEncrypted(file, k2);
    expect((await again.select(again.metrics).get()).single.value, 42);
    await again.close();
  });
}
