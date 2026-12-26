import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'data/imu_sample.dart';

/// Writes parsed samples and raw notifications to two CSV files in
/// `<app documents>/postura_recordings/`. Local debugging aid only — raw IMU
/// never leaves the device (CLAUDE.md rule).
class CsvRecorder {
  CsvRecorder._(this.samplesFile, this._samplesSink, this.rawFile, this._rawSink);

  final File samplesFile;
  final File rawFile;
  final IOSink _samplesSink;
  final IOSink _rawSink;
  int sampleCount = 0;
  int packetCount = 0;

  static Future<Directory> directory() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}${Platform.pathSeparator}postura_recordings');
    await dir.create(recursive: true);
    return dir;
  }

  static Future<CsvRecorder> start({Directory? dir}) async {
    dir ??= await directory();
    final stamp = DateTime.now()
        .toIso8601String()
        .replaceAll(RegExp(r'[:.]'), '-')
        .substring(0, 19);
    final sep = Platform.pathSeparator;
    final samples = File('${dir.path}${sep}rec_${stamp}_samples.csv');
    final raw = File('${dir.path}${sep}rec_${stamp}_raw.csv');
    final s = samples.openWrite()
      ..writeln('wall_time,t_ms,ax_g,ay_g,az_g,az_estimated,gx_dps,gy_dps,gz_dps,seq');
    final r = raw.openWrite()..writeln('t_ms,len,hex,ascii');
    return CsvRecorder._(samples, s, raw, r);
  }

  void addSample(ImuSample x) {
    sampleCount++;
    String n(double? v) => v == null ? '' : v.toStringAsFixed(4);
    _samplesSink.writeln([
      x.at.toIso8601String(),
      (x.tMicros / 1000).toStringAsFixed(1),
      n(x.ax),
      n(x.ay),
      n(x.az),
      x.azEstimated ? 1 : 0,
      n(x.gx),
      n(x.gy),
      n(x.gz),
      x.seq ?? '',
    ].join(','));
  }

  void addPacket(int tMicros, Uint8List data) {
    packetCount++;
    final hex = data.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    final ascii = String.fromCharCodes(
        data.map((c) => c >= 32 && c < 127 && c != 44 && c != 34 ? c : 46));
    _rawSink.writeln('${(tMicros / 1000).toStringAsFixed(1)},${data.length},$hex,"$ascii"');
  }

  Future<void> stop() async {
    await _samplesSink.flush();
    await _rawSink.flush();
    await _samplesSink.close();
    await _rawSink.close();
  }
}
