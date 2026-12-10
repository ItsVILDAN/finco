import 'package:finco/core/background/background_tasks.dart';
import 'package:finco/core/di/providers.dart';
import 'package:finco/core/notifications/notification_service.dart';
import 'package:finco/features/settings/settings_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockNotificationService extends Mock implements NotificationService {}

void main() {
  late SharedPreferences prefs;
  late MockNotificationService notifications;

  Future<ProviderContainer> makeContainer([Map<String, Object> initial = const {}]) async {
    SharedPreferences.setMockInitialValues(initial);
    prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      notificationServiceProvider.overrideWithValue(notifications),
    ]);
    addTearDown(container.dispose);
    return container;
  }

  setUp(() => notifications = MockNotificationService());

  test('defaults: reminders off, KGS currency, no last run', () async {
    final container = await makeContainer();
    final state = container.read(settingsProvider);
    expect(state.remindersEnabled, isFalse);
    expect(state.defaultCurrency, 'KGS');
    expect(state.lastBackgroundRun, isNull);
  });

  test('setDefaultCurrency persists the choice', () async {
    final container = await makeContainer();
    await container.read(settingsProvider.notifier).setDefaultCurrency('USD');

    expect(container.read(settingsProvider).defaultCurrency, 'USD');
    expect(container.read(defaultCurrencyProvider), 'USD');
    expect(prefs.getString(SettingsNotifier.currencyKey), 'USD');
  });

  test('enabling reminders with permission denied reverts to off', () async {
    when(() => notifications.requestPermission()).thenAnswer((_) async => false);
    final container = await makeContainer();

    final ok = await container.read(settingsProvider.notifier).setRemindersEnabled(true);

    expect(ok, isFalse);
    expect(container.read(settingsProvider).remindersEnabled, isFalse);
    expect(prefs.getBool(SettingsNotifier.remindersKey), isFalse);
    verify(() => notifications.requestPermission()).called(1);
  });

  test('enabling reminders with permission granted persists true', () async {
    when(() => notifications.requestPermission()).thenAnswer((_) async => true);
    final container = await makeContainer();

    final ok = await container.read(settingsProvider.notifier).setRemindersEnabled(true);

    expect(ok, isTrue);
    expect(container.read(settingsProvider).remindersEnabled, isTrue);
    expect(prefs.getBool(SettingsNotifier.remindersKey), isTrue);
  });

  test('disabling reminders does not ask for permission', () async {
    final container = await makeContainer({SettingsNotifier.remindersKey: true});
    expect(container.read(settingsProvider).remindersEnabled, isTrue);

    await container.read(settingsProvider.notifier).setRemindersEnabled(false);

    expect(container.read(settingsProvider).remindersEnabled, isFalse);
    verifyNever(() => notifications.requestPermission());
  });

  test('loads persisted values and ignores unsupported currency', () async {
    final container = await makeContainer({
      SettingsNotifier.currencyKey: 'GBP',
      BackgroundPrefsKeys.lastBackgroundRun: '2026-12-01T08:30:00.000',
    });
    final state = container.read(settingsProvider);
    expect(state.defaultCurrency, 'KGS');
    expect(state.lastBackgroundRun, DateTime(2026, 12, 1, 8, 30));
  });
}
