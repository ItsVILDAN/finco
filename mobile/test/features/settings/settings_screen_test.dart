import 'package:finco/core/background/background_scheduler.dart';
import 'package:finco/core/di/providers.dart';
import 'package:finco/core/notifications/notification_service.dart';
import 'package:finco/core/theme/theme_controller.dart';
import 'package:finco/features/settings/settings_controller.dart';
import 'package:finco/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockNotificationService extends Mock implements NotificationService {}

class _FakeScheduler implements BackgroundScheduler {
  @override
  Future<void> scheduleDailyReminder() async {}
  @override
  Future<void> cancelDailyReminder() async {}
  @override
  Future<void> runReminderNow() async {}
}

void main() {
  late SharedPreferences prefs;
  late MockNotificationService notifications;
  late ProviderContainer container;

  Future<void> pumpSettings(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    notifications = MockNotificationService();
    container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      notificationServiceProvider.overrideWithValue(notifications),
      backgroundSchedulerProvider.overrideWithValue(_FakeScheduler()),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: SettingsScreen()),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('renders all settings sections', (tester) async {
    await pumpSettings(tester);

    for (final text in ['Appearance', 'Preferences', 'Notifications', 'Daily reminder']) {
      expect(find.text(text), findsOneWidget);
    }
    await tester.scrollUntilVisible(find.textContaining('Version'), 200);
    expect(find.text('Sign in to sync'), findsOneWidget);
    expect(find.text('Import bank statement'), findsOneWidget);
    expect(find.text('Coming soon'), findsOneWidget);
  });

  testWidgets('selecting Dark updates themeModeProvider and persists it', (tester) async {
    await pumpSettings(tester);
    expect(container.read(themeModeProvider), ThemeMode.system);

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    expect(container.read(themeModeProvider), ThemeMode.dark);
    expect(prefs.getString(ThemeModeController.prefsKey), 'dark');
  });

  testWidgets('denied permission keeps reminder off and shows a SnackBar', (tester) async {
    await pumpSettings(tester);
    when(() => notifications.requestPermission()).thenAnswer((_) async => false);

    await tester.tap(find.byKey(const Key('remindersSwitch')));
    await tester.pumpAndSettle();

    expect(container.read(settingsProvider).remindersEnabled, isFalse);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.textContaining('permission denied'), findsOneWidget);
  });
}
