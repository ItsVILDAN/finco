import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/settings/settings_controller.dart';
import '../network/sync_notifier.dart';

/// Reacts to the app going to the background and coming back.
///
/// The widget layer only forwards [AppLifecycleState] changes from an
/// [AppLifecycleListener] (see `app.dart`); the decisions live here:
/// * **paused**: push unsynced local edits while we still can;
/// * **resumed**: reload values the background isolate may have written
///   (last WorkManager run) and pull fresh data from the server.
///
/// Both sync calls are no-ops when signed out and never throw.
class AppLifecycleController extends Notifier<AppLifecycleState> {
  @override
  AppLifecycleState build() => AppLifecycleState.resumed;

  /// How many times the app has come back to the foreground (shown nowhere,
  /// but handy in tests and logs).
  int resumeCount = 0;

  Future<void> onStateChanged(AppLifecycleState next) async {
    final previous = state;
    if (next == previous) return;
    state = next;

    if (next == AppLifecycleState.paused) {
      await ref.read(syncNotifierProvider.notifier).syncNow();
    } else if (next == AppLifecycleState.resumed) {
      resumeCount++;
      await ref.read(settingsProvider.notifier).refreshLastRun();
      if (!ref.mounted) return;
      await ref.read(syncNotifierProvider.notifier).syncNow();
    }
  }
}

final appLifecycleProvider =
    NotifierProvider<AppLifecycleController, AppLifecycleState>(AppLifecycleController.new);
