import 'package:finco/data/local/app_database.dart';
import 'package:finco/data/repositories/transaction_repository.dart';
import 'package:finco/features/transactions/application/transaction_grouping.dart';
import 'package:finco/features/transactions/widgets/transaction_visuals.dart';
import 'package:flutter_test/flutter_test.dart';

TransactionWithCategory tx(String id, DateTime date, int amount, TransactionType type) =>
    TransactionWithCategory(
      TransactionEntry(
        id: id,
        type: type,
        amountMinor: amount,
        currency: 'KGS',
        description: id,
        date: date,
        source: TransactionSource.manual,
        isSynced: false,
        createdAt: date,
        updatedAt: date,
      ),
      null,
    );

void main() {
  test('groups consecutive transactions by calendar day with net totals', () {
    final groups = groupTransactionsByDay([
      tx('a', DateTime(2026, 12, 10, 18), 50000, TransactionType.income),
      tx('b', DateTime(2026, 12, 10, 9), 12000, TransactionType.expense),
      tx('c', DateTime(2026, 12, 8, 23, 59), 300, TransactionType.expense),
    ]);

    expect(groups, hasLength(2));
    expect(groups[0].day, DateTime(2026, 12, 10));
    expect(groups[0].items.map((e) => e.transaction.id), ['a', 'b']);
    expect(groups[0].netMinor, 38000);
    expect(groups[1].netMinor, -300);
  });

  test('formatting helpers', () {
    final now = DateTime(2026, 12, 10, 12);
    expect(formatDayHeader(DateTime(2026, 12, 10), now: now), 'Today');
    expect(formatDayHeader(DateTime(2026, 12, 9), now: now), 'Yesterday');
    expect(formatDayHeader(DateTime(2026, 12, 1), now: now), 'Tuesday, 1 December');
    expect(formatSignedMoney(-123456, 'KGS'), '−1,234.56 KGS');
    expect(formatSignedMoney(500, 'KGS'), '+5.00 KGS');
  });
}
