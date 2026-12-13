import 'package:drift/drift.dart';

import '../models/enums.dart';

@DataClassName('CategoryEntry')
class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 50)();
  TextColumn get type => textEnum<TransactionType>()();
  IntColumn get iconCodePoint => integer()();
  IntColumn get colorValue => integer()();
  // Added in schema v3: categories such as "Own accounts" (moving money between the
  // user's own accounts) are not income or spending, so analytics skips them.
  BoolColumn get excludeFromStats => boolean().withDefault(const Constant(false))();
}

/// Amounts are stored as positive integers in minor units (tiyin/cents);
/// [type] decides whether it is income or expense.
@DataClassName('TransactionEntry')
class Transactions extends Table {
  TextColumn get id => text()();
  TextColumn get type => textEnum<TransactionType>()();
  IntColumn get amountMinor => integer()();
  TextColumn get currency => text().withDefault(const Constant('KGS'))();
  IntColumn get categoryId =>
      integer().nullable().references(Categories, #id, onDelete: KeyAction.setNull)();
  TextColumn get description => text().withDefault(const Constant(''))();
  DateTimeColumn get date => dateTime()();
  TextColumn get source => textEnum<TransactionSource>()();
  TextColumn get externalId => text().nullable()();
  TextColumn get fingerprint => text().nullable()();
  // Added in schema v2.
  TextColumn get importBatchId => text().nullable().references(ImportBatches, #id)();
  BoolColumn get isSynced => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Added in schema v2.
@DataClassName('ImportBatchEntry')
class ImportBatches extends Table {
  TextColumn get id => text()();
  TextColumn get fileName => text()();
  DateTimeColumn get importedAt => dateTime()();
  IntColumn get newCount => integer()();
  IntColumn get existingCount => integer()();
  IntColumn get conflictCount => integer()();

  @override
  Set<Column> get primaryKey => {id};
}
