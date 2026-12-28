import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'features/auth/auth_controller.dart';
import 'features/auth/sign_in_screen.dart';
import 'features/consent/consent_controller.dart';
import 'features/consent/consent_screen.dart';
import 'features/coach/coach_screen.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/sensor/sensor_debug_screen.dart';
import 'features/settings/alert_settings_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/trends/trends_screen.dart';
import 'shell/app_shell.dart';

const _signIn = '/sign-in';
const _consent = '/consent';

final routerProvider = Provider<GoRouter>((ref) {
  // Re-run redirects whenever auth/consent change, without rebuilding the router.
  final gate = ValueNotifier(_Gate(
      ref.read(authControllerProvider).canUseApp, ref.read(consentProvider)));
  void update() => gate.value = _Gate(
      ref.read(authControllerProvider).canUseApp, ref.read(consentProvider));
  ref.listen(authControllerProvider, (_, _) => update());
  ref.listen(consentProvider, (_, _) => update());
  ref.onDispose(gate.dispose);

  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: gate,
    redirect: (context, state) {
      final g = gate.value;
      final loc = state.matchedLocation;
      if (!g.signedIn) return loc == _signIn ? null : _signIn;
      if (!g.consented) return loc == _consent ? null : _consent;
      if (loc == _signIn || loc == _consent) return '/';
      return null;
    },
    routes: [
      GoRoute(path: _signIn, builder: (context, state) => const SignInScreen()),
      GoRoute(path: _consent, builder: (context, state) => const ConsentScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(navigationShell: shell),
        branches: [
          _branch('/', const DashboardScreen()),
          _branch('/trends', const TrendsScreen()),
          _branch('/coach', const CoachScreen()),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/settings',
              builder: (context, state) => const SettingsScreen(),
              routes: [
                GoRoute(
                    path: 'sensor',
                    builder: (context, state) => const SensorDebugScreen()),
                GoRoute(
                    path: 'alerts',
                    builder: (context, state) => const AlertSettingsScreen()),
              ],
            ),
          ]),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

StatefulShellBranch _branch(String path, Widget screen) => StatefulShellBranch(
      routes: [GoRoute(path: path, builder: (context, state) => screen)],
    );

class _Gate {
  const _Gate(this.signedIn, this.consented);
  final bool signedIn;
  final bool consented;

  @override
  bool operator ==(Object other) =>
      other is _Gate && other.signedIn == signedIn && other.consented == consented;

  @override
  int get hashCode => Object.hash(signedIn, consented);
}
