import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/utils/money.dart';
import 'analytics_providers.dart';
import 'widgets/analytics_widgets.dart';

class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  static const chartMonths = 6;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(selectedMonthProvider);
    final range = DateRange.month(month);

    return Scaffold(
      appBar: AppBar(title: const Text('Analytics')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          const _MonthSelector(),
          const SizedBox(height: 8),
          _MonthSummary(range: range),
          const SizedBox(height: 16),
          SectionCard(
            title: 'Income vs expense',
            child: AsyncBody(
              height: 200,
              value: ref.watch(
                monthlySeriesProvider((endMonth: month, months: chartMonths)),
              ),
              builder: (data) =>
                  IncomeExpenseBarChart(data: data, highlightMonth: month),
            ),
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: 'Spending by category',
            child: AsyncBody(
              value: ref.watch(expensesByCategoryProvider(range)),
              builder: (data) => CategoryBreakdown(data: data),
            ),
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: 'Largest expenses',
            child: AsyncBody(
              value: ref.watch(largestTransactionsProvider(range)),
              builder: (items) => items.isEmpty
                  ? SizedBox(
                      height: 56,
                      child: Center(
                        child: Text(
                          'No expenses in ${DateFormat.MMMM().format(month)}',
                          style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                      ),
                    )
                  : Column(
                      children: [
                        for (final item in items)
                          TransactionSummaryTile(item: item),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthSelector extends ConsumerWidget {
  const _MonthSelector();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(selectedMonthProvider);
    final notifier = ref.read(selectedMonthProvider.notifier);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          tooltip: 'Previous month',
          icon: const Icon(Icons.chevron_left),
          onPressed: notifier.previous,
        ),
        Text(
          DateFormat.yMMMM().format(month),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        IconButton(
          tooltip: 'Next month',
          icon: const Icon(Icons.chevron_right),
          onPressed: notifier.canGoNext ? notifier.next : null,
        ),
      ],
    );
  }
}

class _MonthSummary extends ConsumerWidget {
  const _MonthSummary({required this.range});
  final DateRange range;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totals =
        ref.watch(periodTotalsProvider(range)).value ?? const PeriodTotals();
    return Row(
      children: [
        Expanded(
          child: _Stat(
            label: 'Income',
            amount: totals.incomeMinor,
            color: incomeColorOf(context),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _Stat(
            label: 'Expense',
            amount: totals.expenseMinor,
            color: expenseColorOf(context),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _Stat(
            label: 'Net',
            amount: totals.netMinor,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.amount, required this.color});
  final String label;
  final int amount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                formatMoney(amount),
                style: theme.textTheme.titleSmall?.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
