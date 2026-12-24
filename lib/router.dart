import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'features/auth/auth_controller.dart';
import 'features/auth/sign_in_screen.dart';
import 'features/coach/coach_screen.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/trends/trends_screen.dart';
import 'shell/app_shell.dart';

const _signIn = '/sign-in';

final routerProvider = Provider<GoRouter>((ref) {
  // Re-run redirects whenever auth state changes, without rebuilding the router.
  final authTick = ValueNotifier(ref.read(authControllerProvider));
  ref.listen(authControllerProvider, (_, next) => authTick.value = next);
  ref.onDispose(authTick.dispose);

  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: authTick,
    redirect: (context, state) {
      final canUse = authTick.value.canUseApp;
      final atSignIn = state.matchedLocation == _signIn;
      if (!canUse && !atSignIn) return _signIn;
      if (canUse && atSignIn) return '/';
      return null;
    },
    routes: [
      GoRoute(path: _signIn, builder: (context, state) => const SignInScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(navigationShell: shell),
        branches: [
          _branch('/', const DashboardScreen()),
          _branch('/trends', const TrendsScreen()),
          _branch('/coach', const CoachScreen()),
          _branch('/settings', const SettingsScreen()),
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
