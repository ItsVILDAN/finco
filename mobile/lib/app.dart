import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/lifecycle/app_lifecycle_controller.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';

class FincoApp extends ConsumerStatefulWidget {
  const FincoApp({super.key});

  @override
  ConsumerState<FincoApp> createState() => _FincoAppState();
}

class _FincoAppState extends ConsumerState<FincoApp> {
  /// Created in [initState], disposed in [dispose]. It only forwards events;
  /// [AppLifecycleController] decides what to do with them.
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) => ref.read(appLifecycleProvider.notifier).onStateChanged(state),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
        title: 'Finco',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ref.watch(themeModeProvider),
        routerConfig: ref.watch(routerProvider),
      );
}
