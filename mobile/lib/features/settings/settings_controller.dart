import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/background/background_tasks.dart';
import '../../core/di/providers.dart';
import '../../core/notifications/notification_service.dart';

const supportedCurrencies = ['KGS', 'USD', 'EUR', 'RUB'];

class SettingsState {
  const SettingsState({
    required this.remindersEnabled,
    required this.defaultCurrency,
    this.lastBackgroundRun,
  });

  final bool remindersEnabled;
  final String defaultCurrency;
  final DateTime? lastBackgroundRun;

  SettingsState copyWith({
    bool? remindersEnabled,
    String? defaultCurrency,
    DateTime? lastBackgroundRun,
  }) =>
      SettingsState(
        remindersEnabled: remindersEnabled ?? this.remindersEnabled,
        defaultCurrency: defaultCurrency ?? this.defaultCurrency,
        lastBackgroundRun: lastBackgroundRun ?? this.lastBackgroundRun,
      );
}

/// User preferences persisted in SharedPreferences.
class SettingsNotifier extends Notifier<SettingsState> {
  static const currencyKey = 'default_currency';
  static const remindersKey = BackgroundPrefsKeys.remindersEnabled;
  static const lastRunKey = BackgroundPrefsKeys.lastBackgroundRun;

  @override
  SettingsState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final currency = prefs.getString(currencyKey);
    return SettingsState(
      remindersEnabled: prefs.getBool(remindersKey) ?? false,
      defaultCurrency: supportedCurrencies.contains(currency) ? currency! : 'KGS',
      lastBackgroundRun: DateTime.tryParse(prefs.getString(lastRunKey) ?? ''),
    );
  }

  Future<void> setDefaultCurrency(String currency) async {
    if (!supportedCurrencies.contains(currency)) {
      throw ArgumentError.value(currency, 'currency', 'Unsupported currency');
    }
    state = state.copyWith(defaultCurrency: currency);
    await ref.read(sharedPreferencesProvider).setString(currencyKey, currency);
  }

  /// Enabling asks for the notification permission first. If it is denied the
  /// toggle is reverted and `false` is returned so the UI can explain why.
  Future<bool> setRemindersEnabled(bool enabled) async {
    final prefs = ref.read(sharedPreferencesProvider);
    if (!enabled) {
      state = state.copyWith(remindersEnabled: false);
      await prefs.setBool(remindersKey, false);
      return true;
    }
    state = state.copyWith(remindersEnabled: true);
    final granted = await ref.read(notificationServiceProvider).requestPermission();
    if (!ref.mounted) return granted;
    state = state.copyWith(remindersEnabled: granted);
    await prefs.setBool(remindersKey, granted);
    return granted;
  }

  /// Shows the reminder notification now. Returns false if permission is denied.
  Future<bool> sendTestNotification() async {
    final notifications = ref.read(notificationServiceProvider);
    if (!await notifications.requestPermission()) return false;
    await notifications.show(
      id: DailyReminderTask.notificationId,
      title: DailyReminderTask.title,
      body: DailyReminderTask.body,
    );
    return true;
  }

  /// The background isolate writes the timestamp; reload to see its changes.
  Future<void> refreshLastRun() async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.reload();
    if (!ref.mounted) return;
    final lastRun = DateTime.tryParse(prefs.getString(lastRunKey) ?? '');
    if (lastRun != null) state = state.copyWith(lastBackgroundRun: lastRun);
  }
}

final settingsProvider =
    NotifierProvider<SettingsNotifier, SettingsState>(SettingsNotifier.new);

/// Convenience for other features (e.g. the transaction form default currency).
final defaultCurrencyProvider =
    Provider<String>((ref) => ref.watch(settingsProvider.select((s) => s.defaultCurrency)));
