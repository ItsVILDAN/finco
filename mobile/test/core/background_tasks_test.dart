import 'package:finco/core/background/background_tasks.dart';
import 'package:finco/core/notifications/notification_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockNotificationService extends Mock implements NotificationService {}

void main() {
  late MockNotificationService notifications;

  setUp(() {
    notifications = MockNotificationService();
    when(() => notifications.show(
          id: any(named: 'id'),
          title: any(named: 'title'),
          body: any(named: 'body'),
        )).thenAnswer((_) async {});
  });

  test('daily reminder stores last run and skips notification when disabled', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime(2026, 12, 10, 9);

    final shown = await runDailyReminder(prefs, notifications, now: now);

    expect(shown, isFalse);
    expect(prefs.getString(BackgroundPrefsKeys.lastBackgroundRun), now.toIso8601String());
    verifyNever(() => notifications.show(
          id: any(named: 'id'),
          title: any(named: 'title'),
          body: any(named: 'body'),
        ));
  });

  test('daily reminder shows notification when enabled', () async {
    SharedPreferences.setMockInitialValues({BackgroundPrefsKeys.remindersEnabled: true});
    final prefs = await SharedPreferences.getInstance();

    final shown = await runDailyReminder(prefs, notifications);

    expect(shown, isTrue);
    verify(() => notifications.show(
          id: DailyReminderTask.notificationId,
          title: any(named: 'title'),
          body: "Don't forget to log today's expenses",
        )).called(1);
  });
}
