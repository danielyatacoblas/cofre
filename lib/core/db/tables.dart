import 'package:drift/drift.dart';

/// Where a transaction came from.
enum TxSource { manual, ocr, nfc }

enum CategoryKind { expense, income }

enum AccountKind { cash, bank, card }

@DataClassName('AccountRow')
class Accounts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 60)();
  IntColumn get kind => intEnum<AccountKind>()();
  TextColumn get currency => text().withLength(min: 3, max: 3)();
  IntColumn get openingBalanceCents =>
      integer().withDefault(const Constant(0))();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
}

@DataClassName('CategoryRow')
class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 40)();
  TextColumn get icon => text()();
  IntColumn get color => integer()();
  IntColumn get kind => intEnum<CategoryKind>()();
  IntColumn get parentId => integer().nullable().references(Categories, #id)();
}

@DataClassName('ReceiptRow')
class Receipts extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// JPEG without EXIF. Lives inside the encrypted database, or null when the
  /// user chose to discard the photo after OCR.
  BlobColumn get image => blob().nullable()();
  TextColumn get ocrText => text()();
  IntColumn get totalCents => integer().nullable()();
  DateTimeColumn get date => dateTime().nullable()();
  TextColumn get merchant => text().nullable()();
  RealColumn get confidence => real()();
  IntColumn get ocrMs => integer()();
}

@DataClassName('TxRow')
class Transactions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get accountId => integer().references(Accounts, #id)();
  IntColumn get categoryId => integer().references(Categories, #id)();

  /// Signed amount in cents: negative = expense, positive = income.
  IntColumn get amountCents => integer()();
  DateTimeColumn get date => dateTime()();
  TextColumn get merchant => text().nullable()();
  TextColumn get note => text().nullable()();
  IntColumn get source => intEnum<TxSource>()();
  IntColumn get receiptId => integer().nullable().references(Receipts, #id)();
}

@DataClassName('BudgetRow')
class Budgets extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get categoryId => integer().references(Categories, #id)();

  /// First day of the month, local time.
  DateTimeColumn get month => dateTime()();
  IntColumn get limitCents => integer()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {categoryId, month},
  ];
}

@DataClassName('NfcTemplateRow')
class NfcTemplates extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Random UUID written to the tag. The tag holds nothing else.
  TextColumn get tagUuid => text().unique()();
  TextColumn get name => text().withLength(min: 1, max: 40)();
  IntColumn get accountId => integer().references(Accounts, #id)();
  IntColumn get categoryId => integer().references(Categories, #id)();
  IntColumn get amountCents => integer()();
  TextColumn get merchant => text().nullable()();
  DateTimeColumn get lastUsed => dateTime().nullable()();
  BoolColumn get revoked => boolean().withDefault(const Constant(false))();
}

@DataClassName('MerchantRuleRow')
class MerchantRules extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get pattern => text()();
  IntColumn get categoryId => integer().references(Categories, #id)();
}

/// Performance samples shown on the Diagnostics screen.
@DataClassName('MetricRow')
class Metrics extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// unlock_ms, ocr_ms, nfc_ms, query_ms...
  TextColumn get kind => text()();
  IntColumn get value => integer()();
  DateTimeColumn get at => dateTime()();
}
