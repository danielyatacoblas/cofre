# 2. Whole-database encryption with SQLite3MultipleCiphers

- Status: Accepted
- Date: 2026-12-04
- Author: [danielyatacoblas](https://github.com/danielyatacoblas)

## Context

The database must be unreadable if the file is copied off the phone (rooted
device, forensic extraction, misconfigured backup). The app uses drift on
SQLite for typed queries and reactive streams
([ADR 0005](0005-riverpod-for-state-and-dependency-injection.md)), so the
encryption should sit below drift and not change how repositories are
written.

Encrypting fields one by one leaves metadata in clear: table sizes, row
counts, indexes, timestamps and the shape of the data. Indexes on encrypted
columns are also useless for range queries such as "transactions this
month".

## Decision

Encrypt the whole database file with SQLite3MultipleCiphers (sqlite3mc),
using its default cipher (`chacha20`, ChaCha20-Poly1305).

- `pubspec.yaml` selects the native library through build hooks:
  `hooks.user_defines.sqlite3.source: sqlite3mc`. drift's `NativeDatabase`
  then links sqlite3mc instead of plain SQLite.
- `AppDatabase.openEncrypted(File file, Uint8List key)` in
  `lib/core/db/database.dart`, inside `NativeDatabase.setup`:
  1. runs `PRAGMA cipher;` and throws `DatabaseKeyException` if it returns
     nothing, so a build that accidentally links plain SQLite never creates an
     unencrypted file;
  2. runs `PRAGMA hexkey = '<64 hex chars>';` with the raw 256-bit DEK. Hex,
     not a passphrase, so sqlite3mc runs no KDF: the DEK is already random;
  3. runs `SELECT count(*) FROM sqlite_master;` and maps a failure to
     `DatabaseKeyException('Wrong key or corrupted file')`;
  4. enables `PRAGMA foreign_keys = ON`.
- `VaultService._open` repeats the probe query and turns
  `DatabaseKeyException` into `KeyInvalidatedException('db-key-mismatch')` on
  unlock, which routes the user to recovery.
- `VaultService.deleteDatabaseFiles` removes `-journal`, `-wal` and `-shm`
  files too, so a leftover journal encrypted with another key is never
  replayed onto a new database.
- `AppDatabase.memory()` (plain, in-memory) is used only in tests.

## Alternatives considered

- **SQLCipher** (`sqlcipher_flutter_libs`). Mature and widely audited.
  Rejected because drift and `package:sqlite3` support sqlite3mc directly via
  build hooks, with one native build for every platform and no separate
  plugin; SQLCipher would add a second integration path to maintain.
- **Field-level encryption with AES-GCM in Dart.** No native dependency.
  Rejected: leaks metadata and breaks indexing, sorting and SQL aggregates
  (sums per month and per category are core features).
- **Encrypted key-value store or Hive with encryption.** Rejected: loses SQL,
  joins and drift's typed streams.
- **Rely on Android file-based encryption only.** Protects a powered-off
  phone, not a file read from a running, unlocked device or a rooted one.
  Rejected as insufficient on its own.

## Consequences

Positive:

- Every page is encrypted, including indexes and the schema. A copied file
  reveals nothing without the DEK.
- Repositories and drift code are unchanged; tests run on `AppDatabase.memory()`.
- Tests prove the property: `test/core/db/encrypted_db_test.dart` (plain
  SQLite cannot read the file, wrong key fails, rekey) and
  `integration_test/app_flow_test.dart` (same check on the device, prints the
  active cipher).

Negative:

- Native build dependency: sqlite3mc is compiled through build hooks, which
  adds build time and ties the app to `package:sqlite3` hook support.
- The hex key is built as a Dart `String` and passed in a `PRAGMA`. Dart
  strings are immutable and cannot be wiped, so the key stays in memory while
  the vault is open. This is a known limitation listed in the README.
- `AppDatabase.rekey` (`PRAGMA hexrekey`) exists but is not used. The DEK is
  not rotated after a `.cofre` import, so an imported vault keeps the key of
  the exporting device.
- `schemaVersion` is 1 with no migrations yet. The first schema change will
  need a migration tested against an encrypted file.
