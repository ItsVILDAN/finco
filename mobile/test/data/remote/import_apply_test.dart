import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:finco/data/local/app_database.dart';
import 'package:finco/data/remote/finco_api.dart';
import 'package:finco/data/repositories/import_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockApi extends Mock implements FincoApi {}

TransactionDto _tx(String id, {String? category, String? externalId, int amount = 50000}) =>
    TransactionDto(
      id: id,
      type: TransactionType.expense,
      amountMinor: amount,
      categoryName: category,
      description: 'Row $id',
      date: DateTime(2026, 11, 3, 14, 22),
      source: TransactionSource.imported,
      externalId: externalId,
      fingerprint: 'fp-$id',
      updatedAt: DateTime.utc(2026, 11, 3, 15),
    );

void main() {
  late AppDatabase db;
  late _MockApi api;
  late ImportRepository repo;

  setUpAll(() => registerFallbackValue(const ConfirmImportRequest(acceptedRowIndexes: [])));

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    api = _MockApi();
    repo = ImportRepository(api, db, clock: () => DateTime(2026, 12, 1, 10));
  });

  tearDown(() => db.close());

  final response = ConfirmImportResponse(
    batchId: 'batch-1',
    fileName: 'statement.xlsx',
    imported: [_tx('s1', category: 'food', externalId: 'BANK-1'), _tx('s2', category: 'Unknown')],
    summary: const ImportSummaryDto(newCount: 2, existingCount: 3, conflictCount: 1),
  );

  test('confirm writes transactions + an import batch, re-applying does not duplicate', () async {
    // An unrelated manual transaction must survive the import untouched.
    await db.into(db.transactions).insert(TransactionsCompanion.insert(
          id: 'manual-1',
          type: TransactionType.income,
          amountMinor: 100,
          date: DateTime(2026, 11, 1),
          source: TransactionSource.manual,
        ));

    when(() => api.confirmImport('p1', any())).thenAnswer((_) async => response);
    final result = await repo.confirm('p1', {1, 0});

    expect(result.importedCount, 2);
    final captured =
        verify(() => api.confirmImport('p1', captureAny())).captured.single as ConfirmImportRequest;
    expect(captured.acceptedRowIndexes, [0, 1]);

    Future<void> expectState() async {
      final txs = await (db.select(db.transactions)..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
      expect(txs.map((t) => t.id), ['manual-1', 's1', 's2']);

      final s1 = txs[1];
      expect(s1.source, TransactionSource.imported);
      expect(s1.externalId, 'BANK-1');
      expect(s1.fingerprint, 'fp-s1');
      expect(s1.isSynced, isTrue);
      expect(s1.importBatchId, 'batch-1');
      final food = await (db.select(db.categories)..where((c) => c.name.equals('Food'))).getSingle();
      expect(s1.categoryId, food.id, reason: 'category matched case-insensitively by name');
      expect(txs[2].categoryId, isNull, reason: 'unknown category -> null');
      expect(txs[0].source, TransactionSource.manual);
      expect(txs[0].importBatchId, isNull);

      final batches = await db.select(db.importBatches).get();
      expect(batches, hasLength(1));
      expect(batches.single.fileName, 'statement.xlsx');
      expect(batches.single.newCount, 2);
      expect(batches.single.existingCount, 3);
      expect(batches.single.conflictCount, 1);
    }

    await expectState();

    // Re-applying the same confirmed rows is idempotent.
    await repo.applyConfirmed(response);
    await expectState();
  });

  test('history stream emits new batches', () async {
    final stream = repo.watchBatches();
    expect(await stream.first, isEmpty);
    await repo.applyConfirmed(response);
    expect((await stream.first).single.id, 'batch-1');
  });
}
