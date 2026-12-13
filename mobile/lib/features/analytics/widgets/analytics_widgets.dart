import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/money.dart';
import '../../../data/local/app_database.dart';
import '../../../data/repositories/analytics_repository.dart';
import '../../../data/repositories/transaction_repository.dart';
import '../../transactions/widgets/transaction_visuals.dart';

// Constant icons so release builds can still tree-shake the icon font
// (a non-const `IconData(codePoint)` would break `flutter build apk`).
const _knownIcons = <IconData>[
  Icons.restaurant,
  Icons.directions_bus,
  Icons.shopping_bag,
  Icons.receipt_long,
  Icons.local_hospital,
  Icons.movie,
  Icons.swap_horiz,
  Icons.more_horiz,
  Icons.work,
  Icons.card_giftcard,
  Icons.attach_money,
  Icons.help_outline,
];

IconData categoryIconData(int? codePoint) {
  if (codePoint == null) return Icons.help_outline;
  for (final icon in _knownIcons) {
    if (icon.codePoint == codePoint) return icon;
  }
  return Icons.category;
}

/// Theme-aware income/expense colours (lighter tones in dark mode).
Color incomeColorOf(BuildContext context) => FincoColors.of(context).income;

Color expenseColorOf(BuildContext context) => FincoColors.of(context).expense;

String _compact(double value) =>
    NumberFormat.compact(locale: 'en_US').format(value);

/// Card with a title, optional trailing action and body.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    ),
  );
}

/// Renders an [AsyncValue] with compact loading / error placeholders.
class AsyncBody<T> extends StatelessWidget {
  const AsyncBody({
    super.key,
    required this.value,
    required this.builder,
    this.height = 120,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) builder;
  final double height;

  @override
  Widget build(BuildContext context) => value.when(
    data: builder,
    loading: () => SizedBox(
      height: height,
      child: const Center(child: CircularProgressIndicator()),
    ),
    error: (e, _) => SizedBox(
      height: height,
      child: Center(
        child: Text(
          'Could not load data',
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ),
    ),
  );
}

/// Grouped income vs expense bars, one group per month.
class IncomeExpenseBarChart extends StatelessWidget {
  const IncomeExpenseBarChart({
    super.key,
    required this.data,
    this.highlightMonth,
    this.height = 200,
  });

  final List<MonthlyTotals> data;
  final DateTime? highlightMonth;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Chart series use blue/amber (not green/red) so the two bars stay
    // distinguishable for colour-blind users; the legend names them.
    final tokens = FincoColors.of(context);
    final income = tokens.chartIncome;
    final expense = tokens.chartExpense;
    final maxY = data.fold<double>(0, (m, e) {
      final v =
          (e.incomeMinor > e.expenseMinor ? e.incomeMinor : e.expenseMinor) /
          100;
      return v > m ? v : m;
    });
    final top = maxY == 0 ? 100.0 : maxY * 1.15;
    final labelStyle = Theme.of(context).textTheme.labelSmall
        ?.copyWith(color: scheme.onSurfaceVariant);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: height,
          child: BarChart(
            BarChartData(
              maxY: top,
              alignment: BarChartAlignment.spaceAround,
              borderData: FlBorderData(show: false),
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: top / 4,
                getDrawingHorizontalLine: (_) => FlLine(
                  color: scheme.outlineVariant.withValues(alpha: 0.5),
                  strokeWidth: 1,
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 40,
                    interval: top / 4,
                    getTitlesWidget: (value, meta) => value == meta.max
                        ? const SizedBox.shrink()
                        : SideTitleWidget(
                            meta: meta,
                            child: Text(_compact(value), style: labelStyle),
                          ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    getTitlesWidget: (value, meta) {
                      final i = value.toInt();
                      if (i < 0 || i >= data.length) {
                        return const SizedBox.shrink();
                      }
                      final m = data[i].month;
                      final selected =
                          highlightMonth != null &&
                          m.year == highlightMonth!.year &&
                          m.month == highlightMonth!.month;
                      return SideTitleWidget(
                        meta: meta,
                        child: Text(
                          DateFormat.MMM().format(m),
                          style: labelStyle?.copyWith(
                            fontWeight: selected ? FontWeight.bold : null,
                            color: selected ? scheme.primary : null,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => scheme.inverseSurface,
                  getTooltipItem: (group, groupIndex, rod, rodIndex) =>
                      BarTooltipItem(
                        '${rodIndex == 0 ? 'Income' : 'Expense'}\n${formatMoney((rod.toY * 100).round())}',
                        TextStyle(color: scheme.onInverseSurface, fontSize: 12),
                      ),
                ),
              ),
              barGroups: [
                for (var i = 0; i < data.length; i++)
                  BarChartGroupData(
                    x: i,
                    barsSpace: 3,
                    barRods: [
                      _rod(data[i].incomeMinor / 100, income),
                      _rod(data[i].expenseMinor / 100, expense),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            LegendDot(color: income, label: 'Income'),
            const SizedBox(width: 16),
            LegendDot(color: expense, label: 'Expense'),
          ],
        ),
      ],
    );
  }

  BarChartRodData _rod(double y, Color color) => BarChartRodData(
    toY: y,
    color: color,
    width: 10,
    borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
  );
}

class LegendDot extends StatelessWidget {
  const LegendDot({super.key, required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Text(label, style: Theme.of(context).textTheme.labelMedium),
    ],
  );
}

/// Expenses by category as labelled horizontal bars (easier to compare than
/// a donut): colour swatch, name, amount, share and a proportional bar.
class CategoryBreakdown extends StatelessWidget {
  const CategoryBreakdown({super.key, required this.data, this.maxRows = 6});

  final List<CategoryTotal> data;
  final int maxRows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = FincoColors.of(context);
    final rows = _rows();
    final total = rows.fold<int>(0, (s, e) => s + e.amountMinor);
    if (total == 0) {
      return SizedBox(
        height: 80,
        child: Center(
          child: Text(
            'No expenses in this period',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'Spent ',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              TextSpan(
                text: formatMoney(total),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontFeatures: AppTheme.tabular,
                ),
              ),
            ],
          ),
          style: theme.textTheme.bodyLarge,
        ),
        const SizedBox(height: 12),
        for (final r in rows) ...[
          Builder(
            builder: (context) {
              final share = r.amountMinor / total;
              final color = Color(r.colorValue);
              return Semantics(
                label:
                    '${r.name}: ${formatMoney(r.amountMinor)}, ${_pct(share)}',
                excludeSemantics: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            r.name,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Text(
                          formatMoney(r.amountMinor),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            fontFeatures: AppTheme.tabular,
                          ),
                        ),
                        SizedBox(
                          width: 48,
                          child: Text(
                            _pct(share),
                            textAlign: TextAlign.end,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontFeatures: AppTheme.tabular,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    _ShareBar(share: share, color: color, track: tokens.track),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 14),
        ],
      ],
    );
  }

  static String _pct(double share) {
    final p = share * 100;
    return '${p.toStringAsFixed(p < 10 ? 1 : 0)}%';
  }

  /// Top categories, the rest merged into "Other categories".
  List<CategoryTotal> _rows() {
    final sorted = [...data]
      ..sort((a, b) => b.amountMinor.compareTo(a.amountMinor));
    if (sorted.length <= maxRows) return sorted;
    final head = sorted.take(maxRows - 1).toList();
    final rest = sorted
        .skip(maxRows - 1)
        .fold<int>(0, (s, e) => s + e.amountMinor);
    return [
      ...head,
      CategoryTotal(
        categoryId: null,
        name: 'Other categories',
        iconCodePoint: Icons.more_horiz.codePoint,
        colorValue: Colors.blueGrey.toARGB32(),
        amountMinor: rest,
      ),
    ];
  }
}

/// Horizontal share bar. [AnimatedContainer] grows/shrinks the fill whenever the
/// share changes (e.g. switching month), and jumps instantly when the user has
/// asked the system to reduce motion.
class _ShareBar extends StatelessWidget {
  const _ShareBar({required this.share, required this.color, required this.track});

  final double share;
  final Color color;
  final Color track;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return LayoutBuilder(
      builder: (context, constraints) => Container(
        height: 8,
        decoration: BoxDecoration(color: track, borderRadius: BorderRadius.circular(4)),
        alignment: Alignment.centerLeft,
        child: AnimatedContainer(
          duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 450),
          curve: Curves.easeOutCubic,
          width: constraints.maxWidth * share.clamp(0.0, 1.0),
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
        ),
      ),
    );
  }
}

/// List tile for a transaction; tapping opens the edit screen.
class TransactionSummaryTile extends StatelessWidget {
  const TransactionSummaryTile({super.key, required this.item});

  final TransactionWithCategory item;

  @override
  Widget build(BuildContext context) {
    final t = item.transaction;
    final c = item.category;
    final isIncome = t.type == TransactionType.income;
    final amountColor = isIncome
        ? incomeColorOf(context)
        : expenseColorOf(context);
    final title = t.description.isNotEmpty
        ? t.description
        : (c?.name ?? 'Transaction');
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CategoryAvatar(category: c),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${c?.name ?? AnalyticsRepository.uncategorizedName} · '
        '${DateFormat.yMMMd().format(t.date)}',
      ),
      trailing: Text(
        '${isIncome ? '+' : '−'}${formatMoney(t.amountMinor, t.currency)}',
        semanticsLabel: '${t.type.label} ${formatMoney(t.amountMinor, t.currency)}',
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(color: amountColor, fontFeatures: AppTheme.tabular),
      ),
      onTap: () => context.push(AppRoutes.editTransaction(t.id), extra: c),
    );
  }
}
