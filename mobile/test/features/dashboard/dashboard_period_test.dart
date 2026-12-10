import 'package:finco/features/analytics/analytics_providers.dart';
import 'package:finco/features/dashboard/dashboard_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 1, 15, 10);

  ProviderContainer makeContainer() {
    final container = ProviderContainer(overrides: [
      analyticsClockProvider.overrideWithValue(() => now),
    ]);
    addTearDown(container.dispose);
    return container;
  }

  test('dashboard period defaults to this month and can be changed', () {
    final container = makeContainer();
    expect(container.read(dashboardPeriodProvider), DashboardPeriod.thisMonth);
    expect(container.read(dashboardRangeProvider), DateRange(DateTime(2026, 1), DateTime(2026, 2)));

    container.read(dashboardPeriodProvider.notifier).select(DashboardPeriod.lastMonth);
    expect(container.read(dashboardPeriodProvider), DashboardPeriod.lastMonth);
    // Crosses the year boundary correctly.
    expect(container.read(dashboardRangeProvider), DateRange(DateTime(2025, 12), DateTime(2026, 1)));

    container.read(dashboardPeriodProvider.notifier).select(DashboardPeriod.thisYear);
    expect(container.read(dashboardRangeProvider), DateRange(DateTime(2026), DateTime(2027)));
  });
}
