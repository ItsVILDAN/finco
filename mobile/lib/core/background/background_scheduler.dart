import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:workmanager/workmanager.dart';

import 'background_tasks.dart';

/// Schedules and cancels the WorkManager jobs. An interface so Settings can be
/// tested with a fake instead of the platform plugin.
abstract class BackgroundScheduler {
  /// Registers (or updates) the periodic daily reminder with its constraints.
  Future<void> scheduleDailyReminder();

  /// Cancels the periodic daily reminder (Settings → Daily reminder off).
  Future<void> cancelDailyReminder();

  /// Runs the same task once, right now (used to demo the background result).
  Future<void> runReminderNow();
}

/// Constraints for the periodic job: skip it when the battery is low.
/// It needs no network: it only writes a timestamp and shows a notification.
Constraints dailyReminderConstraints() => Constraints(
      networkType: NetworkType.notRequired,
      requiresBatteryNotLow: true,
    );

class WorkmanagerScheduler implements BackgroundScheduler {
  static const _runNowName = 'finco.daily-reminder.now';

  static bool get _supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<void> scheduleDailyReminder() => _guard(() => Workmanager().registerPeriodicTask(
        DailyReminderTask.uniqueName,
        DailyReminderTask.taskName,
        frequency: DailyReminderTask.frequency,
        constraints: dailyReminderConstraints(),
        // Re-registering keeps the schedule but applies new constraints.
        existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
      ));

  @override
  Future<void> cancelDailyReminder() =>
      _guard(() => Workmanager().cancelByUniqueName(DailyReminderTask.uniqueName));

  @override
  Future<void> runReminderNow() => _guard(() => Workmanager().registerOneOffTask(
        _runNowName,
        DailyReminderTask.taskName,
        existingWorkPolicy: ExistingWorkPolicy.replace,
      ));

  /// Scheduling must never crash the UI (e.g. plugin missing in tests).
  Future<void> _guard(Future<void> Function() action) async {
    if (!_supported) return;
    try {
      await action();
    } catch (e) {
      debugPrint('Background scheduling failed: $e');
    }
  }
}

/// Override in tests with a fake.
final backgroundSchedulerProvider =
    Provider<BackgroundScheduler>((ref) => WorkmanagerScheduler());
