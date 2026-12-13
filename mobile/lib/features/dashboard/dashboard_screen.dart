import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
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
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              DateFormat.yMMMM().format(DateTime.now()),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            Text('Overview', style: theme.textTheme.headlineSmall),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton.outlined(
              tooltip: 'AI insights',
              style: IconButton.styleFrom(
                minimumSize: const Size(44, 44),
                side: BorderSide(color: FincoColors.of(context).border),
                backgroundColor: theme.cardColor,
                foregroundColor: theme.colorScheme.primary,
              ),
              onPressed: () => context.push(AppRoutes.assistant),
              icon: const Icon(Icons.auto_awesome_outlined),
            ),
          ),
        ],
      ),
      body: recent.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => _ErrorState(
          onRetry: () => ref.invalidate(recentTransactionsProvider),
        ),
        data: (items) =>
            items.isEmpty ? const _EmptyState() : _DashboardBody(recent: items),
      ),
    );
  }
}

class _DashboardBody extends ConsumerStatefulWidget {
  const _DashboardBody({required this.recent});
  final List<TransactionWithCategory> recent;

  @override
  ConsumerState<_DashboardBody> createState() => _DashboardBodyState();
}

/// Sections fade and slide in one after another when the dashboard opens.
/// The [AnimationController] is created in [initState] and disposed in
/// [dispose]; with "reduce motion" enabled it starts already completed.
class _DashboardBodyState extends ConsumerState<_DashboardBody>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_entrance.isAnimating || _entrance.isCompleted) return;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _entrance.value = 1;
    } else {
      _entrance.forward();
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  /// Section [index] animates during its own slice of the controller's timeline.
  Widget _staggered(int index, Widget child) {
    final start = (index * 0.12).clamp(0.0, 0.6);
    final curved = CurvedAnimation(
      parent: _entrance,
      curve: Interval(start, start + 0.4, curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.08),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final recent = widget.recent;
    final now = ref.watch(analyticsClockProvider)();
    var i = 0;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        _staggered(i++, const _PeriodSelector()),
        const SizedBox(height: 16),
        _staggered(i++, const _BalanceCard()),
        const SizedBox(height: 16),
        _staggered(i++, const _QuickActions()),
        const SizedBox(height: 16),
        _staggered(
          i++,
          SectionCard(
            title: 'Last 6 months',
            child: AsyncBody(
              height: 200,
              value: ref.watch(
                monthlySeriesProvider((endMonth: monthStart(now), months: 6)),
              ),
              builder: (data) => IncomeExpenseBarChart(data: data, height: 180),
            ),
          ),
        ),
        const SizedBox(height: 16),
        _staggered(
          i++,
          SectionCard(
            title: 'Recent transactions',
            trailing: TextButton(
              onPressed: () => context.go(AppRoutes.transactions),
              child: const Text('See all'),
            ),
            child: Column(
              children: [
                for (final item in recent) TransactionSummaryTile(item: item),
              ],
            ),
          ),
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
    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<DashboardPeriod>(
        showSelectedIcon: false,
        segments: [
          for (final p in DashboardPeriod.values)
            ButtonSegment(value: p, label: Text(p.label)),
        ],
        selected: {period},
        onSelectionChanged: (s) =>
            ref.read(dashboardPeriodProvider.notifier).select(s.first),
      ),
    );
  }
}

/// Solid brand-blue hero card: total balance plus period income/expenses.
class _BalanceCard extends ConsumerWidget {
  const _BalanceCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final tokens = FincoColors.of(context);
    final balance = ref.watch(balanceProvider);
    final period = ref.watch(dashboardPeriodProvider);
    final totals = ref.watch(
      periodTotalsProvider(ref.watch(dashboardRangeProvider)),
    );
    final t = totals.value ?? const PeriodTotals();
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: tokens.onBalanceCardMuted,
    );

    final balanceText = balance.hasValue
        ? formatMoney(balance.value!)
        : 'loading';
    return Semantics(
      container: true,
      label:
          'Total balance $balanceText. ${period.label}: '
          'income ${formatMoney(t.incomeMinor)}, expenses ${formatMoney(t.expenseMinor)}',
      excludeSemantics: true,
      child: Container(
        key: const Key('balanceCard'),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: tokens.balanceCard,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Total balance', style: muted?.copyWith(fontSize: 13)),
            const SizedBox(height: 4),
            balance.when(
              data: (b) => FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  formatMoney(b),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: tokens.onBalanceCard,
                    fontSize: 32,
                    letterSpacing: -0.8,
                    fontFeatures: AppTheme.tabular,
                  ),
                ),
              ),
              loading: () =>
                  const SizedBox(height: 40, child: LinearProgressIndicator()),
              error: (_, _) => Text(
                '—',
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: tokens.onBalanceCard,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(period.label, style: muted),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _TotalTile(
                    icon: Icons.arrow_upward,
                    label: 'Income',
                    text: '+${formatMoney(t.incomeMinor)}',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _TotalTile(
                    icon: Icons.arrow_downward,
                    label: 'Expenses',
                    text: '−${formatMoney(t.expenseMinor)}',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TotalTile extends StatelessWidget {
  const _TotalTile({
    required this.icon,
    required this.label,
    required this.text,
  });
  final IconData icon;
  final String label;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = FincoColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: tokens.onBalanceCardMuted),
              const SizedBox(width: 4),
              Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: tokens.onBalanceCardMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              text,
              style: theme.textTheme.titleMedium?.copyWith(
                color: tokens.onBalanceCard,
                fontFeatures: AppTheme.tabular,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: _ActionTile(
          icon: Icons.add,
          label: 'Add',
          onTap: () => context.push(AppRoutes.newTransaction),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: _ActionTile(
          icon: Icons.upload_file_outlined,
          label: 'Import',
          onTap: () => context.push(AppRoutes.import),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: _ActionTile(
          icon: Icons.auto_awesome_outlined,
          label: 'AI insights',
          onTap: () => context.push(AppRoutes.assistant),
        ),
      ),
    ],
  );
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: FincoColors.of(context).border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 64,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 22, color: theme.colorScheme.primary),
              const SizedBox(height: 4),
              Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.account_balance_wallet_outlined,
              size: 72,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              'Welcome to Finco',
              style: theme.textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'No transactions yet. Add your first one or import a bank statement to see your balance and spending.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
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
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.error_outline,
          size: 48,
          color: Theme.of(context).colorScheme.error,
        ),
        const SizedBox(height: 8),
        const Text('Something went wrong while loading your data.'),
        TextButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    ),
  );
}
