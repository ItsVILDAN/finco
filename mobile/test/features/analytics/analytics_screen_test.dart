import 'package:fl_chart/fl_chart.dart';
import 'package:finco/core/theme/app_theme.dart';
import 'package:finco/data/local/app_database.dart';
import 'package:finco/data/repositories/transaction_repository.dart';
import 'package:finco/features/analytics/analytics_providers.dart';
import 'package:finco/features/analytics/analytics_screen.dart';
import 'package:finco/features/analytics/widgets/analytics_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime(2026, 3, 15, 12);

Widget _app({required List<CategoryTotal> categories, ThemeData? theme}) => ProviderScope(
      overrides: [
        analyticsClockProvider.overrideWithValue(() => _now),
        periodTotalsProvider.overrideWith(
          (ref, range) => Stream.value(const PeriodTotals(incomeMinor: 300000, expenseMinor: 100000)),
        ),
        monthlySeriesProvider.overrideWith(
          (ref, args) => Stream.value([
            for (var i = 0; i < args.months; i++)
              MonthlyTotals(
                month: DateTime(args.endMonth.year, args.endMonth.month - args.months + 1 + i),
                incomeMinor: 200000,
                expenseMinor: 80000 + 10000 * i,
              ),
          ]),
        ),
        expensesByCategoryProvider.overrideWith((ref, range) => Stream.value(categories)),
        largestTransactionsProvider.overrideWith(
          (ref, range) => Stream.value([
            TransactionWithCategory(
              TransactionEntry(
                id: 'x',
                type: TransactionType.expense,
                amountMinor: 75000,
                currency: 'KGS',
                description: 'Rent',
                date: _now,
                source: TransactionSource.manual,
                isSynced: false,
                createdAt: _now,
                updatedAt: _now,
              ),
              null,
            ),
          ]),
        ),
      ],
      child: MaterialApp(theme: theme ?? AppTheme.light(), home: const AnalyticsScreen()),
    );

void main() {
  testWidgets('renders charts, category legend with percentages and largest list', (tester) async {
    await tester.pumpWidget(_app(categories: const [
      CategoryTotal(categoryId: 1, name: 'Food', iconCodePoint: 0, colorValue: 0xFFFF9800, amountMinor: 75000),
      CategoryTotal(categoryId: 2, name: 'Bills', iconCodePoint: 0, colorValue: 0xFFF44336, amountMinor: 25000),
    ]));
    await tester.pumpAndSettle();

    expect(find.text('March 2026'), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Food'), 200);
    expect(find.byType(CategoryBreakdown), findsOneWidget);
    expect(find.text('75%'), findsOneWidget);
    expect(find.text('25%'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Rent'), 200);
    expect(find.text('Rent'), findsOneWidget);
  });

  testWidgets('month selector moves back and shows empty category state (dark)', (tester) async {
    await tester.pumpWidget(_app(categories: const [], theme: AppTheme.dark()));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    expect(find.text('February 2026'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('No expenses in this period'), 200);
    expect(find.text('No expenses in this period'), findsOneWidget);
  });
}
