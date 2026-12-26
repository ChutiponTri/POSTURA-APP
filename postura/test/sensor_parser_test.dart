import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:postura/features/sensor/data/imu_sample.dart';
import 'package:postura/features/sensor/data/packet_parser.dart';

Uint8List _b(String s) => Uint8List.fromList(s.codeUnits);

/// Replays a capture from tools/ble_capture.py: [[t_seconds, hex], ...].
List<ImuSample> _replay(String file, SensorParser p) {
  final rows = jsonDecode(File('test/fixtures/$file').readAsStringSync()) as List;
  final out = <ImuSample>[];
  for (final r in rows) {
    final hex = r[1] as String;
    final bytes = Uint8List.fromList([
      for (var i = 0; i < hex.length; i += 2) int.parse(hex.substring(i, i + 2), radix: 16)
    ]);
    out.addAll(p.feed(bytes, ((r[0] as num) * 1e6).round()));
  }
  return out;
}

void main() {
  group('legacy ASCII', () {
    test('reassembles a line split 20 + 3 + 2 and rebuilds AZ', () {
      final p = SensorParser();
      expect(p.feed(_b('AX,0.072,AY,0.010,AZ'), 1000), isEmpty);
      expect(p.feed(_b(',1.'), 91000), isEmpty);
      final s = p.feed(_b('\r\n'), 182000).single;
      expect(s.ax, 0.072);
      expect(s.ay, 0.010);
      expect(s.az, closeTo(math.sqrt(1 - 0.072 * 0.072 - 0.01 * 0.01), 1e-9));
      expect(s.azEstimated, isTrue);
      expect(s.tMicros, 1000, reason: 'timestamp = arrival of the AX piece');
      expect(p.format, SensorFormat.legacyAscii);
    });

    test('negative AZ sign is kept and reused when the sign is lost', () {
      final p = SensorParser();
      final a = p.feed(_b('AX,0.280,AY,-0.012,AZ,-0\r\n'), 0).single;
      expect(a.az, lessThan(0));
      // "AZ," with no digits: sign unknown → reuse the last one.
      final b = p.feed(_b('AX,-0.090,AY,-0.121,AZ,\r\n'), 1).single;
      expect(b.az, lessThan(0));
      expect(p.stats.missingAz, 0);
    });

    test('lost CRLF: two readings merged still both parse', () {
      final p = SensorParser();
      final out = p.feed(_b('AX,0.072,AY,0.010,AZ,1.AX,0.074,AY,0.011,AZ,1.\r\n'), 0);
      expect(out.map((s) => s.ax), [0.072, 0.074]);
      expect(p.stats.merged, 1);
    });

    test('lost AZ piece and orphan pieces', () {
      final p = SensorParser();
      final out = [
        ...p.feed(_b('AX,0.280,AY,-0.012,A'), 0),
        ...p.feed(_b('\r\n'), 1), // the ",AZ,-" piece was dropped
        ...p.feed(_b('Z,-'), 2), // orphan from a reading whose start was lost
        ...p.feed(_b('\r\n'), 3),
      ];
      expect(out.single.ax, 0.280);
      expect(p.stats.missingAz, 1);
    });

    test('a fixed firmware sending the full AZ value is used as-is', () {
      final s = SensorParser().feed(_b('AX,0.100,AY,0.200,AZ,-0.970\r\n'), 0).single;
      expect(s.az, -0.970);
      expect(s.azEstimated, isFalse);
    });

    test('garbage does not grow the buffer forever', () {
      final p = SensorParser();
      for (var i = 0; i < 100; i++) {
        p.feed(_b('xxxxxxxxxxxxxxxxxxxx'), i);
      }
      expect(p.feed(_b('AX,0.1,AY,0.2,AZ,0.\r\n'), 101), hasLength(1));
      expect(p.stats.discardedBytes, greaterThan(1900));
    });
  });

  group('real captures (2026-12-25, nRF52840)', () {
    test('static Z-up: all readings recovered, |a| ≈ 1 g', () {
      final p = SensorParser();
      final s = _replay('cap_20261225_nrf_static.json', p);
      expect(s.length, 113); // same as tools/ble_capture.py
      expect(s.every((x) => x.az > 0.99), isTrue);
      expect(s.map((x) => x.ax).reduce(math.max), lessThan(0.09));
      // Timestamps strictly increasing.
      for (var i = 1; i < s.length; i++) {
        expect(s[i].tMicros, greaterThanOrEqualTo(s[i - 1].tMicros));
      }
    });

    test('negative AX/AY capture: AZ sign missing, still parsed', () {
      final p = SensorParser();
      final s = _replay('cap_20261225_130753.json', p);
      expect(s.length, 164);
      expect(s.every((x) => x.azEstimated), isTrue);
    });

    test('sensor on its side: gravity on X', () {
      final s = _replay('cap_20261225_130956.json', SensorParser());
      expect(s.length, 166);
      final meanAx = s.map((x) => x.ax).reduce((a, b) => a + b) / s.length;
      expect(meanAx, closeTo(0.99, 0.03));
      expect(s.map((x) => x.tiltFromZ).reduce(math.min), greaterThan(70));
    });
  });

  group('binary v1', () {
    Uint8List packet(int seq, {int ax = 0, int ay = 0, int az = 1000, int gx = 15, int battery = 87, int flags = 0x81}) {
      final b = ByteData(16)
        ..setUint16(0, seq, Endian.little)
        ..setInt16(2, ax, Endian.little)
        ..setInt16(4, ay, Endian.little)
        ..setInt16(6, az, Endian.little)
        ..setInt16(8, gx, Endian.little)
        ..setInt16(10, -20, Endian.little)
        ..setInt16(12, 0, Endian.little)
        ..setUint8(14, battery)
        ..setUint8(15, flags);
      return b.buffer.asUint8List();
    }

    test('decodes fields, battery, charging, seq gaps incl. wrap', () {
      final p = SensorParser();
      final a = p.feed(packet(65534, ax: -250), 0).single;
      expect(p.format, SensorFormat.binaryV1);
      expect(a.ax, -0.25);
      expect(a.az, 1.0);
      expect(a.gx, 1.5);
      expect(a.gy, -2.0);
      expect(a.azEstimated, isFalse);
      expect(p.battery, 87);
      expect(p.charging, isTrue);
      p.feed(packet(65535), 1);
      p.feed(packet(2), 2); // 0 and 1 lost across the wrap
      expect(p.stats.seqGaps, 2);
      p.feed(packet(3, battery: 255), 3);
      expect(p.battery, isNull);
    });
  });
}
