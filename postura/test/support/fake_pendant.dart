import 'package:postura/features/sensor/data/pendant_protocol.dart';

import 'fake_sensor_link.dart';

/// Answers commands like pendant firmware 0.4 (pendant_core/src/comm.cpp) so controller/UI tests can run offline.
class FakePendant {
  FakePendant(this.link, {this.hw = 'xiao-sense'}) {
    link.onCommand = _answer;
  }

  final FakeSensorLink link;
  final String hw;
  final cfg = PendantCfg.defaults;
  bool cal = false, fwd = false;
  int buzzes = 0;

  /// `STATS?` reply (firmware ≥ 0.4.1); null = old firmware (ERR unknown).
  String? statsLine;

  /// Events in the pendant's ring, replayed by `LOG?`; `LOG ACK <id>` drops them.
  final log = <List<int>>[];
  int? ackedUpTo;

  String _answer(String cmd) {
    final parts = cmd.trim().split(RegExp(r'\s+'));
    final c = parts.first.toUpperCase();
    switch (c) {
      case 'TIME':
        return 'OK TIME';
      case 'INFO?':
        return 'INFO fw=0.3.0 hw=$hw name=SmartHealth-XIAO-TEST rate=25 stream=1 vibpin=D7 '
            'imu=ok cal=${cal ? 1 : 0} fwd=${fwd ? 1 : 0} time=1';
      case 'CFG?':
        final kv = cfg.entries.map((e) => '${e.key}=${e.value}').toList();
        return 'CFG ${kv.sublist(0, 8).join(' ')}\nCFG ${kv.sublist(8).join(' ')}\nOK CFG?';
      case 'CFG':
        if (parts.length > 1 && parts[1].toUpperCase() == 'RESET') {
          cfg.addAll(PendantCfg.defaults);
          return 'OK CFG RESET';
        }
        final next = {...cfg};
        for (final kv in parts.skip(1)) {
          final i = kv.indexOf('=');
          final k = kv.substring(0, i).toLowerCase();
          final v = int.parse(kv.substring(i + 1));
          final p = PendantCfg.params.where((p) => p.key == k);
          if (p.isEmpty) return 'ERR CFG unknown key ${k.toUpperCase()}';
          if (v < p.first.min || v > p.first.max) return 'ERR CFG $k range ${p.first.min}..${p.first.max}';
          next[k] = v;
        }
        if (next['warn']! >= next['slouch']!) return 'ERR CFG warn must be < slouch';
        cfg.addAll(next);
        return 'OK CFG';
      case 'CAL':
        if (parts.length > 1 && parts[1].toUpperCase() == 'FWD') {
          if (!cal) return 'ERR CAL FWD (CAL first, hold still, lean further than 8 deg)';
          fwd = true;
          return 'OK CAL FWD';
        }
        cal = true;
        return 'OK CAL';
      case 'STATS?':
        return statsLine ?? 'ERR unknown STATS?';
      case 'LOG?':
        for (final e in log) {
          link.sendBytes(e);
        }
        return 'LOG n=${log.length}\nOK LOG';
      case 'LOG':
        ackedUpTo = int.parse(parts[2]);
        log.removeWhere((e) => (e[1] | (e[2] << 8)) <= ackedUpTo!);
        return 'OK LOG ACK n=${log.length}';
      case 'BUZZ':
        buzzes++;
        return 'OK BUZZ';
      case 'ACK':
        return 'OK ACK';
      case 'SNOOZE':
        return 'OK SNOOZE ${parts.length > 1 ? parts[1] : 30}';
      default:
        return 'ERR unknown $c';
    }
  }

  /// A posture packet (14 B, type 0x81) as the firmware builds it.
  static List<int> postureBytes({
    int seq = 0,
    double pitch = 0,
    double roll = 0,
    double tilt = 0,
    int state = 1,
    int grace = 255,
    int battery = 80,
    int flags = 0x10,
    int alerts = 0,
  }) {
    List<int> i16(double v) {
      final x = (v * 10).round() & 0xFFFF;
      return [x & 0xFF, x >> 8];
    }

    return [
      0x81, seq & 0xFF, seq >> 8, ...i16(pitch), ...i16(roll), ...i16(tilt),
      state, grace, battery, flags, alerts,
    ];
  }

  /// An event packet (18 B, type 0x82) as the firmware builds it (posture.cpp emitEvent).
  static List<int> eventBytes({
    required int id,
    required int time,
    bool synced = true,
    int kind = 2,
    int count = 1,
    int durationS = 30,
    double peak = 25,
    bool dismissed = false,
    int? reactionS = 8,
    int battery = 80,
    int state = 1,
  }) {
    List<int> u16(int v) => [v & 0xFF, (v >> 8) & 0xFF];
    final pk = (peak * 10).round() & 0xFFFF;
    return [
      0x82,
      ...u16(id),
      time & 0xFF, (time >> 8) & 0xFF, (time >> 16) & 0xFF, (time >> 24) & 0xFF,
      kind,
      count,
      ...u16(durationS),
      ...u16(pk),
      (synced ? 1 : 0) | (dismissed ? 2 : 0),
      ...u16(reactionS ?? 0xFFFF),
      battery,
      state,
    ];
  }
}
