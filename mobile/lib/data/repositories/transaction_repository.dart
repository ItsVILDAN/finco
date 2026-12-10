import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../local/app_database.dart';

class TransactionFilter {
  const TransactionFilter({this.query = '', this.type, this.categoryId, this.from, this.to});

  final String query;
  final TransactionType? type;
  final int? categoryId;

  /// Inclusive lower bound.
  final DateTime? from;

  /// Exclusive upper bound.
  final DateTime? to;

  TransactionFilter copyWith({
    String? query,
    TransactionType? Function()? type,
    int? Function()? categoryId,
    DateTime? Function()? from,
    DateTime? Function()? to,
  }) =>
      TransactionFilter(
        query: query ?? this.query,
        type: type != null ? type() : this.type,
        categoryId: categoryId != null ? categoryId() : this.categoryId,
        from: from != null ? from() : this.from,
        to: to != null ? to() : this.to,
      );

  bool get isEmpty =>
      query.isEmpty && type == null && categoryId == null && from == null && to == null;
}

class TransactionWithCategory {
  const TransactionWithCategory(this.transaction, this.category);
  final TransactionEntry transaction;
  final CategoryEntry? category;
}

/// Input for creating ([id] == null) or updating a transaction.
class TransactionDraft {
  const TransactionDraft({
    this.id,
    required this.type,
    required this.amountMinor,
    this.currency = 'KGS',
    this.categoryId,
    this.description = '',
    required this.date,
    this.source = TransactionSource.manual,
  });

  final String? id;
  final TransactionType type;
  final int amountMinor;
  final String currency;
  final int? categoryId;
  final String description;
  final DateTime date;
  final TransactionSource source;
}

class TransactionRepository {
  TransactionRepository(this._db, [this._uuid = const Uuid()]);

  final AppDatabase _db;
  final Uuid _uuid;

  JoinedSelectStatement<HasResultSet, dynamic> _joined() => _db.select(_db.transactions).join([
        leftOuterJoin(_db.categories, _db.categories.id.equalsExp(_db.transactions.categoryId)),
      ]);

  TransactionWithCategory _read(TypedResult row) =>
      TransactionWithCategory(row.readTable(_db.transactions), row.readTableOrNull(_db.categories));

  /// Reactive list, newest first.
  Stream<List<TransactionWithCategory>> watchTransactions({
    TransactionFilter filter = const TransactionFilter(),
    int? limit,
  }) {
    final t = _db.transactions;
    final q = _joined();
    final conditions = <Expression<bool>>[
      if (filter.query.trim().isNotEmpty) t.description.like('%${filter.query.trim()}%'),
      if (filter.type != null) t.type.equalsValue(filter.type),
      if (filter.categoryId != null) t.categoryId.equals(filter.categoryId!),
      if (filter.from != null) t.date.isBiggerOrEqualValue(filter.from!),
      if (filter.to != null) t.date.isSmallerThanValue(filter.to!),
    ];
    if (conditions.isNotEmpty) q.where(conditions.reduce((a, b) => a & b));
    q.orderBy([OrderingTerm.desc(t.date), OrderingTerm.desc(t.createdAt)]);
    if (limit != null) q.limit(limit);
    return q.watch().map((rows) => rows.map(_read).toList());
  }

  Stream<TransactionWithCategory?> watchById(String id) {
    final q = _joined()..where(_db.transactions.id.equals(id));
    return q.watchSingleOrNull().map((row) => row == null ? null : _read(row));
  }

  Future<TransactionEntry?> getById(String id) =>
      (_db.select(_db.transactions)..where((t) => t.id.equals(id))).getSingleOrNull();

  /// Inserts or updates; returns the transaction id.
  Future<String> save(TransactionDraft draft) async {
    final id = draft.id ?? _uuid.v4();
    await _db.into(_db.transactions).insertOnConflictUpdate(TransactionsCompanion(
          id: Value(id),
          type: Value(draft.type),
          amountMinor: Value(draft.amountMinor),
          currency: Value(draft.currency),
          categoryId: Value(draft.categoryId),
          description: Value(draft.description),
          date: Value(draft.date),
          source: Value(draft.source),
          isSynced: const Value(false),
          updatedAt: Value(DateTime.now()),
        ));
    return id;
  }

  Future<void> delete(String id) =>
      (_db.delete(_db.transactions)..where((t) => t.id.equals(id))).go();
}
