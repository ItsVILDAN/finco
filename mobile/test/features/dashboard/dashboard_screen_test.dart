import 'package:finco/core/theme/app_theme.dart';
import 'package:finco/core/utils/money.dart';
import 'package:finco/data/local/app_database.dart';
import 'package:finco/data/repositories/transaction_repository.dart';
import 'package:finco/features/analytics/analytics_providers.dart';
import 'package:finco/features/dashboard/dashboard_providers.dart';
import 'package:finco/features/dashboard/dashboard_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime(2026, 3, 15, 12);

TransactionWithCategory _tx(String id, TransactionType type, int amount, String description) =>
    TransactionWithCategory(
      TransactionEntry(
        id: id,
        type: type,
        amountMinor: amount,
        currency: 'KGS',
        description: description,
        date: _now,
        source: TransactionSource.manual,
        isSynced: false,
        createdAt: _now,
        updatedAt: _now,
      ),
      const CategoryEntry(
        id: 1,
        name: 'Food',
        type: TransactionType.expense,
        iconCodePoint: 0xe532,
        colorValue: 0xFFFF9800,
        excludeFromStats: false,
      ),
    );

Widget _app({required List<TransactionWithCategory> recent, int balance = 0, ThemeData? theme}) =>
    ProviderScope(
      overrides: [
        analyticsClockProvider.overrideWithValue(() => _now),
        recentTransactionsProvider.overrideWith((ref) => Stream.value(recent)),
        balanceProvider.overrideWith((ref) => Stream.value(balance)),
        periodTotalsProvider.overrideWith(
          (ref, range) => Stream.value(const PeriodTotals(incomeMinor: 500000, expenseMinor: 120000)),
        ),
        monthlySeriesProvider.overrideWith(
          (ref, args) => Stream.value([
            for (var i = 0; i < args.months; i++)
              MonthlyTotals(
                month: DateTime(args.endMonth.year, args.endMonth.month - args.months + 1 + i),
                incomeMinor: 100000 * i,
                expenseMinor: 50000 * i,
              ),
          ]),
        ),
      ],
      child: MaterialApp(theme: theme ?? AppTheme.light(), home: const DashboardScreen()),
    );

void main() {
  testWidgets('shows balance, period totals and recent transactions', (tester) async {
    await tester.pumpWidget(_app(
      balance: 1234567,
      recent: [_tx('a', TransactionType.expense, 25000, 'Lunch')],
    ));
    await tester.pumpAndSettle();

    expect(find.text('Total balance'), findsOneWidget);
    expect(find.text(formatMoney(1234567)), findsOneWidget);
    expect(find.text('+${formatMoney(500000)}'), findsOneWidget);
    expect(find.text('−${formatMoney(120000)}'), findsOneWidget);
    expect(find.text('This month'), findsWidgets);
    expect(find.text('AI insights'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Lunch'), 200);
    expect(find.text('Lunch'), findsOneWidget);
    expect(find.text('See all'), findsOneWidget);
  });

  testWidgets('switching the period updates the selected segment', (tester) async {
    await tester.pumpWidget(_app(recent: [_tx('a', TransactionType.income, 100, 'Pay')]));
    await tester.pumpAndSettle();

    await tester.tap(find.text('This year'));
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(tester.element(find.byType(DashboardScreen)));
    expect(container.read(dashboardPeriodProvider), DashboardPeriod.thisYear);
  });

  testWidgets('shows a friendly empty state without transactions (dark theme)', (tester) async {
    await tester.pumpWidget(_app(recent: const [], theme: AppTheme.dark()));
    await tester.pumpAndSettle();

    expect(find.text('Welcome to Finco'), findsOneWidget);
    expect(find.text('Add transaction'), findsOneWidget);
    expect(find.text('Import statement'), findsOneWidget);
    expect(find.byKey(const Key('balanceCard')), findsNothing);
  });
}
