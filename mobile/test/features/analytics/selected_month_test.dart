import 'package:finco/features/analytics/analytics_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('selected month navigates back and never goes past the current month', () {
    final container = ProviderContainer(overrides: [
      analyticsClockProvider.overrideWithValue(() => DateTime(2026, 2, 20)),
    ]);
    addTearDown(container.dispose);
    final notifier = container.read(selectedMonthProvider.notifier);

    expect(container.read(selectedMonthProvider), DateTime(2026, 2));
    expect(notifier.canGoNext, isFalse);

    notifier.next();
    expect(container.read(selectedMonthProvider), DateTime(2026, 2));

    notifier.previous();
    notifier.previous();
    expect(container.read(selectedMonthProvider), DateTime(2025, 12));
    expect(notifier.canGoNext, isTrue);

    notifier.next();
    expect(container.read(selectedMonthProvider), DateTime(2026, 1));

    notifier.select(DateTime(2030, 5, 3));
    expect(container.read(selectedMonthProvider), DateTime(2026, 2));
  });
}
