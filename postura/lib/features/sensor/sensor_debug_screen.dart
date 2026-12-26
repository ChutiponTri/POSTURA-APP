import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/page_body.dart';
import 'csv_recorder.dart';
import 'data/imu_sample.dart';
import 'sensor_card.dart';
import 'sensor_controller.dart';

/// Live sensor view: rate/loss, current values, 30 s chart, raw packets, CSV.
class SensorDebugScreen extends ConsumerStatefulWidget {
  const SensorDebugScreen({super.key});

  @override
  ConsumerState<SensorDebugScreen> createState() => _SensorDebugScreenState();
}

class _SensorDebugScreenState extends ConsumerState<SensorDebugScreen> {
  final _rawTail = ListQueue<(int, Uint8List)>();
  StreamSubscription<(int, Uint8List)>? _rawSub;
  StreamSubscription<ImuSample>? _sampleSub;
  CsvRecorder? _rec;
  String? _lastSaved;

  SensorController get _ctl => ref.read(sensorControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    _rawSub = _ctl.rawPackets.listen((p) {
      _rawTail.addFirst(p);
      while (_rawTail.length > 12) {
        _rawTail.removeLast();
      }
      _rec?.addPacket(p.$1, p.$2);
    });
  }

  @override
  void dispose() {
    _rawSub?.cancel();
    _sampleSub?.cancel();
    _rec?.stop();
    super.dispose();
  }

  Future<void> _toggleRecording() async {
    if (_rec != null) {
      final r = _rec!;
      setState(() => _rec = null);
      await _sampleSub?.cancel();
      await r.stop();
      setState(() => _lastSaved =
          '${r.sampleCount} samples, ${r.packetCount} packets → ${r.samplesFile.path}');
      return;
    }
    try {
      final r = await CsvRecorder.start();
      _sampleSub = _ctl.samples.listen(r.addSample);
      setState(() {
        _rec = r;
        _lastSaved = null;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Could not start recording: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(sensorControllerProvider);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final (label, color) = sensorStatusLabel(s, scheme);
    final last = s.last;
    final st = _ctl.parser.stats;
    String g(double? v) => v == null ? '—' : '${v >= 0 ? '+' : ''}${v.toStringAsFixed(3)} g';

    final header = Row(children: [
      IconButton(
        tooltip: 'Back',
        icon: const Icon(Icons.arrow_back),
        onPressed: () => context.go('/settings'),
      ),
      const SizedBox(width: 4),
      Expanded(
        child: Text('Live sensor data',
            overflow: TextOverflow.ellipsis,
            style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
      ),
    ]);

    final status = AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.circle, size: 10, color: color),
          const SizedBox(width: 8),
          Expanded(
              child: Text('${s.deviceName ?? 'No device'} · $label',
                  overflow: TextOverflow.ellipsis, style: text.titleMedium)),
        ]),
        const SizedBox(height: 16),
        Wrap(spacing: 24, runSpacing: 12, children: [
          _Stat('Rate', '${s.rateHz.toStringAsFixed(2)} Hz'),
          _Stat('Damaged/lost', '${(s.lossRatio * 100).toStringAsFixed(1)} %'),
          _Stat('Packets', '${s.packets}'),
          _Stat('Samples', '${st.samples}'),
          _Stat('AZ missing', '${st.missingAz}'),
          _Stat('Merged', '${st.merged}'),
          _Stat('Format', s.format.name),
        ]),
      ]),
    );

    final values = AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Caption('Current reading'),
        const SizedBox(height: 12),
        Wrap(spacing: 24, runSpacing: 12, children: [
          _Stat('AX', g(last?.ax), color: scheme.primary),
          _Stat('AY', g(last?.ay), color: scheme.tertiary),
          _Stat('AZ${last?.azEstimated == true ? ' (est.)' : ''}', g(last?.az),
              color: scheme.secondary),
          _Stat('|a|', g(last?.magnitude)),
          _Stat('Tilt from Z',
              last == null ? '—' : '${last.tiltFromZ.toStringAsFixed(1)}°'),
          if (last?.hasGyro == true)
            _Stat('Gyro °/s',
                '${last!.gx!.toStringAsFixed(1)}, ${last.gy!.toStringAsFixed(1)}, ${last.gz!.toStringAsFixed(1)}'),
        ]),
        if (last?.azEstimated == true) ...[
          const SizedBox(height: 8),
          Text('Firmware truncates AZ; value rebuilt from AX/AY (assumes ~1 g, still).',
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
        ],
      ]),
    );

    final chart = AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(child: Caption('Last 30 s')),
          _Legend('AX', scheme.primary),
          _Legend('AY', scheme.tertiary),
          _Legend('AZ', scheme.secondary),
        ]),
        const SizedBox(height: 12),
        SizedBox(
          height: 180,
          child: CustomPaint(
            size: Size.infinite,
            painter: _AccelChart(
              samples: _ctl.history.toList(growable: false),
              nowMicros: _ctl.nowMicros,
              colors: [scheme.primary, scheme.tertiary, scheme.secondary],
              grid: scheme.outlineVariant,
              label: text.labelSmall!.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
        ),
      ]),
    );

    final record = AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.fiber_manual_record,
              color: _rec != null ? scheme.error : scheme.outline),
          const SizedBox(width: 8),
          Expanded(
              child: Text(
                  _rec == null
                      ? 'CSV recording'
                      : 'Recording… ${_rec!.sampleCount} samples',
                  style: text.titleMedium)),
          FilledButton.tonal(
            onPressed: s.streaming || _rec != null ? _toggleRecording : null,
            child: Text(_rec == null ? 'Start' : 'Stop'),
          ),
        ]),
        if (_lastSaved != null) ...[
          const SizedBox(height: 8),
          SelectableText(_lastSaved!, style: text.bodySmall),
        ],
        const SizedBox(height: 4),
        Text('Saves samples + raw packets to the app documents folder (stays on this device).',
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
      ]),
    );

    final raw = AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Caption('Raw notifications (newest first)'),
        const SizedBox(height: 8),
        if (_rawTail.isEmpty)
          Text('—', style: text.bodyMedium)
        else
          for (final (t, d) in _rawTail)
            Text(
              '${(t / 1000).toStringAsFixed(0).padLeft(7)} ms  ${d.length.toString().padLeft(2)} B  '
              '${String.fromCharCodes(d.map((c) => c >= 32 && c < 127 ? c : 0xB7))}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.bodySmall?.copyWith(fontFamily: 'monospace'),
            ),
      ]),
    );

    return PageBody(children: [
      header,
      const SizedBox(height: 12),
      ResponsiveGrid(maxColumns: 2, children: [status, values]),
      const SizedBox(height: 16),
      chart,
      const SizedBox(height: 16),
      ResponsiveGrid(maxColumns: 2, children: [record, raw]),
    ]);
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, {this.color});
  final String label, value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Caption(label),
      const SizedBox(height: 2),
      Text(value,
          style: text.titleMedium?.copyWith(
              color: color, fontFeatures: const [FontFeature.tabularFigures()])),
    ]);
  }
}

class _Legend extends StatelessWidget {
  const _Legend(this.label, this.color);
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 12),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 12, height: 3, color: color),
          const SizedBox(width: 4),
          Text(label, style: Theme.of(context).textTheme.labelSmall),
        ]),
      );
}

/// Simple 3-line chart, fixed ±1.5 g scale, 30 s window ending now.
class _AccelChart extends CustomPainter {
  _AccelChart({
    required this.samples,
    required this.nowMicros,
    required this.colors,
    required this.grid,
    required this.label,
  });

  final List<ImuSample> samples;
  final int nowMicros;
  final List<Color> colors;
  final Color grid;
  final TextStyle label;
  static const _range = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    double y(double g) => size.height / 2 - g / _range * size.height / 2;
    for (final g in [-1.0, 0.0, 1.0]) {
      canvas.drawLine(Offset(0, y(g)), Offset(size.width, y(g)), gridPaint);
      (TextPainter(
              text: TextSpan(text: '${g.toStringAsFixed(0)} g', style: label),
              textDirection: TextDirection.ltr)
            ..layout())
          .paint(canvas, Offset(2, y(g) - 14));
    }
    if (samples.length < 2) return;
    final window = SensorController.historyWindow.inMicroseconds;
    double x(int t) => size.width * (1 - (nowMicros - t) / window);
    final getters = <double Function(ImuSample)>[(s) => s.ax, (s) => s.ay, (s) => s.az];
    for (var i = 0; i < 3; i++) {
      final path = Path();
      for (var k = 0; k < samples.length; k++) {
        final s = samples[k];
        final p = Offset(x(s.tMicros), y(getters[i](s).clamp(-_range, _range)));
        k == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(
          path,
          Paint()
            ..color = colors[i]
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
    }
  }

  @override
  bool shouldRepaint(_AccelChart old) => true;
}
