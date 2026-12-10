import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';

import 'background_tasks.dart';

/// Called once from main() before runApp. Owned by the background-work feature.
///
/// Initializes Workmanager and registers the periodic daily-reminder task (Android only).
/// The task always runs (it records its last-run time); it only notifies when
/// reminders are enabled in Settings. Never throws.
Future<void> initBackgroundWork() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  try {
    await Workmanager().initialize(callbackDispatcher);
    await Workmanager().registerPeriodicTask(
      DailyReminderTask.uniqueName,
      DailyReminderTask.taskName,
      frequency: DailyReminderTask.frequency,
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
  } catch (e) {
    debugPrint('Background work init skipped: $e');
  }
}
