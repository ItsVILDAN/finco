import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:finco/app.dart';
import 'package:finco/core/background/background_scheduler.dart';
import 'package:finco/core/di/providers.dart';
import 'package:finco/core/network/network_providers.dart';
import 'package:finco/core/network/token_storage.dart';
import 'package:finco/core/notifications/notification_service.dart';
import 'package:finco/data/local/app_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeScheduler implements BackgroundScheduler {
  @override
  Future<void> scheduleDailyReminder() async {}
  @override
  Future<void> cancelDailyReminder() async {}
  @override
  Future<void> runReminderNow() async {}
}

class _FakeNotifications implements NotificationService {
  @override
  Future<void> init() async {}
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<void> show({required int id, required String title, required String body}) async {}
}

/// Drives the real app (router, shell, screens, notifiers, repositories) on an
/// in-memory database: no network, no platform plugins.
/// Pumps a fixed number of frames instead of pumpAndSettle, so an endless
/// progress indicator cannot hang the test.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 15; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('taps through dashboard, transactions, form, detail, analytics and settings',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase(NativeDatabase.memory());

    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        appDatabaseProvider.overrideWithValue(db),
        tokenStorageProvider.overrideWithValue(InMemoryTokenStorage()),
        notificationServiceProvider.overrideWithValue(_FakeNotifications()),
        backgroundSchedulerProvider.overrideWithValue(_FakeScheduler()),
      ],
      child: const FincoApp(),
    ));
    await settle(tester);

    // 1. Dashboard (empty database → welcome state).
    expect(find.text('Welcome to Finco'), findsOneWidget);

    // 2. Transactions tab.
    await tester.tap(find.text('Transactions').last);
    await settle(tester);
    expect(find.widgetWithText(AppBar, 'Transactions'), findsOneWidget);

    // 3. New-transaction form → save → back on the list, which updated reactively.
    await tester.tap(find.byTooltip('Add transaction'));
    await settle(tester);
    expect(find.text('New transaction'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('amountField')), '250');
    await tester.enterText(find.byKey(const Key('descriptionField')), 'Coffee beans');
    await tester.tap(find.widgetWithText(FilledButton, 'Add transaction'));
    await settle(tester);
    expect(find.text('New transaction'), findsNothing);
    expect(find.text('Coffee beans'), findsOneWidget);

    // 4. Detail/edit route with an argument (/transactions/:id), then Back.
    await tester.tap(find.text('Coffee beans'));
    await settle(tester);
    expect(find.text('Edit transaction'), findsOneWidget);
    await tester.pageBack();
    await settle(tester);
    expect(find.text('Edit transaction'), findsNothing);
    expect(find.text('Coffee beans'), findsOneWidget);

    // 5. Analytics tab.
    await tester.tap(find.text('Analytics').last);
    await settle(tester);
    expect(find.widgetWithText(AppBar, 'Analytics'), findsOneWidget);

    // 6. Settings tab → Categories grid → Back.
    await tester.tap(find.text('Settings').last);
    await settle(tester);
    await tester.scrollUntilVisible(find.text('Categories'), 200);
    await tester.tap(find.text('Categories'));
    await settle(tester);
    expect(find.byType(GridView), findsOneWidget);
    await tester.pageBack();
    await settle(tester);
    expect(find.byType(GridView), findsNothing);

    // Switching back keeps each tab's own stack: the list is still there.
    await tester.tap(find.text('Transactions').last);
    await settle(tester);
    expect(find.text('Coffee beans'), findsOneWidget);

    // Unmount, let Drift cancel its stream timers, then close outside fake async.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(db.close);
  }, timeout: const Timeout(Duration(minutes: 1)));
}
