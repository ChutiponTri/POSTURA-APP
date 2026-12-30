import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:postura/features/history/data/history_db.dart';
import 'package:postura/core/theme/app_theme.dart';
import 'package:postura/core/theme/theme_mode_provider.dart';
import 'package:postura/features/auth/auth_controller.dart';
import 'package:postura/features/orgs/org_repository.dart';
import 'package:postura/features/settings/settings_screen.dart';
import 'package:postura/features/sensor/data/sensor_link.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_sensor_link.dart';
import 'support/test_db.dart';

class _FakeAuth extends AuthController {
  _FakeAuth(this._s);
  final AuthState _s;
  @override
  AuthState build() => _s;
}

void main() {
  const sizes = {
    'iPhone portrait': Size(390, 844),
    'iPhone landscape': Size(844, 390),
    'iPad landscape': Size(1180, 820),
  };
  const memberships = [
    Membership(orgId: '1', orgName: 'Class 6/2 — Morning group with a long name', role: 'member', pending: false),
    Membership(orgId: '2', orgName: 'Volleyball team', role: 'coach', pending: true),
  ];

  for (final online in [true, false]) {
    for (final e in sizes.entries) {
      testWidgets('settings with orgs ${e.key} online=$online', (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        tester.view.physicalSize = e.value * 3;
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(ProviderScope(
          overrides: [
            sharedPrefsProvider.overrideWithValue(prefs),
            sensorLinkProvider.overrideWithValue(FakeSensorLink()),
            historyDbProvider.overrideWithValue(testHistoryDb()),
            authControllerProvider.overrideWith(() => _FakeAuth(AuthState(
                online ? AuthMode.online : AuthMode.offline,
                userId: 'u1',
                email: 'student.with.a.long.address@school.example.org'))),
            membershipsProvider.overrideWith((ref) => Stream.value(memberships)),
          ],
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: const Scaffold(body: SettingsScreen()),
          ),
        ));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Volleyball team'));
        expect(find.text('Invitation · Coach'), findsOneWidget);
        expect(find.byTooltip('Accept'), online ? findsOneWidget : findsNothing);
        expect(find.text('Join with code'), online ? findsOneWidget : findsNothing);
        expect(find.textContaining(online ? 'Online' : 'Offline'), findsOneWidget);
      });
    }
  }
}
