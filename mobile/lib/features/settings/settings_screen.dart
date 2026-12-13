import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/theme_controller.dart';
import 'settings_controller.dart';

const appVersion = '1.0.0';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _running = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(settingsProvider.notifier).refreshLastRun());
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _toggleReminders(bool enabled) async {
    final ok = await ref.read(settingsProvider.notifier).setRemindersEnabled(enabled);
    if (!ok && mounted) {
      _snack('Notification permission denied. Enable it in system settings to get reminders.');
    }
  }

  Future<void> _runNow() async {
    setState(() => _running = true);
    final ok = await ref.read(settingsProvider.notifier).runBackgroundTaskNow();
    if (!mounted) return;
    setState(() => _running = false);
    _snack(ok ? 'Background task finished' : 'Background task is queued; check back shortly');
  }

  Future<void> _sendTest() async {
    final ok = await ref.read(settingsProvider.notifier).sendTestNotification();
    if (mounted) _snack(ok ? 'Test notification sent' : 'Notification permission denied');
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final settings = ref.watch(settingsProvider);
    final lastRun = settings.lastBackgroundRun;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const _SectionHeader('Appearance'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SegmentedButton<ThemeMode>(
              key: const Key('themeModeSelector'),
              segments: const [
                ButtonSegment(
                    value: ThemeMode.system,
                    icon: Icon(Icons.brightness_auto),
                    label: Text('System')),
                ButtonSegment(
                    value: ThemeMode.light, icon: Icon(Icons.light_mode), label: Text('Light')),
                ButtonSegment(
                    value: ThemeMode.dark, icon: Icon(Icons.dark_mode), label: Text('Dark')),
              ],
              selected: {themeMode},
              onSelectionChanged: (s) => ref.read(themeModeProvider.notifier).setMode(s.first),
            ),
          ),
          const _SectionHeader('Preferences'),
          ListTile(
            leading: const Icon(Icons.payments_outlined),
            title: const Text('Default currency'),
            trailing: DropdownButton<String>(
              key: const Key('currencyDropdown'),
              value: settings.defaultCurrency,
              underline: const SizedBox.shrink(),
              items: [
                for (final c in supportedCurrencies) DropdownMenuItem(value: c, child: Text(c)),
              ],
              onChanged: (c) {
                if (c != null) ref.read(settingsProvider.notifier).setDefaultCurrency(c);
              },
            ),
          ),
          const _SectionHeader('Notifications'),
          SwitchListTile(
            key: const Key('remindersSwitch'),
            secondary: const Icon(Icons.notifications_active_outlined),
            title: const Text('Daily reminder'),
            subtitle: Text(
              settings.remindersEnabled
                  ? 'Scheduled daily via WorkManager · skipped on low battery'
                  : "Off · background job cancelled",
            ),
            value: settings.remindersEnabled,
            onChanged: _toggleReminders,
          ),
          ListTile(
            leading: const Icon(Icons.send_outlined),
            title: const Text('Send test notification'),
            onTap: _sendTest,
          ),
          ListTile(
            leading: const Icon(Icons.history),
            title: const Text('Last background run'),
            subtitle: Text(
              lastRun == null ? 'Not run yet' : DateFormat('d MMM y, HH:mm:ss').format(lastRun),
            ),
            trailing: _running
                ? const SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : TextButton(
                    key: const Key('runBackgroundNow'),
                    onPressed: _runNow,
                    child: const Text('Run now'),
                  ),
          ),
          const _SectionHeader('Data'),
          ListTile(
            leading: const Icon(Icons.upload_file),
            title: const Text('Import bank statement'),
            subtitle: const Text('XLS/XLSX or PDF'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(AppRoutes.import),
          ),
          ListTile(
            leading: const Icon(Icons.category_outlined),
            title: const Text('Categories'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(AppRoutes.categories),
          ),
          const ListTile(
            enabled: false,
            leading: Icon(Icons.manage_history),
            title: Text('Import history'),
            subtitle: Text('Coming soon'),
          ),
          const _SectionHeader('Account'),
          ListTile(
            leading: const Icon(Icons.account_circle_outlined),
            title: const Text('Sign in to sync'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(AppRoutes.login),
          ),
          const _SectionHeader('About'),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('Finco'),
            subtitle: Text('Version $appVersion'),
          ),
          const ListTile(
            leading: Icon(Icons.gavel_outlined),
            title: Text('Disclaimer'),
            subtitle: Text(
              'AI insights are generated automatically for information only and are not '
              'financial advice.',
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
        child: Text(
          title,
          style: Theme.of(context)
              .textTheme
              .titleSmall
              ?.copyWith(color: Theme.of(context).colorScheme.primary),
        ),
      );
}
