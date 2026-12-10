import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/di/providers.dart';
import '../../data/repositories/transaction_repository.dart';
import '../analytics/analytics_providers.dart';

enum DashboardPeriod {
  thisMonth('This month'),
  lastMonth('Last month'),
  thisYear('This year');

  const DashboardPeriod(this.label);
  final String label;

  DateRange rangeAt(DateTime now) => switch (this) {
        DashboardPeriod.thisMonth => DateRange.month(now),
        DashboardPeriod.lastMonth => DateRange.month(DateTime(now.year, now.month - 1)),
        DashboardPeriod.thisYear => DateRange.year(now),
      };
}

/// Holds the period selected on the dashboard.
class DashboardPeriodNotifier extends Notifier<DashboardPeriod> {
  @override
  DashboardPeriod build() => DashboardPeriod.thisMonth;

  void select(DashboardPeriod period) => state = period;
}

final dashboardPeriodProvider =
    NotifierProvider<DashboardPeriodNotifier, DashboardPeriod>(DashboardPeriodNotifier.new);

/// Date range of the selected dashboard period.
final dashboardRangeProvider = Provider<DateRange>(
  (ref) => ref.watch(dashboardPeriodProvider).rangeAt(ref.watch(analyticsClockProvider)()),
);

/// Five most recent transactions (any period).
final recentTransactionsProvider = StreamProvider.autoDispose<List<TransactionWithCategory>>(
  (ref) => ref.watch(transactionRepositoryProvider).watchTransactions(limit: 5),
);
