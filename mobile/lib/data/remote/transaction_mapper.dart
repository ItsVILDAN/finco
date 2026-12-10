import 'package:drift/drift.dart';

import '../local/app_database.dart';
import 'dto.dart';

/// Maps server `category_name` to a local category id (case-insensitive,
/// preferring a category of the same income/expense type).
class CategoryMatcher {
  CategoryMatcher(List<CategoryEntry> categories) {
    for (final c in categories) {
      final key = c.name.trim().toLowerCase();
      _byNameAndType['$key|${c.type.name}'] ??= c.id;
      _byName[key] ??= c.id;
    }
  }

  final _byNameAndType = <String, int>{};
  final _byName = <String, int>{};

  int? match(String? name, TransactionType type) {
    if (name == null || name.trim().isEmpty) return null;
    final key = name.trim().toLowerCase();
    return _byNameAndType['$key|${type.name}'] ?? _byName[key];
  }
}

/// Companion for upserting a server transaction locally. Columns left absent
/// (e.g. [importBatchId] when null) are not touched on conflict-update.
TransactionsCompanion remoteToCompanion(
  TransactionDto dto, {
  required int? categoryId,
  String? importBatchId,
}) =>
    TransactionsCompanion(
      id: Value(dto.id),
      type: Value(dto.type),
      amountMinor: Value(dto.amountMinor),
      currency: Value(dto.currency),
      categoryId: Value(categoryId),
      description: Value(dto.description),
      date: Value(dto.date),
      source: Value(dto.source),
      externalId: Value(dto.externalId),
      fingerprint: Value(dto.fingerprint),
      importBatchId: importBatchId == null ? const Value.absent() : Value(importBatchId),
      isSynced: const Value(true),
      updatedAt: Value(dto.updatedAt),
    );

TransactionDto localToDto(TransactionEntry t, {String? categoryName}) => TransactionDto(
      id: t.id,
      type: t.type,
      amountMinor: t.amountMinor,
      currency: t.currency,
      categoryName: categoryName,
      description: t.description,
      date: t.date,
      source: t.source,
      externalId: t.externalId,
      fingerprint: t.fingerprint,
      updatedAt: t.updatedAt,
    );
