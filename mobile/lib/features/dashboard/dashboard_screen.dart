import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/utils/money.dart';
import '../../data/repositories/transaction_repository.dart';
import '../analytics/analytics_providers.dart';
import '../analytics/widgets/analytics_widgets.dart';
import 'dashboard_providers.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recent = ref.watch(recentTransactionsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Finco')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(AppRoutes.newTransaction),
        icon: const Icon(Icons.add),
        label: const Text('Add'),
      ),
      body: recent.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => _ErrorState(onRetry: () => ref.invalidate(recentTransactionsProvider)),
        data: (items) => items.isEmpty ? const _EmptyState() : _DashboardBody(recent: items),
      ),
    );
  }
}

class _DashboardBody extends ConsumerWidget {
  const _DashboardBody({required this.recent});
  final List<TransactionWithCategory> recent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(analyticsClockProvider)();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        const _PeriodSelector(),
        const SizedBox(height: 12),
        const _BalanceCard(),
        const SizedBox(height: 12),
        const _QuickActions(),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Last 6 months',
          child: AsyncBody(
            height: 200,
            value: ref.watch(monthlySeriesProvider((endMonth: monthStart(now), months: 6))),
            builder: (data) => IncomeExpenseBarChart(data: data, height: 180),
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Recent transactions',
          trailing: TextButton(
            onPressed: () => context.go(AppRoutes.transactions),
            child: const Text('See all'),
          ),
          child: Column(children: [for (final item in recent) TransactionSummaryTile(item: item)]),
        ),
      ],
    );
  }
}

class _PeriodSelector extends ConsumerWidget {
  const _PeriodSelector();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(dashboardPeriodProvider);
    return SegmentedButton<DashboardPeriod>(
      showSelectedIcon: false,
      segments: [
        for (final p in DashboardPeriod.values) ButtonSegment(value: p, label: Text(p.label)),
      ],
      selected: {period},
      onSelectionChanged: (s) => ref.read(dashboardPeriodProvider.notifier).select(s.first),
    );
  }
}

class _BalanceCard extends ConsumerWidget {
  const _BalanceCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final balance = ref.watch(balanceProvider);
    final period = ref.watch(dashboardPeriodProvider);
    final totals = ref.watch(periodTotalsProvider(ref.watch(dashboardRangeProvider)));
    final t = totals.value ?? const PeriodTotals();

    return Card(
      key: const Key('balanceCard'),
      margin: EdgeInsets.zero,
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Balance', style: theme.textTheme.labelLarge?.copyWith(color: scheme.onPrimaryContainer)),
          const SizedBox(height: 4),
          balance.when(
            data: (b) => FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                formatMoney(b),
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: scheme.onPrimaryContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            loading: () => const SizedBox(height: 36, child: LinearProgressIndicator()),
            error: (_, _) => Text('—', style: theme.textTheme.headlineMedium),
          ),
          const SizedBox(height: 16),
          Text(period.label, style: theme.textTheme.labelMedium?.copyWith(color: scheme.onPrimaryContainer)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: _TotalTile(
                icon: Icons.arrow_downward,
                label: 'Income',
                amount: t.incomeMinor,
                color: incomeColorOf(context),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _TotalTile(
                icon: Icons.arrow_upward,
                label: 'Expense',
                amount: t.expenseMinor,
                color: expenseColorOf(context),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

class _TotalTile extends StatelessWidget {
  const _TotalTile({required this.icon, required this.label, required this.amount, required this.color});
  final IconData icon;
  final String label;
  final int amount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(children: [
        CircleAvatar(
          radius: 16,
          backgroundColor: color.withValues(alpha: 0.15),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: theme.textTheme.labelSmall),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(formatMoney(amount), style: theme.textTheme.titleSmall?.copyWith(color: color)),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: FilledButton.tonalIcon(
            onPressed: () => context.push(AppRoutes.import),
            icon: const Icon(Icons.upload_file),
            label: const Text('Import'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: FilledButton.tonalIcon(
            onPressed: () => context.push(AppRoutes.assistant),
            icon: const Icon(Icons.auto_awesome),
            label: const Text('AI insights'),
          ),
        ),
      ]);
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.account_balance_wallet_outlined, size: 72, color: theme.colorScheme.primary),
          const SizedBox(height: 16),
          Text('Welcome to Finco', style: theme.textTheme.headlineSmall, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(
            'No transactions yet. Add your first one or import a bank statement to see your balance and spending.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () => context.push(AppRoutes.newTransaction),
            icon: const Icon(Icons.add),
            label: const Text('Add transaction'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => context.push(AppRoutes.import),
            icon: const Icon(Icons.upload_file),
            label: const Text('Import statement'),
          ),
        ]),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.error_outline, size: 48, color: Theme.of(context).colorScheme.error),
          const SizedBox(height: 8),
          const Text('Something went wrong while loading your data.'),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ]),
      );
}
