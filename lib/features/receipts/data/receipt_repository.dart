import 'package:drift/drift.dart';

import '../../../core/db/database.dart';
import '../domain/receipt_parser.dart';

class ReceiptRepository {
  ReceiptRepository(this.db);
  final AppDatabase db;

  /// Stores the OCR result. The image is kept only if [image] is given; it
  /// lives inside the encrypted database, never as a loose file.
  Future<int> save({
    required String ocrText,
    required ParsedReceipt parsed,
    required int ocrMs,
    Uint8List? image,
  }) => db
      .into(db.receipts)
      .insert(
        ReceiptsCompanion.insert(
          image: Value(image),
          ocrText: ocrText,
          totalCents: Value(parsed.totalCents),
          date: Value(parsed.date),
          merchant: Value(parsed.merchant),
          confidence: overallConfidence(parsed),
          ocrMs: ocrMs,
        ),
      );

  Future<ReceiptRow?> receipt(int id) =>
      (db.select(db.receipts)..where((r) => r.id.equals(id))).getSingleOrNull();

  /// Suggests a category from the merchant name using keyword rules.
  Future<int?> suggestCategory(String? merchant) async {
    if (merchant == null || merchant.trim().isEmpty) return null;
    final name = _fold(merchant);
    final rules = await db.select(db.merchantRules).get();
    for (final r in rules) {
      if (name.contains(_fold(r.pattern))) return r.categoryId;
    }
    return null;
  }

  static double overallConfidence(ParsedReceipt p) =>
      (p.totalConfidence * 2 + p.dateConfidence + p.merchantConfidence) / 4;

  static String _fold(String s) {
    const from = 'áéíóúüñ';
    const to = 'aeiouun';
    final lower = s.toLowerCase();
    final sb = StringBuffer();
    for (final ch in lower.split('')) {
      final i = from.indexOf(ch);
      sb.write(i >= 0 ? to[i] : ch);
    }
    return sb.toString();
  }
}
