import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:postura/features/sensor/data/packet_parser.dart';
import 'package:postura/features/sensor/data/pendant_protocol.dart';

import 'support/fake_pendant.dart';

void main() {
  test('posture packet decodes (layout = pendant_core posture.cpp sendPosturePacket)', () {
    final d = Uint8List.fromList(FakePendant.postureBytes(
        seq: 513, pitch: 23.4, roll: -5.5, tilt: 24.1, state: 3, grace: 7, battery: 64, flags: 0x31, alerts: 2));
    expect(PostureFrame.matches(d), isTrue);
    final p = PostureFrame.parse(d);
    expect(p.seq, 513);
    expect(p.pitch, closeTo(23.4, 1e-9));
    expect(p.roll, closeTo(-5.5, 1e-9));
    expect(p.tilt, closeTo(24.1, 1e-9));
    expect(p.state, PendantPosture.slouch);
    expect(p.graceLeft, 7);
    expect(p.battery, 64);
    expect(p.charging, isTrue);
    expect(p.alertsEnabled, isTrue);
    expect(p.forwardCalibrated, isTrue);
    expect(p.snoozed, isFalse);
    expect(p.alerts, 2);
  });

  test('event packet decodes (layout = posture.cpp emitEvent)', () {
    final b = ByteData(18)
      ..setUint8(0, 0x82)
      ..setUint16(1, 42, Endian.little)
      ..setUint32(3, 1798416000, Endian.little)
      ..setUint8(7, 2) // END
      ..setUint8(8, 3)
      ..setUint16(9, 95, Endian.little)
      ..setInt16(11, 287, Endian.little)
      ..setUint8(13, 0x03)
      ..setUint16(14, 12, Endian.little)
      ..setUint8(16, 55)
      ..setUint8(17, 1);
    final d = b.buffer.asUint8List();
    expect(PendantEvent.matches(d), isTrue);
    final e = PendantEvent.parse(d);
    expect(e.id, 42);
    expect(e.time, 1798416000);
    expect(e.timeSynced, isTrue);
    expect(e.kind, PendantEventKind.end);
    expect(e.count, 3);
    expect(e.durationS, 95);
    expect(e.peakDeg, closeTo(28.7, 1e-9));
    expect(e.dismissed, isTrue);
    expect(e.reactionS, 12);
    expect(e.battery, 55);
    d[7] = 5; // LOWBAT (fw 0.4.1)
    expect(PendantEvent.parse(d).kind, PendantEventKind.lowBattery);
  });

  test('packet kinds never collide: posture/event are not raw v1, raw v1 is not posture', () {
    final posture = Uint8List.fromList(FakePendant.postureBytes(flags: 0xFF));
    expect(posture.length, 14);
    final raw = Uint8List(16)..[0] = 0x81..[15] = 0x80;
    expect(PostureFrame.matches(raw), isFalse);
    expect(PendantEvent.matches(raw), isFalse);
    // the sample parser ignores posture packets only because the controller routes them first;
    // check raw still parses as binary v1
    expect(SensorParser().feed(raw, 0), hasLength(1));
  });

  test('reply assembler joins split notifications, skips legacy sensor lines', () {
    final a = ReplyAssembler();
    expect(a.feed(Uint8List.fromList('CFG en=1 warn=10 sl'.codeUnits)), isEmpty);
    expect(a.feed(Uint8List.fromList('ouch=20\nOK CFG?\n'.codeUnits)),
        ['CFG en=1 warn=10 slouch=20', 'OK CFG?']);
    expect(a.feed(Uint8List.fromList('AX,0.07,AY,0.01,AZ,1.0\r\n'.codeUnits)), isEmpty);
  });

  test('defaults/presets/validation mirror the firmware rules', () {
    final d = PendantCfg.defaults;
    expect(d['slouch'], 20);
    expect(d['grace'], 10);
    expect(PendantCfg.presetOf(d), 'Standard');
    expect(PendantCfg.presetOf({...d, ...PendantCfg.presets['Strict']!}), 'Strict');
    expect(PendantCfg.presetOf({...d, 'slouch': 22}), isNull);
    for (final p in PendantCfg.presets.values) {
      expect(PendantCfg.validate({...d, ...p}), isNull);
    }
    expect(PendantCfg.validate({...d, 'warn': 25, 'slouch': 20}), contains('below'));
    expect(PendantCfg.validate({...d, 'grace': 0}), contains('1–600'));
  });

  test('CFG command builder: short lines, warn+slouch first and together', () {
    final cmds = PendantCfg.commands({
      'grace': 5, 'pwr': 60, 'slouch': 15, 'repeat': 20, 'on': 400, 'pulses': 1, 'warn': 7, 'maxrep': 5,
    });
    expect(cmds.first, startsWith('CFG slouch=15 warn=7'));
    expect(cmds.every((c) => c.length < 100), isTrue);
    expect(cmds.join(' ').split('=').length - 1, 8);
    expect(PendantCfg.parseLine('CFG en=1 warn=10 bogus slouch=20'), {'en': 1, 'warn': 10, 'slouch': 20});
  });
}
