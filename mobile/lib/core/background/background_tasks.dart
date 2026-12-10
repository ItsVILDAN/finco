import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../notifications/notification_service.dart';

/// SharedPreferences keys shared between the UI isolate and the background isolate.
abstract final class BackgroundPrefsKeys {
  static const remindersEnabled = 'reminders_enabled';
  static const lastBackgroundRun = 'last_background_run';
}

/// Workmanager identifiers for the daily reminder.
abstract final class DailyReminderTask {
  static const uniqueName = 'finco.daily-reminder';
  static const taskName = 'daily-reminder';
  static const frequency = Duration(hours: 24);
  static const notificationId = 1001;
  static const title = 'Finco';
  static const body = "Don't forget to log today's expenses";
}

/// Entry point for the Workmanager background isolate. Must stay top-level.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    try {
      if (taskName == DailyReminderTask.taskName) {
        final prefs = await SharedPreferences.getInstance();
        await runDailyReminder(prefs, LocalNotificationService());
      }
      return true;
    } catch (e) {
      debugPrint('Background task "$taskName" failed: $e');
      return false;
    }
  });
}

/// The work done by the daily task. Separate from [callbackDispatcher] so it is testable:
/// stores the run timestamp and shows the reminder when reminders are enabled.
/// Returns whether a notification was shown.
Future<bool> runDailyReminder(
  SharedPreferences prefs,
  NotificationService notifications, {
  DateTime? now,
}) async {
  await prefs.reload();
  await prefs.setString(
    BackgroundPrefsKeys.lastBackgroundRun,
    (now ?? DateTime.now()).toIso8601String(),
  );
  if (!(prefs.getBool(BackgroundPrefsKeys.remindersEnabled) ?? false)) return false;
  await notifications.show(
    id: DailyReminderTask.notificationId,
    title: DailyReminderTask.title,
    body: DailyReminderTask.body,
  );
  return true;
}
