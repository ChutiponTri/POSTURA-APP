import 'dart:math' as math;
import 'dart:typed_data';

import 'imu_sample.dart';

/// Counters the debug screen shows. All cumulative since [SensorParser.reset].
class ParserStats {
  int packets = 0;
  int bytes = 0;
  int samples = 0;

  /// Legacy: reading whose 3-byte `,AZ…` piece never arrived.
  int missingAz = 0;

  /// Legacy: reading whose CRLF was lost (terminated by the next `AX,`).
  int merged = 0;

  /// Binary v1: samples skipped according to the sequence number.
  int seqGaps = 0;

  /// Bytes thrown away (orphan pieces, garbage, oversize buffer).
  int discardedBytes = 0;

  /// Estimated fraction of readings that were damaged or lost, 0..1.
  double get lossRatio {
    final damaged = missingAz + merged + seqGaps;
    final total = samples + seqGaps;
    return total == 0 ? 0 : damaged / total;
  }
}

/// Turns raw TX notifications into [ImuSample]s. Accepts any chunking: the
/// legacy firmware splits one line across 3 notifications and loses ~12 % of
/// them (docs/BLE_PROTOCOL.md, captures 2026-12-25), so nothing here may
/// assume one notification == one reading.
class SensorParser {
  SensorParser({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final ParserStats stats = ParserStats();
  SensorFormat format = SensorFormat.unknown;
  int? battery; // % (binary v1 only)
  bool charging = false;

  // Legacy reassembly: text buffer + the arrival time of each chunk in it.
  final StringBuffer _buf = StringBuffer();
  String _text = '';
  final List<(int offset, int tMicros)> _chunkTimes = [];
  double _lastAzSign = 1; // pendant hangs upright until told otherwise
  int? _lastSeq;

  static const _maxBuffer = 512;
  static final _record = RegExp(
      r'^AX,(-?\d+\.\d+),AY,(-?\d+\.\d+)(?:,(?:AZ?(?:,(.*))?)?)?$',
      dotAll: true);
  static final _fullNumber = RegExp(r'^-?\d+\.\d{2,}$');

  void reset() {
    _buf.clear();
    _text = '';
    _chunkTimes.clear();
    _lastSeq = null;
    format = SensorFormat.unknown;
  }

  /// Feeds one notification. [tMicros] = monotonic arrival time.
  List<ImuSample> feed(Uint8List data, int tMicros) {
    stats.packets++;
    stats.bytes += data.length;
    if (_isBinaryV1(data)) {
      format = SensorFormat.binaryV1;
      return [_parseBinary(data, tMicros)];
    }
    return _feedAscii(data, tMicros);
  }

  // ---------- binary v1 ----------
  static bool _isBinaryV1(Uint8List d) => d.length == 16 && (d[15] & 0x80) != 0;

  ImuSample _parseBinary(Uint8List d, int tMicros) {
    final b = ByteData.sublistView(d);
    final seq = b.getUint16(0, Endian.little);
    if (_lastSeq != null) {
      final gap = (seq - _lastSeq! - 1) & 0xFFFF;
      if (gap > 0 && gap < 1000) stats.seqGaps += gap;
    }
    _lastSeq = seq;
    final bat = d[14];
    battery = bat == 255 ? null : bat.clamp(0, 100);
    charging = (d[15] & 0x01) != 0;
    stats.samples++;
    double mg(int o) => b.getInt16(o, Endian.little) / 1000.0;
    double dps(int o) => b.getInt16(o, Endian.little) / 10.0;
    return ImuSample(
      tMicros: tMicros,
      at: _clock(),
      seq: seq,
      ax: mg(2),
      ay: mg(4),
      az: mg(6),
      gx: dps(8),
      gy: dps(10),
      gz: dps(12),
    );
  }

  // ---------- legacy ASCII ----------
  List<ImuSample> _feedAscii(Uint8List data, int tMicros) {
    _chunkTimes.add((_text.length, tMicros));
    // ASCII only; anything else is replaced so offsets stay 1 byte = 1 char.
    _buf
      ..clear()
      ..write(_text)
      ..write(String.fromCharCodes(
          data.map((c) => (c == 13 || c == 10 || (c >= 32 && c < 127)) ? c : 63)));
    _text = _buf.toString();

    final out = <ImuSample>[];
    var pos = 0;
    while (true) {
      final start = _text.indexOf('AX,', pos);
      if (start < 0) {
        // Keep a possible partial "A"/"AX" at the end; drop the rest.
        final keepFrom = math.max(pos, _text.length - 2);
        stats.discardedBytes += keepFrom - pos;
        pos = keepFrom;
        break;
      }
      stats.discardedBytes += _countJunk(pos, start);
      final crlf = _text.indexOf('\r\n', start + 3);
      final nextAx = _text.indexOf('AX,', start + 3);
      int end;
      var mergedRecord = false;
      if (crlf >= 0 && (nextAx < 0 || crlf < nextAx)) {
        end = crlf;
      } else if (nextAx >= 0) {
        end = nextAx;
        mergedRecord = true;
      } else {
        pos = start; // record not finished yet
        break;
      }
      final s = _parseLegacy(_text.substring(start, end), _timeAt(start));
      if (s != null) {
        out.add(s);
        if (mergedRecord) stats.merged++;
      } else {
        stats.discardedBytes += end - start;
      }
      pos = mergedRecord ? end : end + 2;
    }
    _compact(pos);
    if (out.isNotEmpty) format = SensorFormat.legacyAscii;
    return out;
  }

  int _countJunk(int from, int to) {
    var n = 0;
    for (var i = from; i < to; i++) {
      final c = _text.codeUnitAt(i);
      if (c != 13 && c != 10) n++;
    }
    return n;
  }

  ImuSample? _parseLegacy(String rec, int tMicros) {
    final m = _record.firstMatch(rec);
    if (m == null) return null;
    final ax = double.parse(m[1]!);
    final ay = double.parse(m[2]!);
    final frag = m[3];
    double az;
    var estimated = true;
    if (frag != null && _fullNumber.hasMatch(frag)) {
      az = double.parse(frag); // firmware fixed: real value
      estimated = false;
    } else {
      if (frag == null || frag.isEmpty) {
        // ",AZ" or ",AZ," with no digits (sign lost) – or the piece was lost.
        if (frag == null) stats.missingAz++;
      } else if (frag.startsWith('-')) {
        _lastAzSign = -1;
      } else if (RegExp(r'^\d').hasMatch(frag)) {
        _lastAzSign = 1;
      }
      // Quasi-static: |a| ≈ 1 g ⇒ |az| = √(1 − ax² − ay²).
      az = _lastAzSign * math.sqrt(math.max(0, 1 - ax * ax - ay * ay));
    }
    stats.samples++;
    return ImuSample(
        tMicros: tMicros,
        at: _clock(),
        ax: ax,
        ay: ay,
        az: az,
        azEstimated: estimated);
  }

  /// Arrival time of the chunk containing text offset [offset].
  int _timeAt(int offset) {
    var t = _chunkTimes.first.$2;
    for (final (o, tm) in _chunkTimes) {
      if (o > offset) break;
      t = tm;
    }
    return t;
  }

  void _compact(int pos) {
    if (pos > 0) {
      _text = _text.substring(pos);
      final kept = <(int, int)>[];
      for (var i = 0; i < _chunkTimes.length; i++) {
        final (o, t) = _chunkTimes[i];
        final nextO = i + 1 < _chunkTimes.length ? _chunkTimes[i + 1].$1 : 1 << 30;
        if (nextO > pos) kept.add((math.max(0, o - pos), t));
      }
      _chunkTimes
        ..clear()
        ..addAll(kept);
    }
    if (_text.length > _maxBuffer) {
      stats.discardedBytes += _text.length;
      _text = '';
      _chunkTimes.clear();
    }
    if (_text.isEmpty) _chunkTimes.clear();
  }
}
