import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import 'background_scheduler.dart';
import 'background_tasks.dart';

/// Called once from main() before runApp. Owned by the background-work feature.
///
/// Initializes Workmanager and makes the registered work match the saved
/// setting: the periodic daily reminder (with constraints) exists only while
/// "Daily reminder" is on in Settings, which can cancel it. Never throws.
Future<void> initBackgroundWork(SharedPreferences prefs) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  try {
    await Workmanager().initialize(callbackDispatcher);
    final scheduler = WorkmanagerScheduler();
    if (prefs.getBool(BackgroundPrefsKeys.remindersEnabled) ?? false) {
      await scheduler.scheduleDailyReminder();
    } else {
      await scheduler.cancelDailyReminder();
    }
  } catch (e) {
    debugPrint('Background work init skipped: $e');
  }
}
