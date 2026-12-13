import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/di/providers.dart';
import '../../core/network/app_exception.dart';
import '../../core/network/network_providers.dart';
import '../local/app_database.dart';
import '../remote/finco_api.dart';
import '../remote/transaction_mapper.dart';

class ImportResult {
  const ImportResult({
    required this.batchId,
    required this.fileName,
    required this.importedCount,
    required this.summary,
  });

  final String batchId;
  final String fileName;
  final int importedCount;
  final ImportSummaryDto summary;
}

/// Statement import: the server parses + dedups, the app shows a preview and
/// then mirrors the confirmed transactions into Drift.
class ImportRepository {
  ImportRepository(this._api, this._db, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final FincoApi _api;
  final AppDatabase _db;
  final DateTime Function() _clock;

  static const allowedExtensions = ['xls', 'xlsx', 'pdf'];

  /// Banks the server can parse, with logo URLs for the import screen.
  Future<List<BankDto>> supportedBanks() async {
    try {
      return await _api.getBanks();
    } catch (e) {
      throw AppException.from(e);
    }
  }

  Future<ImportPreviewDto> preview(String fileName, Uint8List bytes) async {
    try {
      return await _api.previewImport(MultipartFile.fromBytes(bytes, filename: fileName));
    } catch (e) {
      throw AppException.from(e);
    }
  }

  Future<ImportResult> confirm(String previewId, Iterable<int> acceptedRowIndexes) async {
    final ConfirmImportResponse response;
    try {
      response = await _api.confirmImport(
        previewId,
        ConfirmImportRequest(acceptedRowIndexes: acceptedRowIndexes.toList()..sort()),
      );
    } catch (e) {
      throw AppException.from(e);
    }
    await applyConfirmed(response);
    return ImportResult(
      batchId: response.batchId,
      fileName: response.fileName,
      importedCount: response.imported.length,
      summary: response.summary,
    );
  }

  /// Writes a confirmed import into Drift. Idempotent: upserts by id, so
  /// applying the same response twice never duplicates rows, and it never
  /// touches unrelated transactions.
  Future<void> applyConfirmed(ConfirmImportResponse response) async {
    final matcher = CategoryMatcher(await _db.select(_db.categories).get());
    await _db.transaction(() async {
      // Batch first: transactions reference it (foreign key).
      await _db.into(_db.importBatches).insertOnConflictUpdate(ImportBatchesCompanion(
            id: Value(response.batchId),
            fileName: Value(response.fileName),
            importedAt: Value(_clock()),
            newCount: Value(response.summary.newCount),
            existingCount: Value(response.summary.existingCount),
            conflictCount: Value(response.summary.conflictCount),
          ));
      for (final dto in response.imported) {
        final existing = await (_db.select(_db.transactions)..where((t) => t.id.equals(dto.id)))
            .getSingleOrNull();
        await _db.into(_db.transactions).insertOnConflictUpdate(remoteToCompanion(
              dto,
              // Keep a category the user picked locally if the server has none.
              categoryId: matcher.match(dto.categoryName, dto.type) ?? existing?.categoryId,
              importBatchId: response.batchId,
            ));
      }
    });
  }

  /// Local import history, newest first.
  Stream<List<ImportBatchEntry>> watchBatches() => (_db.select(_db.importBatches)
        ..orderBy([(b) => OrderingTerm.desc(b.importedAt)]))
      .watch();
}

final importRepositoryProvider = Provider<ImportRepository>(
  (ref) => ImportRepository(ref.watch(fincoApiProvider), ref.watch(appDatabaseProvider)),
);
