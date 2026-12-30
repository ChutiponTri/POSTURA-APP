import 'dart:async';
import 'dart:typed_data';

import 'package:postura/features/sensor/data/sensor_link.dart';

/// In-memory [SensorLink] for widget/controller tests.
class FakeSensorLink implements SensorLink {
  FakeSensorLink({this.radio = RadioState.on});

  RadioState radio;
  final radioCtl = StreamController<RadioState>.broadcast();
  final scanCtl = StreamController<FoundSensor>.broadcast();
  final connCtl = StreamController<bool>.broadcast();
  StreamController<Uint8List> txCtl = StreamController<Uint8List>.broadcast();
  int connectCalls = 0;
  int failNextConnects = 0;
  bool scanning = false;

  /// Devices the OS cache forgot (like BlueZ "not available"): connect fails until a scan sees them.
  final forgotten = <String>{};

  @override
  Future<RadioState> radioState() async => radio;
  @override
  Stream<RadioState> get radioChanges => radioCtl.stream;
  @override
  Future<bool> turnRadioOn() async {
    radio = RadioState.on;
    radioCtl.add(radio);
    return true;
  }

  @override
  Future<void> startScan() async {
    scanning = true;
    for (final id in forgotten.toList()) {
      scheduleMicrotask(() {
        forgotten.remove(id);
        scanCtl.add(FoundSensor(id: id, name: 'SmartHealth-XIAO-TEST', rssi: -60));
      });
    }
  }
  @override
  Future<void> stopScan() async => scanning = false;
  @override
  Stream<FoundSensor> get scanResults => scanCtl.stream;

  @override
  Future<void> connect(String id, {Duration timeout = const Duration(seconds: 15)}) async {
    connectCalls++;
    if (forgotten.contains(id)) throw StateError('Device $id not available');
    if (failNextConnects > 0) {
      failNextConnects--;
      throw TimeoutException('fake timeout');
    }
  }

  @override
  Future<void> disconnect(String id) async {}
  @override
  Stream<bool> connectionChanges(String id) => connCtl.stream;
  @override
  Future<Stream<Uint8List>> openTx(String id) async => txCtl.stream;

  /// Everything the app wrote to RX, as text; [onCommand] can answer like the firmware.
  final written = StringBuffer();
  final commands = <String>[];
  String Function(String command)? onCommand;

  @override
  Future<void> write(String id, Uint8List data) async {
    written.write(String.fromCharCodes(data));
    var text = written.toString();
    int nl;
    while ((nl = text.indexOf('\n')) >= 0) {
      final cmd = text.substring(0, nl);
      text = text.substring(nl + 1);
      commands.add(cmd);
      final answer = onCommand?.call(cmd);
      if (answer != null && answer.isNotEmpty) {
        scheduleMicrotask(() => send(answer.endsWith('\n') ? answer : '$answer\n'));
      }
    }
    written
      ..clear()
      ..write(text);
  }

  void sendBytes(List<int> bytes) => txCtl.add(Uint8List.fromList(bytes));

  /// Simulates the link dropping; a fresh TX stream is used on reconnect.
  void drop() {
    connCtl.add(false);
    txCtl = StreamController<Uint8List>.broadcast();
  }

  void send(String ascii) => txCtl.add(Uint8List.fromList(ascii.codeUnits));
}
