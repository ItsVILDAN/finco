import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../data/local/app_database.dart';
import '../../../data/repositories/transaction_repository.dart';

/// One-shot list actions (delete with undo).
///
/// Undo re-inserts the complete row, so import metadata (externalId,
/// fingerprint, importBatchId, createdAt) survives — important for import
/// de-duplication. `TransactionRepository` has no full-row restore, hence the
/// direct (feature-local) Drift insert here.
class TransactionActions {
  TransactionActions(this._repository, this._db);

  final TransactionRepository _repository;
  final AppDatabase _db;

  /// Deletes the transaction and returns the removed row (for undo), or null
  /// if it did not exist.
  Future<TransactionEntry?> delete(String id) async {
    final entry = await _repository.getById(id);
    if (entry == null) return null;
    await _repository.delete(id);
    return entry;
  }

  Future<void> restore(TransactionEntry entry) =>
      _db.into(_db.transactions).insertOnConflictUpdate(entry);
}

final transactionActionsProvider = Provider<TransactionActions>(
  (ref) => TransactionActions(
    ref.watch(transactionRepositoryProvider),
    ref.watch(appDatabaseProvider),
  ),
);
