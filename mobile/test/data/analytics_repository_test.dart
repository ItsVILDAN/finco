import 'package:drift/native.dart';
import 'package:finco/data/local/app_database.dart';
import 'package:finco/data/repositories/analytics_repository.dart';
import 'package:finco/data/repositories/transaction_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late AnalyticsRepository analytics;
  late TransactionRepository transactions;
  late Map<String, int> categoryIds;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    analytics = AnalyticsRepository(db);
    transactions = TransactionRepository(db);
    categoryIds = {for (final c in await db.select(db.categories).get()) c.name: c.id};
  });

  tearDown(() => db.close());

  Future<String> add(TransactionType type, int amount, DateTime date, {String? category, String desc = ''}) =>
      transactions.save(TransactionDraft(
        type: type,
        amountMinor: amount,
        date: date,
        categoryId: category == null ? null : categoryIds[category],
        description: desc,
      ));

  test('balance is all-time income minus expense and updates reactively', () async {
    expect(await analytics.watchBalance().first, 0);

    await add(TransactionType.income, 100000, DateTime(2026, 1, 10, 12), category: 'Salary');
    await add(TransactionType.expense, 25050, DateTime(2026, 2, 3, 12), category: 'Food');
    await add(TransactionType.expense, 4950, DateTime(2025, 12, 31, 12));

    expect(await analytics.watchBalance().first, 70000);

    // The stream re-emits after a change.
    final stream = analytics.watchBalance();
    final expectation = expectLater(stream, emitsThrough(80000));
    await add(TransactionType.income, 10000, DateTime(2026, 3, 1, 12));
    await expectation;
  });

  test('totals only include transactions inside the half-open range', () async {
    await add(TransactionType.income, 50000, DateTime(2026, 3, 1)); // first instant of March
    await add(TransactionType.expense, 12000, DateTime(2026, 3, 15, 9));
    await add(TransactionType.expense, 3000, DateTime(2026, 3, 31, 23, 59));
    await add(TransactionType.expense, 99999, DateTime(2026, 4, 1)); // excluded (upper bound)
    await add(TransactionType.income, 77777, DateTime(2026, 2, 28, 23, 59)); // excluded

    final totals = await analytics.watchTotals(DateRange.month(DateTime(2026, 3, 20))).first;
    expect(totals.incomeMinor, 50000);
    expect(totals.expenseMinor, 15000);
    expect(totals.netMinor, 35000);
  });

  test('monthly series is zero-filled, ordered and bucketed by month', () async {
    await add(TransactionType.income, 1000, DateTime(2026, 1, 15, 12));
    await add(TransactionType.expense, 400, DateTime(2026, 1, 20, 12));
    await add(TransactionType.expense, 600, DateTime(2026, 3, 5, 12));
    await add(TransactionType.expense, 100, DateTime(2026, 3, 25, 12));
    await add(TransactionType.expense, 5000, DateTime(2025, 9, 1, 12)); // outside the window

    final series = await analytics.watchMonthlySeries(endMonth: DateTime(2026, 3), months: 4).first;
    expect(series.map((m) => m.month), [
      DateTime(2025, 12),
      DateTime(2026, 1),
      DateTime(2026, 2),
      DateTime(2026, 3),
    ]);
    expect(series.map((m) => m.incomeMinor), [0, 1000, 0, 0]);
    expect(series.map((m) => m.expenseMinor), [0, 400, 0, 700]);
  });

  test('expenses by category are grouped, sorted and include category details', () async {
    final day = DateTime(2026, 5, 10, 12);
    await add(TransactionType.expense, 3000, day, category: 'Food');
    await add(TransactionType.expense, 2000, day, category: 'Food');
    await add(TransactionType.expense, 7000, day, category: 'Bills');
    await add(TransactionType.expense, 500, day); // uncategorized
    await add(TransactionType.income, 90000, day, category: 'Salary'); // income ignored

    final byCategory = await analytics.watchExpensesByCategory(DateRange.month(day)).first;
    expect(byCategory.map((c) => c.name), ['Bills', 'Food', AnalyticsRepository.uncategorizedName]);
    expect(byCategory.map((c) => c.amountMinor), [7000, 5000, 500]);
    final food = byCategory[1];
    expect(food.categoryId, categoryIds['Food']);
    expect(food.iconCodePoint, isNonZero);
    expect(byCategory.last.categoryId, isNull);
  });

  test('largest transactions are expenses sorted by amount with a limit', () async {
    final day = DateTime(2026, 6, 2, 12);
    await add(TransactionType.expense, 100, day, desc: 'small');
    await add(TransactionType.expense, 900, day, desc: 'big', category: 'Shopping');
    await add(TransactionType.expense, 500, day, desc: 'mid');
    await add(TransactionType.income, 99999, day, desc: 'salary');
    await add(TransactionType.expense, 100000, DateTime(2026, 7, 1, 12), desc: 'next month');

    final largest = await analytics.watchLargestTransactions(DateRange.month(day), limit: 2).first;
    expect(largest.map((e) => e.transaction.description), ['big', 'mid']);
    expect(largest.first.category?.name, 'Shopping');
  });

  test('own-account transfers move the balance but are not income or spending', () async {
    final day = DateTime(2026, 6, 2, 12);
    await add(TransactionType.income, 50000, day, category: AppDatabase.ownAccountsCategory, desc: 'in');
    await add(TransactionType.expense, 20000, day, category: AppDatabase.ownAccountsCategory, desc: 'out');
    await add(TransactionType.expense, 3000, day, category: 'Food', desc: 'lunch');
    await add(TransactionType.income, 1000, day, desc: 'uncategorized');

    expect(await analytics.watchBalance().first, 50000 - 20000 - 3000 + 1000);
    final range = DateRange.month(day);
    final totals = await analytics.watchTotals(range).first;
    expect(totals.incomeMinor, 1000);
    expect(totals.expenseMinor, 3000);
    final series = await analytics.watchMonthlySeries(endMonth: day, months: 1).first;
    expect(series.single.incomeMinor, 1000);
    expect(series.single.expenseMinor, 3000);
    final byCategory = await analytics.watchExpensesByCategory(range).first;
    expect(byCategory.map((c) => c.name), ['Food']);
    final largest = await analytics.watchLargestTransactions(range).first;
    expect(largest.map((e) => e.transaction.description), ['lunch']);
  });
}
