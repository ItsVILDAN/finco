import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/di/providers.dart';
import '../../data/repositories/analytics_repository.dart';
import '../../data/repositories/transaction_repository.dart';

export '../../data/repositories/analytics_repository.dart';

final analyticsRepositoryProvider = Provider<AnalyticsRepository>(
  (ref) => AnalyticsRepository(ref.watch(appDatabaseProvider)),
);

/// Current time source; override in tests for deterministic periods.
final analyticsClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// First day of the month containing [date].
DateTime monthStart(DateTime date) => DateTime(date.year, date.month);

/// Month shown on the Analytics screen (always the first day of a month).
class SelectedMonthNotifier extends Notifier<DateTime> {
  @override
  DateTime build() => monthStart(ref.watch(analyticsClockProvider)());

  DateTime get _currentMonth => monthStart(ref.read(analyticsClockProvider)());

  bool get canGoNext => state.isBefore(_currentMonth);

  void previous() => state = DateTime(state.year, state.month - 1);

  void next() {
    if (canGoNext) state = DateTime(state.year, state.month + 1);
  }

  void select(DateTime month) {
    final m = monthStart(month);
    state = m.isAfter(_currentMonth) ? _currentMonth : m;
  }
}

final selectedMonthProvider =
    NotifierProvider<SelectedMonthNotifier, DateTime>(SelectedMonthNotifier.new);

// ---- Reactive aggregates (all backed by Drift watch()) ----

final balanceProvider = StreamProvider.autoDispose<int>(
  (ref) => ref.watch(analyticsRepositoryProvider).watchBalance(),
);

final periodTotalsProvider = StreamProvider.autoDispose.family<PeriodTotals, DateRange>(
  (ref, range) => ref.watch(analyticsRepositoryProvider).watchTotals(range),
);

typedef MonthlySeriesArgs = ({DateTime endMonth, int months});

final monthlySeriesProvider =
    StreamProvider.autoDispose.family<List<MonthlyTotals>, MonthlySeriesArgs>(
  (ref, args) => ref
      .watch(analyticsRepositoryProvider)
      .watchMonthlySeries(endMonth: args.endMonth, months: args.months),
);

final expensesByCategoryProvider =
    StreamProvider.autoDispose.family<List<CategoryTotal>, DateRange>(
  (ref, range) => ref.watch(analyticsRepositoryProvider).watchExpensesByCategory(range),
);

final largestTransactionsProvider =
    StreamProvider.autoDispose.family<List<TransactionWithCategory>, DateRange>(
  (ref, range) => ref.watch(analyticsRepositoryProvider).watchLargestTransactions(range),
);
