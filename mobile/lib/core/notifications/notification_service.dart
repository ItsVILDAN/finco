import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Abstraction over local notifications so it can be faked in tests.
abstract class NotificationService {
  /// Initializes the underlying plugin. Safe to call more than once.
  Future<void> init();

  /// Requests the Android 13+ POST_NOTIFICATIONS runtime permission.
  /// Returns true when notifications may be shown.
  Future<bool> requestPermission();

  /// Shows a notification immediately on the reminders channel.
  Future<void> show({required int id, required String title, required String body});
}

/// [NotificationService] backed by flutter_local_notifications (Android only).
class LocalNotificationService implements NotificationService {
  LocalNotificationService([FlutterLocalNotificationsPlugin? plugin])
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const channelId = 'finco_reminders';
  static const channelName = 'Finco reminders';
  static const channelDescription = 'Daily reminders to log your expenses';

  /// Drawable resource in android/app/src/main/res/drawable.
  static const _icon = 'ic_stat_finco';

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  static bool get isSupported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  @override
  Future<void> init() async {
    if (_initialized || !isSupported) return;
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings(_icon)),
    );
    await _android?.createNotificationChannel(const AndroidNotificationChannel(
      channelId,
      channelName,
      description: channelDescription,
      importance: Importance.defaultImportance,
    ));
    _initialized = true;
  }

  @override
  Future<bool> requestPermission() async {
    if (!isSupported) return false;
    try {
      await init();
      final android = _android;
      if (android == null) return false;
      // Pre-Android 13 there is no runtime permission; the plugin returns true.
      final granted = await android.requestNotificationsPermission();
      return granted ?? await android.areNotificationsEnabled() ?? false;
    } catch (e) {
      debugPrint('Notification permission request failed: $e');
      return false;
    }
  }

  @override
  Future<void> show({required int id, required String title, required String body}) async {
    if (!isSupported) return;
    await init();
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription: channelDescription,
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
      ),
    );
  }
}

/// Override in tests with a mocktail fake.
final notificationServiceProvider =
    Provider<NotificationService>((ref) => LocalNotificationService());
