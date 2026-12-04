import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import '../crypto/secure_random.dart';
import 'tables.dart';

export 'tables.dart';

part 'database.g.dart';

/// Thrown when the database file cannot be read with the given key.
class DatabaseKeyException implements Exception {
  const DatabaseKeyException(this.message);
  final String message;
  @override
  String toString() => 'DatabaseKeyException: $message';
}

@DriftDatabase(
  tables: [
    Accounts,
    Categories,
    Receipts,
    Transactions,
    Budgets,
    NfcTemplates,
    MerchantRules,
    Metrics,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  /// Opens (or creates) the SQLite3MultipleCiphers database at [file],
  /// keyed with the 256-bit [key]. The key is passed as raw hex so no KDF
  /// runs inside SQLite: the DEK is already random.
  factory AppDatabase.openEncrypted(File file, Uint8List key) {
    final hexKey = toHex(key);
    final executor = NativeDatabase(
      file,
      setup: (raw) {
        final cipher = raw.select('PRAGMA cipher;');
        if (cipher.isEmpty) {
          throw const DatabaseKeyException(
            'SQLite3MultipleCiphers is not available',
          );
        }
        raw.execute("PRAGMA hexkey = '$hexKey';");
        try {
          raw.select('SELECT count(*) FROM sqlite_master;');
        } catch (_) {
          throw const DatabaseKeyException('Wrong key or corrupted file');
        }
        raw.execute('PRAGMA foreign_keys = ON;');
      },
    );
    return AppDatabase(executor);
  }

  /// Unencrypted in-memory database for tests. Streams close synchronously
  /// so widget tests (fake async) can dispose cleanly.
  factory AppDatabase.memory() => AppDatabase(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON;');
    },
  );

  /// Re-encrypts the database with a new key. Not used by the app yet:
  /// rotating the DEK after an import is a planned improvement.
  Future<void> rekey(Uint8List newKey) async {
    await customStatement("PRAGMA hexrekey = '${toHex(newKey)}';");
  }
}
