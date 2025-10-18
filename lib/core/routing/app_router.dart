import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../screens/player_screen.dart';

/// Route names for type-safe navigation
class AppRoutes {
  static const String home = '/';
  static const String player = '/player';

  // Future routes for expansion
  static const String settings = '/settings';
  static const String deviceSetup = '/device-setup';
}

/// Application router configuration using go_router
class AppRouter {
  static final GoRouter _router = GoRouter(
    initialLocation: AppRoutes.home,
    debugLogDiagnostics: true,
    routes: [
      // Home/Player route - main screen
      GoRoute(
        path: AppRoutes.home,
        name: 'home',
        builder: (context, state) => const PlayerScreen(),
      ),

      // Alternative player route (for future use)
      GoRoute(
        path: AppRoutes.player,
        name: 'player',
        builder: (context, state) => const PlayerScreen(),
      ),

      // Future routes can be added here
      // GoRoute(
      //   path: AppRoutes.settings,
      //   name: 'settings',
      //   builder: (context, state) => const SettingsScreen(),
      // ),
    ],

    // Error handling
    errorBuilder:
        (context, state) => Scaffold(
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 64, color: Colors.red),
                const SizedBox(height: 16),
                Text(
                  'Page Not Found',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'The page "${state.uri}" does not exist.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () => context.go(AppRoutes.home),
                  child: const Text('Go Home'),
                ),
              ],
            ),
          ),
        ),
  );

  static GoRouter get router => _router;
}

/// Extension methods for easier navigation
extension AppNavigation on BuildContext {
  void goHome() => go(AppRoutes.home);
  void goToPlayer() => go(AppRoutes.player);

  // Future navigation methods
  // void goToSettings() => go(AppRoutes.settings);
  // void goToDeviceSetup() => go(AppRoutes.deviceSetup);
}
