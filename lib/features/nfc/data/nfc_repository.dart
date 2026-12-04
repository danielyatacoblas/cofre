import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/db/database.dart';
import '../../ledger/data/ledger_repository.dart';
import '../../settings/data/metrics_repository.dart';

enum TapOutcome { created, unknownTag, revoked, duplicate }

class TapResult {
  const TapResult(this.outcome, {this.template, this.txId});
  final TapOutcome outcome;
  final NfcTemplateRow? template;
  final int? txId;
}

/// Expense templates bound to NFC tag UUIDs.
class NfcRepository {
  NfcRepository(this.db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final AppDatabase db;
  final DateTime Function() _clock;

  /// A tag read twice within this window creates only one expense.
  static const duplicateWindow = Duration(seconds: 10);

  Stream<List<NfcTemplateRow>> watchTemplates() =>
      (db.select(db.nfcTemplates)
            ..where((t) => t.revoked.equals(false))
            ..orderBy([(t) => OrderingTerm.asc(t.name)]))
          .watch();

  Future<NfcTemplateRow> create({
    required String name,
    required int accountId,
    required int categoryId,
    required int amountCents,
    String? merchant,
  }) async {
    if (amountCents <= 0) {
      throw ArgumentError.value(amountCents, 'amountCents', 'must be > 0');
    }
    final id = await db
        .into(db.nfcTemplates)
        .insert(
          NfcTemplatesCompanion.insert(
            tagUuid: const Uuid().v4(),
            name: name.trim(),
            accountId: accountId,
            categoryId: categoryId,
            amountCents: amountCents,
            merchant: Value(
              merchant?.trim().isEmpty ?? true ? null : merchant!.trim(),
            ),
          ),
        );
    return (db.select(
      db.nfcTemplates,
    )..where((t) => t.id.equals(id))).getSingle();
  }

  /// The tag keeps its UUID but Cofre stops honouring it.
  Future<void> revoke(int id) =>
      (db.update(db.nfcTemplates)..where((t) => t.id.equals(id))).write(
        const NfcTemplatesCompanion(revoked: Value(true)),
      );

  Future<NfcTemplateRow?> byUuid(String uuid) => (db.select(
    db.nfcTemplates,
  )..where((t) => t.tagUuid.equals(uuid.toLowerCase()))).getSingleOrNull();

  /// Registers the expense for a tapped tag. Unknown or revoked tags are
  /// ignored. [startedAt] measures tap→saved latency (`nfc_ms`).
  Future<TapResult> registerTap(String uuid, {Stopwatch? startedAt}) async {
    final template = await byUuid(uuid);
    if (template == null) return const TapResult(TapOutcome.unknownTag);
    if (template.revoked) {
      return TapResult(TapOutcome.revoked, template: template);
    }
    final now = _clock();
    final last = template.lastUsed;
    if (last != null && now.difference(last).abs() < duplicateWindow) {
      return TapResult(TapOutcome.duplicate, template: template);
    }
    final txId = await db.transaction(() async {
      final id = await LedgerRepository(db).addTransaction(
        accountId: template.accountId,
        categoryId: template.categoryId,
        amountCents: template.amountCents,
        date: now,
        merchant: template.merchant ?? template.name,
        source: TxSource.nfc,
      );
      await (db.update(db.nfcTemplates)..where((t) => t.id.equals(template.id)))
          .write(NfcTemplatesCompanion(lastUsed: Value(now)));
      return id;
    });
    if (startedAt != null) {
      await MetricsRepository(db)
          .record('nfc_ms', startedAt.elapsedMilliseconds);
    }
    return TapResult(TapOutcome.created, template: template, txId: txId);
  }
}
