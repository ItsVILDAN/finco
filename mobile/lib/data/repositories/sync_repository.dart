import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/di/providers.dart';
import '../../core/network/app_exception.dart';
import '../../core/network/network_providers.dart';
import '../local/app_database.dart';
import '../remote/finco_api.dart';
import '../remote/transaction_mapper.dart';

class SyncReport {
  const SyncReport({required this.pushed, required this.pulled});
  final int pushed;
  final int pulled;
}

/// Two-way sync between Drift and the backend:
/// 1. push local rows with `isSynced = false` to `/transactions/sync`;
/// 2. pull `/transactions?updated_since=<last server_time>` and upsert.
///
/// Local data stays the source of truth for the UI; a failed sync only
/// leaves rows marked unsynced for the next attempt.
class SyncRepository {
  SyncRepository(this._api, this._db, this._prefs);

  final FincoApi _api;
  final AppDatabase _db;
  final SharedPreferences _prefs;

  static const cursorKey = 'sync.last_server_time';

  Future<SyncReport> syncNow() async {
    try {
      final pushed = await push();
      final pulled = await pull();
      return SyncReport(pushed: pushed, pulled: pulled);
    } catch (e) {
      throw AppException.from(e);
    }
  }

  Future<int> push() async {
    final t = _db.transactions;
    final c = _db.categories;
    final rows = await (_db.select(t).join([leftOuterJoin(c, c.id.equalsExp(t.categoryId))])
          ..where(t.isSynced.equals(false)))
        .get();
    if (rows.isEmpty) return 0;

    final sent = <String, DateTime>{};
    final dtos = <TransactionDto>[];
    for (final row in rows) {
      final tx = row.readTable(t);
      sent[tx.id] = tx.updatedAt;
      dtos.add(localToDto(tx, categoryName: row.readTableOrNull(c)?.name));
    }

    final res = await _api.syncTransactions(SyncRequestDto(transactions: dtos));
    await _db.transaction(() async {
      for (final id in res.syncedIds) {
        final updatedAt = sent[id];
        if (updatedAt == null) continue;
        // Skip rows edited again while the request was in flight.
        await (_db.update(t)..where((x) => x.id.equals(id) & x.updatedAt.equals(updatedAt)))
            .write(const TransactionsCompanion(isSynced: Value(true)));
      }
    });
    return res.syncedIds.length;
  }

  Future<int> pull() async {
    final res = await _api.getTransactions(updatedSince: _prefs.getString(cursorKey));
    final matcher = CategoryMatcher(await _db.select(_db.categories).get());
    var applied = 0;
    await _db.transaction(() async {
      for (final dto in res.transactions) {
        final local = await (_db.select(_db.transactions)..where((x) => x.id.equals(dto.id)))
            .getSingleOrNull();
        // A newer unsynced local edit wins; it will be pushed next time.
        if (local != null && !local.isSynced && local.updatedAt.isAfter(dto.updatedAt)) continue;
        await _db.into(_db.transactions).insertOnConflictUpdate(remoteToCompanion(
              dto,
              categoryId: matcher.match(dto.categoryName, dto.type) ?? local?.categoryId,
            ));
        applied++;
      }
    });
    await _prefs.setString(cursorKey, res.serverTime);
    return applied;
  }

  /// Forget the pull cursor (e.g. after signing out) so the next account
  /// starts with a full pull.
  Future<void> resetCursor() => _prefs.remove(cursorKey);
}

final syncRepositoryProvider = Provider<SyncRepository>((ref) => SyncRepository(
      ref.watch(fincoApiProvider),
      ref.watch(appDatabaseProvider),
      ref.watch(sharedPreferencesProvider),
    ));
