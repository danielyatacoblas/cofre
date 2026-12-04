import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../../core/crypto/cofre_archive.dart';
import '../../../core/crypto/kdf.dart';
import '../../../core/crypto/secure_random.dart';
import '../../../core/db/database.dart';
import '../../../core/platform/key_vault.dart';
import '../../vault/domain/vault_service.dart';

/// Encrypted `.cofre` export/import and plain CSV export.
class BackupService {
  BackupService({
    required this.vault,
    required this.keyVault,
    this.kdf = KdfParams.export,
  });

  final VaultService vault;
  final KeyVault keyVault;
  final KdfParams kdf;

  static const _db = 'vault.db';
  static const _meta = 'vault.meta.json';
  static const _dek = 'dek.bin';

  /// Packs the encrypted database, its metadata and the DEK, then seals it
  /// all with [passphrase]. Reading the DEK prompts for biometrics.
  Future<Uint8List> export(AppDatabase db, String passphrase) async {
    final dek = await keyVault.readKey();
    if (dek == null) throw const KeyInvalidatedException('missing');
    try {
      // Copy the file inside a transaction: drift serializes work on this
      // single connection, so no write can interleave with the copy.
      final files = await db.transaction(
        () async => {
          _db: await vault.dbFile.readAsBytes(),
          _meta: await vault.metaFile.readAsBytes(),
          _dek: Uint8List.fromList(dek),
        },
      );
      return await CofreArchive.seal(files, passphrase, kdf: kdf);
    } finally {
      wipe(dek);
    }
  }

  /// Validates an archive and returns its files without touching the vault.
  /// Throws WrongPassphraseException / CorruptArchiveException.
  Future<Map<String, Uint8List>> inspect(
    Uint8List bytes,
    String passphrase,
  ) async {
    final files = await CofreArchive.open(bytes, passphrase);
    for (final name in [_db, _meta, _dek]) {
      if (!files.containsKey(name)) {
        throw CorruptArchiveException('Missing $name');
      }
    }
    if (files[_dek]!.length != 32) {
      throw const CorruptArchiveException('Bad key');
    }
    VaultMeta.fromJson(
      (jsonDecode(utf8.decode(files[_meta]!)) as Map).cast<String, Object?>(),
    );
    // The DEK must actually open the database before we replace anything.
    final tmp = await Directory.systemTemp.createTemp('cofre_import');
    try {
      final f = File('${tmp.path}${Platform.pathSeparator}$_db');
      await f.writeAsBytes(files[_db]!, flush: true);
      final test = AppDatabase.openEncrypted(f, files[_dek]!);
      try {
        await test.customSelect('SELECT count(*) FROM transactions').get();
      } catch (_) {
        throw const CorruptArchiveException('Database does not open');
      } finally {
        await test.close();
      }
    } finally {
      await tmp.delete(recursive: true);
    }
    return files;
  }

  /// Replaces the current vault with [files] from [inspect]. The vault must
  /// be closed by the caller first.
  ///
  /// Order matters: files are staged first, then the key is stored (this
  /// may show a biometric prompt). If the user cancels, the staged files are
  /// removed and the current vault is left untouched.
  Future<void> replaceVault(Map<String, Uint8List> files) async {
    await vault.directory.create(recursive: true);
    final dbTmp = File('${vault.dbFile.path}.import');
    final metaTmp = File('${vault.metaFile.path}.import');
    await dbTmp.writeAsBytes(files[_db]!, flush: true);
    await metaTmp.writeAsBytes(files[_meta]!, flush: true);
    try {
      await keyVault.writeKey(files[_dek]!);
    } catch (_) {
      await dbTmp.delete();
      await metaTmp.delete();
      rethrow;
    }
    await vault.deleteDatabaseFiles();
    await dbTmp.rename(vault.dbFile.path);
    if (await vault.metaFile.exists()) await vault.metaFile.delete();
    await metaTmp.rename(vault.metaFile.path);
  }
}

/// Plain CSV of all transactions. Never written without an explicit warning.
Future<String> transactionsCsv(AppDatabase db) async {
  final rows = await db.customSelect('''
    SELECT t.date AS date, t.amount_cents AS amount, a.name AS account,
           a.currency AS currency, c.name AS category, t.merchant AS merchant,
           t.note AS note, t.source AS source
    FROM transactions t
    JOIN accounts a ON a.id = t.account_id
    JOIN categories c ON c.id = t.category_id
    ORDER BY t.date, t.id
  ''').get();
  final sb = StringBuffer(
    'date,amount,currency,account,category,merchant,note,source\r\n',
  );
  const sources = ['manual', 'ocr', 'nfc'];
  for (final r in rows) {
    final date = DateTime.fromMillisecondsSinceEpoch(
      r.read<int>('date') * 1000,
    );
    final cents = r.read<int>('amount');
    sb.write(
      [
        _iso(date),
        (cents / 100).toStringAsFixed(2),
        r.read<String>('currency'),
        r.read<String>('account'),
        r.read<String>('category'),
        r.readNullable<String>('merchant') ?? '',
        r.readNullable<String>('note') ?? '',
        sources[r.read<int>('source')],
      ].map(_csvField).join(','),
    );
    sb.write('\r\n');
  }
  return sb.toString();
}

String _iso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// RFC 4180 quoting plus a guard against spreadsheet formula injection.
String _csvField(String v) {
  var s = v;
  if (s.isNotEmpty && '=+-@\t\r'.contains(s[0]) && double.tryParse(s) == null) {
    s = "'$s";
  }
  if (s.contains(RegExp('[",\r\n]'))) {
    s = '"${s.replaceAll('"', '""')}"';
  }
  return s;
}
