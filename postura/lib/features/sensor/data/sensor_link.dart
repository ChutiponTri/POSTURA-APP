import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:universal_ble/universal_ble.dart';

/// Nordic UART Service used by both SmartHealth boards (docs/BLE_PROTOCOL.md).
abstract final class Nus {
  static const service = '6e400001-b5a3-f393-e0a9-e50e24dcca9e';
  static const rx = '6e400002-b5a3-f393-e0a9-e50e24dcca9e'; // phone → sensor
  static const tx = '6e400003-b5a3-f393-e0a9-e50e24dcca9e'; // notify
  static const namePrefix = 'SmartHealth';
}

enum RadioState { unknown, unsupported, unauthorized, off, on }

class FoundSensor {
  const FoundSensor({required this.id, required this.name, this.rssi});
  final String id;
  final String name;
  final int? rssi;
}

/// Thin seam over the BLE plugin so the controller can be tested with a fake.
abstract class SensorLink {
  Future<RadioState> radioState();
  Stream<RadioState> get radioChanges;
  Future<bool> turnRadioOn();

  /// Starts scanning; results arrive on [scanResults] until [stopScan].
  Future<void> startScan();
  Future<void> stopScan();
  Stream<FoundSensor> get scanResults;

  Future<void> connect(String id, {Duration timeout});
  Future<void> disconnect(String id);

  /// `false` when the link drops.
  Stream<bool> connectionChanges(String id);

  /// Discovers NUS, subscribes to TX and returns its notifications.
  Future<Stream<Uint8List>> openTx(String id);

  /// Writes to NUS RX (phone → pendant). Callers keep each write ≤ 20 bytes (MTU 23).
  Future<void> write(String id, Uint8List data);
}

final sensorLinkProvider = Provider<SensorLink>((ref) => UniversalBleLink());

class UniversalBleLink implements SensorLink {
  static RadioState _map(AvailabilityState s) => switch (s) {
        AvailabilityState.poweredOn => RadioState.on,
        AvailabilityState.poweredOff => RadioState.off,
        AvailabilityState.unauthorized => RadioState.unauthorized,
        AvailabilityState.unsupported => RadioState.unsupported,
        _ => RadioState.unknown,
      };

  @override
  Future<RadioState> radioState() async =>
      _map(await UniversalBle.getBluetoothAvailabilityState());

  @override
  Stream<RadioState> get radioChanges =>
      UniversalBle.availabilityStream.map(_map);

  @override
  Future<bool> turnRadioOn() => UniversalBle.enableBluetooth();

  @override
  Future<void> startScan() => UniversalBle.startScan(
        scanFilter: ScanFilter(
          withNamePrefix: [Nus.namePrefix],
          withServices: [Nus.service],
        ),
      );

  @override
  Future<void> stopScan() => UniversalBle.stopScan();

  @override
  Stream<FoundSensor> get scanResults => UniversalBle.scanStream
      .where((d) => (d.name ?? '').startsWith(Nus.namePrefix) ||
          d.services.contains(Nus.service))
      .map((d) => FoundSensor(
          id: d.deviceId, name: d.name ?? d.deviceId, rssi: d.rssi));

  @override
  Future<void> connect(String id, {Duration timeout = const Duration(seconds: 15)}) =>
      UniversalBle.connect(id, timeout: timeout);

  @override
  Future<void> disconnect(String id) => UniversalBle.disconnect(id);

  @override
  Stream<bool> connectionChanges(String id) => UniversalBle.connectionStream(id);

  @override
  Future<Stream<Uint8List>> openTx(String id) async {
    await UniversalBle.discoverServices(id);
    // Larger MTU lets newer firmware send whole lines; harmless if refused
    // (BlueZ stayed at 23 in our tests).
    try {
      await UniversalBle.requestMtu(id, 247);
    } catch (_) {}
    final stream = UniversalBle.characteristicValueStream(id, Nus.tx);
    await UniversalBle.subscribeNotifications(id, Nus.service, Nus.tx);
    return stream;
  }

  @override
  Future<void> write(String id, Uint8List data) =>
      UniversalBle.write(id, Nus.service, Nus.rx, data, withoutResponse: false);
}
