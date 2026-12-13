import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/local/app_database.dart';
import '../../features/analytics/analytics_screen.dart';
import '../../features/assistant/assistant_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/categories/categories_screen.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/import/import_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/transactions/transaction_form_screen.dart';
import '../../features/transactions/transactions_screen.dart';
import '../widgets/scaffold_with_nav.dart';

/// Use these instead of hard-coded paths: `context.push(AppRoutes.editTransaction(id))`.
abstract final class AppRoutes {
  static const dashboard = '/dashboard';
  static const transactions = '/transactions';
  static const newTransaction = '/transactions/new';
  static String editTransaction(String id) => '/transactions/$id';
  static const analytics = '/analytics';
  static const settings = '/settings';
  static const import = '/import';
  static const assistant = '/assistant';
  static const categories = '/categories';
  static const login = '/login';
}

final rootNavigatorKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) => GoRouter(
      navigatorKey: rootNavigatorKey,
      initialLocation: AppRoutes.dashboard,
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) => ScaffoldWithNav(shell: shell),
          branches: [
            StatefulShellBranch(routes: [
              GoRoute(path: AppRoutes.dashboard, builder: (_, _) => const DashboardScreen()),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: AppRoutes.transactions,
                builder: (_, _) => const TransactionsScreen(),
                routes: [
                  GoRoute(
                    path: 'new',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (_, _) => const TransactionFormScreen(),
                  ),
                  // Route with an argument: the transaction id. `extra` optionally
                  // carries the category so the Hero avatar is ready on the first frame.
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (_, state) => TransactionFormScreen(
                      transactionId: state.pathParameters['id'],
                      heroCategory: state.extra is CategoryEntry ? state.extra as CategoryEntry : null,
                    ),
                  ),
                ],
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: AppRoutes.analytics, builder: (_, _) => const AnalyticsScreen()),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: AppRoutes.settings, builder: (_, _) => const SettingsScreen()),
            ]),
          ],
        ),
        GoRoute(path: AppRoutes.import, builder: (_, _) => const ImportScreen()),
        GoRoute(path: AppRoutes.assistant, builder: (_, _) => const AssistantScreen()),
        GoRoute(path: AppRoutes.categories, builder: (_, _) => const CategoriesScreen()),
        GoRoute(path: AppRoutes.login, builder: (_, _) => const LoginScreen()),
      ],
    ));
