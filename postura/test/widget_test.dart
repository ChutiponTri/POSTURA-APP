import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:postura/features/history/data/history_db.dart';
import 'package:postura/core/theme/app_theme.dart';
import 'package:postura/core/theme/theme_mode_provider.dart';
import 'package:postura/features/auth/sign_in_screen.dart';
import 'package:postura/features/consent/consent_screen.dart';
import 'package:postura/features/consent/privacy_notice.dart';
import 'package:postura/features/sensor/data/sensor_link.dart';
import 'package:postura/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_sensor_link.dart';
import 'support/test_db.dart';

/// Renders every tab at phone/iPad sizes in both orientations and both themes,
/// failing on any overflow or exception.
void main() {
  const sizes = {
    'iPhone portrait': Size(390, 844),
    'iPhone landscape': Size(844, 390),
    'iPad portrait': Size(820, 1180),
    'iPad landscape': Size(1180, 820),
  };

  for (final dark in [false, true]) {
    for (final entry in sizes.entries) {
      testWidgets('${entry.key} ${dark ? "dark" : "light"}', (tester) async {
        SharedPreferences.setMockInitialValues({
          'theme_mode': dark ? 'dark' : 'light',
          'consent.local': kPrivacyVersion,
        });
        final prefs = await SharedPreferences.getInstance();
        tester.view.physicalSize = entry.value * 3;
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(ProviderScope(
          overrides: [
            sharedPrefsProvider.overrideWithValue(prefs),
            sensorLinkProvider.overrideWithValue(FakeSensorLink()),
            historyDbProvider.overrideWithValue(testHistoryDb()),
          ],
          child: const PosturaApp(),
        ));
        await tester.pumpAndSettle();

        final compact = entry.value.width < 600;
        expect(find.byType(compact ? NavigationBar : NavigationRail),
            findsOneWidget);

        for (final tab in ['Trends', 'Coach', 'Settings', 'Dashboard']) {
          await tester.tap(find.text(tab).last);
          await tester.pumpAndSettle();
          // Overflow / layout errors fail the test automatically with details.
        }

        // Score info dialog must close cleanly (regression: popping with the
        // tab's context hit Navigator '!_debugLocked').
        await tester.tap(find.byTooltip('How the score works'));
        await tester.pumpAndSettle();
        expect(find.text('Posture score'), findsOneWidget);
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        expect(find.text('Posture score'), findsNothing);
        expect(find.text('Daily Progress'), findsOneWidget);
      });

      testWidgets('sign-in ${entry.key} ${dark ? "dark" : "light"}',
          (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        tester.view.physicalSize = entry.value * 3;
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(ProviderScope(
          overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
          child: MaterialApp(
            theme: dark ? AppTheme.dark() : AppTheme.light(),
            home: const SignInScreen(),
          ),
        ));
        await tester.pumpAndSettle();
        expect(find.text('Sign in'), findsOneWidget);
        await tester.ensureVisible(find.text('Create an account'));
        await tester.tap(find.text('Create an account'));
        await tester.pumpAndSettle();
        expect(find.text('Sign up'), findsOneWidget);
        await tester.ensureVisible(find.text('Sign up'));
        await tester.tap(find.text('Sign up'));
        await tester.pumpAndSettle(); // validation errors must not overflow
        expect(find.text('Enter a valid email'), findsOneWidget);
      });

      testWidgets('consent ${entry.key} ${dark ? "dark" : "light"}',
          (tester) async {
        SharedPreferences.setMockInitialValues(
            {'theme_mode': dark ? 'dark' : 'light'});
        final prefs = await SharedPreferences.getInstance();
        tester.view.physicalSize = entry.value * 3;
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);

        // Full app, consent not yet given -> router must show ConsentScreen.
        await tester.pumpWidget(ProviderScope(
          overrides: [
            sharedPrefsProvider.overrideWithValue(prefs),
            sensorLinkProvider.overrideWithValue(FakeSensorLink()),
            historyDbProvider.overrideWithValue(testHistoryDb()),
          ],
          child: const PosturaApp(),
        ));
        await tester.pumpAndSettle();
        expect(find.byType(ConsentScreen), findsOneWidget);
        final button = find.text('Agree and continue');
        await tester.ensureVisible(button);
        await tester.tap(button); // disabled until both boxes ticked
        await tester.pumpAndSettle();
        expect(find.byType(ConsentScreen), findsOneWidget);

        for (final box in [kConsentAgree, kConsentAge]) {
          await tester.ensureVisible(find.text(box));
          await tester.tap(find.text(box));
          await tester.pumpAndSettle();
        }
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(find.byType(ConsentScreen), findsNothing);
        expect(prefs.getString('consent.local'), kPrivacyVersion);
      });
    }
  }
}
