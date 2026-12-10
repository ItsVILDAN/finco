import 'package:drift/native.dart';
import 'package:finco/data/local/app_database.dart';
import 'package:finco/data/remote/finco_api.dart';
import 'package:finco/data/repositories/sync_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockApi extends Mock implements FincoApi {}

void main() {
  late AppDatabase db;
  late _MockApi api;
  late SharedPreferences prefs;
  late SyncRepository repo;

  setUpAll(() => registerFallbackValue(const SyncRequestDto(transactions: [])));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = AppDatabase(NativeDatabase.memory());
    api = _MockApi();
    repo = SyncRepository(api, db, prefs);
  });

  tearDown(() => db.close());

  test('pushes unsynced rows, marks them synced and pulls remote changes', () async {
    await db.into(db.transactions).insert(TransactionsCompanion.insert(
          id: 'local-1',
          type: TransactionType.expense,
          amountMinor: 1500,
          date: DateTime(2026, 11, 2, 12),
          source: TransactionSource.manual,
        ));

    when(() => api.syncTransactions(any())).thenAnswer(
        (_) async => const SyncResponseDto(syncedIds: ['local-1'], serverTime: 't1'));
    when(() => api.getTransactions(updatedSince: any(named: 'updatedSince'))).thenAnswer(
      (_) async => TransactionListDto(serverTime: '2026-12-01T00:00:00Z', transactions: [
        TransactionDto(
          id: 'remote-1',
          type: TransactionType.income,
          amountMinor: 900000,
          categoryName: 'Salary',
          description: 'Payroll',
          date: DateTime(2026, 11, 30),
          source: TransactionSource.manual,
          updatedAt: DateTime.utc(2026, 11, 30, 10),
        ),
      ]),
    );

    final report = await repo.syncNow();
    expect(report.pushed, 1);
    expect(report.pulled, 1);

    final sent = verify(() => api.syncTransactions(captureAny())).captured.single as SyncRequestDto;
    expect(sent.transactions.single.id, 'local-1');
    verify(() => api.getTransactions(updatedSince: null)).called(1);

    final rows = await db.select(db.transactions).get();
    expect(rows.every((t) => t.isSynced), isTrue);
    final remote = rows.firstWhere((t) => t.id == 'remote-1');
    expect(remote.categoryId, isNotNull);
    expect(prefs.getString(SyncRepository.cursorKey), '2026-12-01T00:00:00Z');

    // Second run: nothing to push, pull uses the stored cursor.
    when(() => api.getTransactions(updatedSince: any(named: 'updatedSince'))).thenAnswer(
        (_) async => const TransactionListDto(transactions: [], serverTime: 't2'));
    final again = await repo.syncNow();
    expect(again.pushed, 0);
    verify(() => api.getTransactions(updatedSince: '2026-12-01T00:00:00Z')).called(1);
  });
}
