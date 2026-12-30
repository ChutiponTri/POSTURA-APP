
import 'package:flutter/foundation.dart';

/// Pendant firmware ≥ 0.3.0 protocol on top of NUS (docs/BLE_PROTOCOL.md, docs/POSTURE_ALERTS.md).
///   pendant → phone: 16 B raw v1 · 14 B posture (0x81) · 18 B event (0x82) · ASCII reply lines
///   phone → pendant: ASCII command lines ("CFG slouch=20", "CAL", "BUZZ", …)

enum PendantPosture { noCal, good, warn, slouch, moving, unknown }

/// Live posture computed on the pendant (edge autonomy).
@immutable
class PostureFrame {
  const PostureFrame({
    required this.seq,
    required this.pitch,
    required this.roll,
    required this.tilt,
    required this.state,
    required this.graceLeft,
    required this.battery,
    required this.flags,
    required this.alerts,
  });

  final int seq;
  final double pitch, roll, tilt; // degrees from neutral
  final PendantPosture state;
  final int? graceLeft; // s until the next buzz
  final int? battery;
  final int flags;
  final int alerts; // buzzes in the current episode

  bool get charging => flags & 0x01 != 0;
  bool get motorOn => flags & 0x02 != 0;
  bool get imuFault => flags & 0x04 != 0;
  bool get snoozed => flags & 0x08 != 0;
  bool get alertsEnabled => flags & 0x10 != 0;
  bool get forwardCalibrated => flags & 0x20 != 0;
  bool get timeSynced => flags & 0x40 != 0;
  bool get lowBattery => flags & 0x80 != 0;

  static bool matches(Uint8List d) => d.length == 14 && d[0] == 0x81;

  static PostureFrame parse(Uint8List d) {
    final b = ByteData.sublistView(d);
    final st = d[9];
    return PostureFrame(
      seq: b.getUint16(1, Endian.little),
      pitch: b.getInt16(3, Endian.little) / 10,
      roll: b.getInt16(5, Endian.little) / 10,
      tilt: b.getUint16(7, Endian.little) / 10,
      state: st < 5 ? PendantPosture.values[st] : PendantPosture.unknown,
      graceLeft: d[10] == 255 ? null : d[10],
      battery: d[11] == 255 ? null : d[11].clamp(0, 100),
      flags: d[12],
      alerts: d[13],
    );
  }
}

enum PendantEventKind { alert, end, ack, snooze, lowBattery, unknown }

/// Something the pendant did (buzz, episode end, dismissal) — feeds history/analytics.
@immutable
class PendantEvent {
  const PendantEvent({
    required this.id,
    required this.time,
    required this.timeSynced,
    required this.kind,
    required this.count,
    required this.durationS,
    required this.peakDeg,
    required this.dismissed,
    required this.reactionS,
    required this.battery,
  });

  final int id;
  final int time; // unix s if [timeSynced], else pendant uptime s
  final bool timeSynced;
  final PendantEventKind kind;
  final int count; // alert #, or alerts in the episode for END
  final int durationS;
  final double peakDeg;
  final bool dismissed;
  final int? reactionS; // first buzz → corrected
  final int? battery;

  /// Wire value of [kind] (BLE_PROTOCOL.md event packet byte 7).
  int get rawKind => switch (kind) {
        PendantEventKind.alert => 1,
        PendantEventKind.end => 2,
        PendantEventKind.ack => 3,
        PendantEventKind.snooze => 4,
        PendantEventKind.lowBattery => 5,
        PendantEventKind.unknown => 0,
      };

  static bool matches(Uint8List d) => d.length == 18 && d[0] == 0x82;

  static PendantEvent parse(Uint8List d) {
    final b = ByteData.sublistView(d);
    final k = d[7];
    final react = b.getUint16(14, Endian.little);
    return PendantEvent(
      id: b.getUint16(1, Endian.little),
      time: b.getUint32(3, Endian.little),
      timeSynced: d[13] & 0x01 != 0,
      kind: switch (k) {
        1 => PendantEventKind.alert,
        2 => PendantEventKind.end,
        3 => PendantEventKind.ack,
        4 => PendantEventKind.snooze,
        5 => PendantEventKind.lowBattery,
        _ => PendantEventKind.unknown,
      },
      count: d[8],
      durationS: b.getUint16(9, Endian.little),
      peakDeg: b.getInt16(11, Endian.little) / 10,
      dismissed: d[13] & 0x02 != 0,
      reactionS: react == 0xFFFF ? null : react,
      battery: d[16] == 255 ? null : d[16],
    );
  }
}

/// Splits ASCII notifications into reply lines ("OK …", "ERR …", "CFG …"). Legacy sensor text
/// (`AX,…`, CRLF) is ignored here — the sample parser handles it.
class ReplyAssembler {
  final StringBuffer _buf = StringBuffer();

  List<String> feed(Uint8List d) {
    final out = <String>[];
    for (final c in d) {
      if (c == 10) {
        final line = _buf.toString().replaceAll('\r', '').trim();
        _buf.clear();
        if (line.isNotEmpty && !line.startsWith('AX,')) out.add(line);
      } else if (c >= 32 && c < 127 || c == 13) {
        _buf.writeCharCode(c);
        if (_buf.length > 200) _buf.clear();
      }
    }
    return out;
  }

  void reset() => _buf.clear();
}

/// One tunable pendant parameter. Ranges/defaults mirror `cfgDefs` in pendant_core/src/posture.cpp (both pendants).
@immutable
class CfgParam {
  const CfgParam(this.key, this.label, this.min, this.max, this.def,
      {this.unit = '', this.step = 1, this.help = '', this.advanced = false});
  final String key, label, unit, help;
  final int min, max, def, step;
  final bool advanced;
}

abstract final class PendantCfg {
  static const params = <CfgParam>[
    CfgParam('en', 'Vibration alerts', 0, 1, 1, help: 'Pendant buzzes on its own, phone or not'),
    CfgParam('warn', 'Warning angle', 3, 60, 10, unit: '°', help: 'Shown as WARNING, no buzz'),
    CfgParam('slouch', 'Slouch angle', 5, 90, 20, unit: '°', help: 'Slouch timer starts'),
    CfgParam('grace', 'Buzz after', 1, 600, 10, unit: 's', help: 'Slouch held this long before the first buzz'),
    CfgParam('repeat', 'Remind every', 0, 600, 30, unit: 's', step: 5, help: '0 = buzz once per slouch'),
    CfgParam('maxrep', 'Max buzzes per slouch', 1, 20, 3),
    CfgParam('side', 'Side lean angle', 0, 90, 0, unit: '°', help: '0 = off · needs forward calibration'),
    CfgParam('pulses', 'Pulses', 1, 5, 2),
    CfgParam('on', 'Pulse length', 50, 2000, 300, unit: 'ms', step: 50),
    CfgParam('pwr', 'Strength', 10, 100, 100, unit: '%', step: 10),
    CfgParam('off', 'Pause between pulses', 50, 2000, 200, unit: 'ms', step: 50, advanced: true),
    CfgParam('hyst', 'Hysteresis', 1, 10, 3, unit: '°', advanced: true, help: 'Must come back this far to count as corrected'),
    CfgParam('motion', 'Movement threshold', 10, 500, 60, unit: '°/s', step: 10, advanced: true,
        help: 'Faster turning = moving, timer paused'),
    CfgParam('still', 'Still time after movement', 0, 30, 2, unit: 's', advanced: true),
    CfgParam('tau', 'Angle smoothing', 100, 5000, 500, unit: 'ms', step: 100, advanced: true,
        help: 'Higher = ignores more pendant swing, reacts slower'),
    CfgParam('rate', 'Live updates to phone', 0, 25, 10, unit: 'Hz', advanced: true),
  ];

  static CfgParam param(String key) => params.firstWhere((p) => p.key == key);

  static Map<String, int> get defaults => {for (final p in params) p.key: p.def};

  /// Presets for the settings page (only the keys that differ per preset).
  static const presets = <String, Map<String, int>>{
    'Gentle': {'warn': 15, 'slouch': 30, 'grace': 30, 'repeat': 60, 'maxrep': 2, 'pulses': 1, 'on': 300, 'pwr': 60},
    'Standard': {'warn': 10, 'slouch': 20, 'grace': 10, 'repeat': 30, 'maxrep': 3, 'pulses': 2, 'on': 300, 'pwr': 100},
    'Strict': {'warn': 7, 'slouch': 15, 'grace': 5, 'repeat': 20, 'maxrep': 5, 'pulses': 2, 'on': 400, 'pwr': 100},
  };

  /// Name of the preset [cfg] matches, or null (= Custom).
  static String? presetOf(Map<String, int> cfg) {
    for (final e in presets.entries) {
      if (e.value.entries.every((kv) => cfg[kv.key] == kv.value)) return e.key;
    }
    return null;
  }

  /// Validation shared with the firmware: range + warn < slouch. Returns an error or null.
  static String? validate(Map<String, int> cfg) {
    for (final p in params) {
      final v = cfg[p.key];
      if (v == null) continue;
      if (v < p.min || v > p.max) return '${p.label} must be ${p.min}–${p.max}${p.unit}';
    }
    final w = cfg['warn'], s = cfg['slouch'];
    if (w != null && s != null && w >= s) return 'Warning angle must be below the slouch angle';
    return null;
  }

  /// Parses "CFG en=1 warn=10 …" into a map (ignores unknown keys).
  static Map<String, int> parseLine(String line) {
    final out = <String, int>{};
    for (final tok in line.split(' ').skip(1)) {
      final i = tok.indexOf('=');
      if (i <= 0) continue;
      final v = int.tryParse(tok.substring(i + 1));
      if (v != null) out[tok.substring(0, i).toLowerCase()] = v;
    }
    return out;
  }

  /// Builds CFG commands for [changed] keys. Each line stays short (firmware line ≤ 111 chars) and
  /// warn+slouch travel together so the warn<slouch check never sees a half-applied pair.
  static List<String> commands(Map<String, int> changed) {
    final keys = changed.keys.toList()
      ..sort((a, b) {
        int rank(String k) => k == 'warn' || k == 'slouch' ? 0 : 1;
        return rank(a).compareTo(rank(b));
      });
    final out = <String>[];
    var cur = <String>[];
    for (final k in keys) {
      cur.add('$k=${changed[k]}');
      if (cur.length == 6) {
        out.add('CFG ${cur.join(' ')}');
        cur = [];
      }
    }
    if (cur.isNotEmpty) out.add('CFG ${cur.join(' ')}');
    return out;
  }
}

/// Firmware identity from "INFO fw=0.3.0 hw=xiao-sense …".
Map<String, String> parseKeyValues(String line) {
  final out = <String, String>{};
  for (final tok in line.split(' ').skip(1)) {
    final i = tok.indexOf('=');
    if (i > 0) out[tok.substring(0, i)] = tok.substring(i + 1);
  }
  return out;
}

/// `STATS up=… good=… warn=… slouch=… moving=… nocal=… episodes=… alerts=… acks=… score=… bat0=… bat=…`
/// (firmware ≥ 0.4.1): counters since the pendant was switched on.
@immutable
class PendantStats {
  const PendantStats({
    required this.upS,
    required this.goodS,
    required this.warnS,
    required this.slouchS,
    required this.movingS,
    required this.nocalS,
    required this.episodes,
    required this.alerts,
    required this.acks,
    this.batteryStart,
    this.battery,
  });

  final int upS;
  final double goodS, warnS, slouchS, movingS, nocalS;
  final int episodes, alerts, acks;
  final int? batteryStart, battery;

  static PendantStats? parse(String line) {
    if (!line.startsWith('STATS ')) return null;
    final kv = parseKeyValues(line);
    int? i(String k) => int.tryParse(kv[k] ?? '');
    final up = i('up');
    if (up == null) return null;
    int? pct(String k) => (i(k) ?? -1) < 0 ? null : i(k);
    return PendantStats(
      upS: up,
      goodS: (i('good') ?? 0).toDouble(),
      warnS: (i('warn') ?? 0).toDouble(),
      slouchS: (i('slouch') ?? 0).toDouble(),
      movingS: (i('moving') ?? 0).toDouble(),
      nocalS: (i('nocal') ?? 0).toDouble(),
      episodes: i('episodes') ?? 0,
      alerts: i('alerts') ?? 0,
      acks: i('acks') ?? 0,
      batteryStart: pct('bat0'),
      battery: pct('bat'),
    );
  }
}
