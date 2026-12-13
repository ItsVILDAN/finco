import 'package:finco/core/background/background_tasks.dart';
import 'package:finco/core/di/providers.dart';
import 'package:finco/core/lifecycle/app_lifecycle_controller.dart';
import 'package:finco/core/network/sync_notifier.dart';
import 'package:finco/features/settings/settings_controller.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Counts sync requests instead of talking to the network.
class _FakeSyncNotifier extends SyncNotifier {
  int calls = 0;

  @override
  Future<bool> syncNow() async {
    calls++;
    return true;
  }
}

void main() {
  late SharedPreferences prefs;
  late _FakeSyncNotifier sync;

  Future<ProviderContainer> makeContainer() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    sync = _FakeSyncNotifier();
    final c = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      syncNotifierProvider.overrideWith(() => sync),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  test('going to the background pushes pending changes', () async {
    final c = await makeContainer();

    await c.read(appLifecycleProvider.notifier).onStateChanged(AppLifecycleState.inactive);
    await c.read(appLifecycleProvider.notifier).onStateChanged(AppLifecycleState.paused);

    expect(c.read(appLifecycleProvider), AppLifecycleState.paused);
    expect(sync.calls, 1);
  });

  test('coming back reloads the background run time and syncs', () async {
    final c = await makeContainer();
    final controller = c.read(appLifecycleProvider.notifier);
    expect(c.read(settingsProvider).lastBackgroundRun, isNull);

    await controller.onStateChanged(AppLifecycleState.paused);
    // Meanwhile the WorkManager isolate records a run.
    final ranAt = DateTime(2026, 12, 14, 9, 30);
    await prefs.setString(BackgroundPrefsKeys.lastBackgroundRun, ranAt.toIso8601String());
    await controller.onStateChanged(AppLifecycleState.resumed);

    expect(controller.resumeCount, 1);
    expect(c.read(settingsProvider).lastBackgroundRun, ranAt);
    expect(sync.calls, 2); // once on pause, once on resume
  });

  test('repeated identical states are ignored', () async {
    final c = await makeContainer();
    final controller = c.read(appLifecycleProvider.notifier);

    await controller.onStateChanged(AppLifecycleState.resumed);

    expect(controller.resumeCount, 0);
    expect(sync.calls, 0);
  });
}
