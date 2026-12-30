import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:postura/features/history/data/history_db.dart';
import 'package:postura/core/theme/app_theme.dart';
import 'package:postura/core/theme/theme_mode_provider.dart';
import 'package:postura/features/sensor/data/pendant_protocol.dart';
import 'package:postura/features/sensor/data/sensor_link.dart';
import 'package:postura/features/sensor/sensor_controller.dart';
import 'package:postura/features/settings/alert_settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_pendant.dart';
import 'support/fake_sensor_link.dart';
import 'support/test_db.dart';

void main() {
  Future<(ProviderContainer, FakeSensorLink)> setUpContainer({bool firmware = true, String hw = 'xiao-sense'}) async {
    SharedPreferences.setMockInitialValues({'sensor.last_id': 'aa', 'sensor.last_name': 'SmartHealth-XIAO-TEST'});
    final p = await SharedPreferences.getInstance();
    final link = FakeSensorLink();
    if (firmware) FakePendant(link, hw: hw);
    final c = ProviderContainer(overrides: [
      sharedPrefsProvider.overrideWithValue(p),
      sensorLinkProvider.overrideWithValue(link),
      historyDbProvider.overrideWithValue(testHistoryDb()),
    ]);
    return (c, link);
  }

  Future<void> settle([int ms = 0]) => Future.delayed(Duration(milliseconds: ms));

  setUp(() => SensorController.commandTimeout = const Duration(milliseconds: 200));
  tearDown(() => SensorController.commandTimeout = const Duration(seconds: 3));

  test('handshake reads firmware + config; posture packets reach the state', () async {
    final (c, link) = await setUpContainer();
    addTearDown(c.dispose);
    c.read(sensorControllerProvider); // build → auto-connect remembered device
    await settle(50);
    final s = c.read(sensorControllerProvider);
    expect(s.streaming, isTrue);
    expect(link.commands.first, startsWith('TIME '));
    expect(s.firmware, '0.3.0');
    expect(s.pendantCfg, PendantCfg.defaults);
    expect(s.configurable, isTrue);

    link.sendBytes(FakePendant.postureBytes(pitch: 25, state: 3, grace: 4, battery: 70));
    await settle(150);
    final s2 = c.read(sensorControllerProvider);
    expect(s2.posture!.state, PendantPosture.slouch);
    expect(s2.posture!.graceLeft, 4);
    expect(s2.battery, 70);
  });

  test('ESP32-C6 without battery divider: battery "not measured"; low-battery flag decodes', () async {
    final (c, link) = await setUpContainer(hw: 'xiao-esp32c6');
    addTearDown(c.dispose);
    c.read(sensorControllerProvider);
    await settle(50);
    link.sendBytes(FakePendant.postureBytes(battery: 255));
    await settle(150);
    var s = c.read(sensorControllerProvider);
    expect(s.hardware, 'xiao-esp32c6');
    expect(s.batteryNotMeasured, isTrue);

    link.sendBytes(FakePendant.postureBytes(battery: 12, flags: 0x90));
    await settle(150);
    s = c.read(sensorControllerProvider);
    expect(s.batteryNotMeasured, isFalse);
    expect(s.posture!.lowBattery, isTrue);
  });

  test('applyConfig sends only changes (warn+slouch together) and handles errors', () async {
    final (c, link) = await setUpContainer();
    addTearDown(c.dispose);
    final ctl = c.read(sensorControllerProvider.notifier);
    await settle(50);
    link.commands.clear();

    expect(await ctl.applyConfig({'slouch': 25, 'grace': 15}), isNull);
    expect(link.commands, ['CFG slouch=25 warn=10 grace=15']);
    expect(c.read(sensorControllerProvider).pendantCfg!['grace'], 15);

    expect(await ctl.applyConfig({'warn': 30}), contains('below')); // caught before sending
    expect(link.commands, hasLength(1));

    expect(await ctl.calibrate(forward: true), contains('CAL first'));
    expect(await ctl.calibrate(), isNull);
    expect(c.read(sensorControllerProvider).calibrated, isTrue);
    expect(await ctl.calibrate(forward: true), isNull);
    expect(await ctl.testBuzz(), isNull);
  });

  test('old firmware without commands: still streams, settings stay read-only', () async {
    final (c, link) = await setUpContainer(firmware: false);
    addTearDown(c.dispose);
    c.read(sensorControllerProvider);
    await settle(400); // TIME times out (200 ms)
    final s = c.read(sensorControllerProvider);
    expect(s.streaming, isTrue);
    expect(s.pendantCfg, isNull);
    expect(s.configurable, isFalse);
    expect(await c.read(sensorControllerProvider.notifier).testBuzz(), 'Pendant did not answer');
  });

  const sizes = {
    'iPhone portrait': Size(390, 844),
    'iPhone landscape': Size(844, 390),
    'iPad portrait': Size(820, 1180),
    'iPad landscape': Size(1180, 820),
  };
  for (final dark in [false, true]) {
    for (final e in sizes.entries) {
      testWidgets('alert settings ${e.key} ${dark ? 'dark' : 'light'}', (tester) async {
        late ProviderContainer c;
        late FakeSensorLink link;
        await tester.runAsync(() async {
          (c, link) = await setUpContainer();
          c.read(sensorControllerProvider);
          await settle(50);
        });
        tester.view.physicalSize = e.value * 3;
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            theme: dark ? AppTheme.dark() : AppTheme.light(),
            home: const Scaffold(body: AlertSettingsScreen()),
          ),
        ));
        await tester.runAsync(() async {
          link.sendBytes(FakePendant.postureBytes(pitch: 12.5, state: 2));
          await settle(150); // controller's 10 Hz UI timer runs in real time
        });
        await tester.pump();
        expect(find.text('Warning'), findsOneWidget);
        expect(find.text('Standard preset'), findsOneWidget);

        // choose Strict → dirty → Save enabled
        await tester.ensureVisible(find.text('Strict'));
        await tester.pump();
        await tester.tap(find.text('Strict'));
        await tester.pump();
        expect(find.text('Unsaved changes'), findsOneWidget);

        // open advanced section, everything must still lay out without overflow
        await tester.ensureVisible(find.text('ADVANCED (MOVEMENT & FILTERING)'));
        await tester.tap(find.text('ADVANCED (MOVEMENT & FILTERING)'));
        await tester.pump();
        expect(find.text('Angle smoothing'), findsOneWidget);

        await tester.ensureVisible(find.text('Save to pendant'));
        await tester.pump();
        await tester.runAsync(() async {
          await tester.tap(find.text('Save to pendant'));
          await settle(100);
        });
        await tester.pump();
        expect(c.read(sensorControllerProvider).pendantCfg!['slouch'], 15);
        expect(link.commands.any((cmd) => cmd.contains('slouch=15') && cmd.contains('warn=7')), isTrue);

        await tester.pumpWidget(const SizedBox());
        c.dispose();
        await tester.pump(const Duration(seconds: 5)); // let SnackBar timers finish
      });
    }
  }

  testWidgets('alert settings without a pendant shows defaults read-only', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final p = await SharedPreferences.getInstance();
    final c = ProviderContainer(overrides: [
      sharedPrefsProvider.overrideWithValue(p),
      sensorLinkProvider.overrideWithValue(FakeSensorLink()),
      historyDbProvider.overrideWithValue(testHistoryDb()),
    ]);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(theme: AppTheme.dark(), home: const Scaffold(body: AlertSettingsScreen())),
    ));
    await tester.pump();
    expect(find.text('Pendant not connected'), findsOneWidget);
    expect(find.textContaining('firmware 0.3+'), findsOneWidget);
    final save = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Save to pendant'));
    expect(save.onPressed, isNull);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });
}
