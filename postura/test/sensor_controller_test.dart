import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:postura/core/theme/app_theme.dart';
import 'package:postura/core/theme/theme_mode_provider.dart';
import 'package:postura/features/sensor/data/imu_sample.dart';
import 'package:postura/features/sensor/data/sensor_link.dart';
import 'package:postura/features/sensor/sensor_controller.dart';
import 'package:postura/features/sensor/sensor_debug_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_sensor_link.dart';

void main() {
  Future<(ProviderContainer, FakeSensorLink, SharedPreferences)> setUpContainer(
      {Map<String, Object> prefs = const {}}) async {
    SharedPreferences.setMockInitialValues(prefs);
    final p = await SharedPreferences.getInstance();
    final link = FakeSensorLink();
    final c = ProviderContainer(overrides: [
      sharedPrefsProvider.overrideWithValue(p),
      sensorLinkProvider.overrideWithValue(link),
    ]);
    return (c, link, p);
  }

  Future<void> settle([int ms = 0]) => Future.delayed(Duration(milliseconds: ms));

  setUp(() {
    SensorController.retryDelay = (s) => Duration(milliseconds: s * 20);
    SensorController.discoverTimeout = const Duration(milliseconds: 10);
  });
  tearDown(() {
    SensorController.retryDelay = (s) => Duration(seconds: s);
    SensorController.discoverTimeout = const Duration(seconds: 10);
  });

  test('remembered device the OS forgot: connect scans to re-discover it, then connects', () async {
    SharedPreferences.setMockInitialValues({'sensor.last_id': 'cc', 'sensor.last_name': 'SmartHealth-XIAO-TEST'});
    final p = await SharedPreferences.getInstance();
    final link = FakeSensorLink()..forgotten.add('cc');
    final c = ProviderContainer(overrides: [
      sharedPrefsProvider.overrideWithValue(p),
      sensorLinkProvider.overrideWithValue(link),
    ]);
    addTearDown(c.dispose);
    c.read(sensorControllerProvider);
    await settle(30);
    expect(c.read(sensorControllerProvider).status, SensorStatus.streaming);
    expect(link.connectCalls, 2);
    expect(link.scanning, isFalse);
  });

  test('scan → connect → stream → drop → auto-reconnect → disconnect', () async {
    final (c, link, prefs) = await setUpContainer();
    addTearDown(c.dispose);
    final ctl = c.read(sensorControllerProvider.notifier);
    await settle();
    expect(c.read(sensorControllerProvider).radio, RadioState.on);

    await ctl.startScan();
    link.scanCtl.add(const FoundSensor(id: 'aa', name: 'SmartHealth-nRF52840', rssi: -60));
    await settle();
    expect(c.read(sensorControllerProvider).found.single.name, 'SmartHealth-nRF52840');

    await ctl.connect('aa', name: 'SmartHealth-nRF52840');
    expect(link.scanning, isFalse);
    expect(c.read(sensorControllerProvider).status, SensorStatus.streaming);
    expect(prefs.getString('sensor.last_id'), 'aa');

    link.send('AX,0.072,AY,0.010,AZ');
    link.send(',1.');
    link.send('\r\n');
    await settle(150); // UI flush is 10 Hz
    final s = c.read(sensorControllerProvider);
    expect(s.last!.ax, 0.072);
    expect(s.format, SensorFormat.legacyAscii);
    expect(ctl.history, hasLength(1));

    // Link drops; first retry fails (after 20 ms), second succeeds (after 40 ms).
    link.failNextConnects = 1;
    link.drop();
    await settle();
    expect(c.read(sensorControllerProvider).status, SensorStatus.reconnecting);
    await settle(35);
    expect(link.connectCalls, 2);
    expect(c.read(sensorControllerProvider).status, SensorStatus.reconnecting);
    expect(c.read(sensorControllerProvider).error, contains('not found'));
    await settle(80);
    expect(c.read(sensorControllerProvider).status, SensorStatus.streaming);
    expect(link.connectCalls, 3);

    await ctl.disconnect();
    expect(c.read(sensorControllerProvider).status, SensorStatus.idle);
    link.drop();
    await settle(300);
    expect(link.connectCalls, 3, reason: 'no reconnect after user disconnect');
    expect(c.read(sensorControllerProvider).deviceId, 'aa', reason: 'still remembered');
  });

  test('remembered device auto-connects on start; radio off pauses it', () async {
    final (c, link, _) = await setUpContainer(
        prefs: {'sensor.last_id': 'bb', 'sensor.last_name': 'SmartHealth-FullTest'});
    addTearDown(c.dispose);
    c.read(sensorControllerProvider);
    await settle(10);
    expect(c.read(sensorControllerProvider).status, SensorStatus.streaming);
    expect(c.read(sensorControllerProvider).deviceName, 'SmartHealth-FullTest');

    link.radioCtl.add(RadioState.off);
    await settle();
    expect(c.read(sensorControllerProvider).status, SensorStatus.radioOff);
    link.radioCtl.add(RadioState.on);
    await settle(10);
    expect(c.read(sensorControllerProvider).status, SensorStatus.streaming);
  });

  const sizes = {
    'iPhone portrait': Size(390, 844),
    'iPhone landscape': Size(844, 390),
    'iPad portrait': Size(820, 1180),
    'iPad landscape': Size(1180, 820),
  };
  for (final dark in [false, true]) {
    for (final e in sizes.entries) {
      testWidgets('live data screen ${e.key} ${dark ? 'dark' : 'light'}', (tester) async {
        final (c, link, _) = await setUpContainer(prefs: {'sensor.last_id': 'aa'});
        tester.view.physicalSize = e.value * 3;
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
            theme: dark ? AppTheme.dark() : AppTheme.light(),
            home: const Scaffold(body: SensorDebugScreen()),
          ),
        ));
        await tester.pump();
        for (var i = 0; i < 20; i++) {
          link.send('AX,-0.090,AY,-0.121,AZ,');
          link.send('\r\n');
        }
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.textContaining('-0.090 g'), findsOneWidget);
        expect(find.textContaining('(EST.)'), findsOneWidget);
        await tester.ensureVisible(find.text('Start'));
        await tester.pump();
        await tester.pumpWidget(const SizedBox());
        c.dispose(); // stops the controller's 10 Hz UI timer before the test ends
      });
    }
  }
}
