import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/page_body.dart';
import '../sensor/data/pendant_protocol.dart';
import '../sensor/sensor_controller.dart';

/// Settings → Posture alerts: thresholds, grace period and vibration pattern that the pendant
/// uses on its own (SRS edge autonomy). Edits are local until "Save to pendant" (BLE `CFG …`).
class AlertSettingsScreen extends ConsumerStatefulWidget {
  const AlertSettingsScreen({super.key});

  @override
  ConsumerState<AlertSettingsScreen> createState() => _AlertSettingsScreenState();
}

class _AlertSettingsScreenState extends ConsumerState<AlertSettingsScreen> {
  Map<String, int>? _draft; // null = follow the pendant
  bool _busy = false;
  bool _showAdvanced = false;

  SensorController get _ctl => ref.read(sensorControllerProvider.notifier);

  Map<String, int> _values(SensorState s) =>
      _draft ?? s.pendantCfg ?? PendantCfg.defaults;

  bool _dirty(SensorState s) {
    final d = _draft, p = s.pendantCfg;
    if (d == null || p == null) return false;
    return d.entries.any((e) => p[e.key] != e.value);
  }

  void _edit(SensorState s, Map<String, int> changes) {
    setState(() => _draft = {..._values(s), ...changes});
  }

  Future<void> _run(Future<String?> Function() action, String okText) async {
    setState(() => _busy = true);
    final err = await action();
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err ?? okText)));
  }

  Future<void> _save(SensorState s) => _run(() async {
        final err = await _ctl.applyConfig(_draft ?? const {});
        if (err == null && mounted) setState(() => _draft = null);
        return err;
      }, 'Saved to pendant');

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(sensorControllerProvider);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final v = _values(s);
    final can = s.configurable && !_busy;
    final preset = PendantCfg.presetOf(v);
    final error = PendantCfg.validate(v);

    final header = Row(children: [
      IconButton(
        tooltip: 'Back',
        icon: const Icon(Icons.arrow_back),
        onPressed: () => context.go('/settings'),
      ),
      const SizedBox(width: 4),
      Expanded(
        child: Text('Posture alerts',
            overflow: TextOverflow.ellipsis,
            style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
      ),
    ]);

    final status = AppCard(child: _LiveStatus(state: s));

    final calibration = AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Caption('Calibration'),
        const SizedBox(height: 8),
        Text(
          '1. Sit or stand straight, hold still, tap “Set neutral”.\n'
          '2. Optional: lean forward like a slouch (~20–30°), hold, tap “Set forward”. '
          'This lets the pendant tell forward slouch from side lean.',
          style: text.bodyMedium,
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 12, runSpacing: 8, children: [
          FilledButton.icon(
            icon: const Icon(Icons.accessibility_new),
            label: const Text('Set neutral'),
            onPressed: can ? () => _run(() => _ctl.calibrate(), 'Neutral posture saved') : null,
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.arrow_downward),
            label: const Text('Set forward'),
            onPressed: can && s.calibrated == true
                ? () => _run(() => _ctl.calibrate(forward: true), 'Forward direction saved')
                : null,
          ),
        ]),
      ]),
    );

    Widget slider(String key) => _ParamSlider(
          param: PendantCfg.param(key),
          value: v[key] ?? PendantCfg.param(key).def,
          enabled: can,
          onChanged: (x) => _edit(s, {key: x}),
        );

    final thresholds = AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(child: Caption('Sensitivity')),
          Switch(
            value: v['en'] == 1,
            onChanged: can ? (on) => _edit(s, {'en': on ? 1 : 0}) : null,
          ),
        ]),
        Text(v['en'] == 1 ? 'Vibration alerts on' : 'Vibration alerts off (still tracked)',
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<String>(
            emptySelectionAllowed: true,
            showSelectedIcon: false,
            segments: [
              for (final p in PendantCfg.presets.keys) ButtonSegment(value: p, label: Text(p)),
            ],
            selected: {?preset},
            onSelectionChanged: can && v['en'] == 1
                ? (sel) {
                    if (sel.isNotEmpty) _edit(s, PendantCfg.presets[sel.first]!);
                  }
                : null,
          ),
        ),
        const SizedBox(height: 4),
        Text(preset == null ? 'Custom' : '$preset preset',
            style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant)),
        const SizedBox(height: 8),
        for (final k in ['warn', 'slouch', 'grace', 'repeat', 'maxrep', 'side']) slider(k),
      ]),
    );

    final vibration = AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Caption('Vibration pattern'),
        const SizedBox(height: 8),
        for (final k in ['pulses', 'on', 'pwr']) slider(k),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          icon: const Icon(Icons.vibration),
          label: const Text('Test vibration'),
          onPressed: can ? () => _run(_ctl.testBuzz, 'Buzzing with the saved pattern') : null,
        ),
        Text('Test uses the pattern saved on the pendant — save first.',
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
      ]),
    );

    final advanced = AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(
          onTap: () => setState(() => _showAdvanced = !_showAdvanced),
          child: Row(children: [
            const Expanded(child: Caption('Advanced (movement & filtering)')),
            Icon(_showAdvanced ? Icons.expand_less : Icons.expand_more),
          ]),
        ),
        if (_showAdvanced) ...[
          const SizedBox(height: 8),
          for (final p in PendantCfg.params.where((p) => p.advanced)) slider(p.key),
          TextButton.icon(
            icon: const Icon(Icons.restart_alt),
            label: const Text('Reset pendant to defaults'),
            onPressed: can ? () => _run(() async {
                  final err = await _ctl.resetConfig();
                  if (err == null && mounted) setState(() => _draft = null);
                  return err;
                }, 'Defaults restored') : null,
          ),
        ],
      ]),
    );

    final dirty = _dirty(s);
    final actions = Wrap(
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        Text(
          error ??
              (!s.configurable
                  ? 'Connect a pendant with firmware 0.3+ to change these.'
                  : dirty
                      ? 'Unsaved changes'
                      : 'Pendant is up to date${s.firmware == null ? '' : ' · fw ${s.firmware}'}'),
          style: text.bodyMedium?.copyWith(color: error != null ? scheme.error : scheme.onSurfaceVariant),
        ),
        if (dirty)
          TextButton(onPressed: _busy ? null : () => setState(() => _draft = null), child: const Text('Discard')),
        FilledButton(
          onPressed: can && dirty && error == null ? () => _save(s) : null,
          child: const Text('Save to pendant'),
        ),
      ],
    );

    return PageBody(children: [
      header,
      const SizedBox(height: 8),
      ResponsiveGrid(maxColumns: 2, children: [status, calibration]),
      const SizedBox(height: 16),
      ResponsiveGrid(maxColumns: 2, children: [thresholds, Column(children: [vibration, const SizedBox(height: 16), advanced])]),
      const SizedBox(height: 16),
      actions,
    ]);
  }
}

/// Live pendant state: posture, angle, grace countdown.
class _LiveStatus extends StatelessWidget {
  const _LiveStatus({required this.state});
  final SensorState state;

  @override
  Widget build(BuildContext context) {
    final pc = context.postureColors;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final p = state.posture;
    final (label, color) = switch (p?.state) {
      null => (state.streaming ? 'No live posture (old firmware)' : 'Pendant not connected', scheme.outline),
      PendantPosture.noCal => ('Not calibrated', scheme.tertiary),
      PendantPosture.good => ('Good posture', pc.good),
      PendantPosture.warn => ('Warning', pc.warning),
      PendantPosture.slouch => ('Slouching', pc.bad),
      PendantPosture.moving => ('Moving', scheme.secondary),
      PendantPosture.unknown => ('Unknown', scheme.outline),
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Caption('Live (computed on the pendant)'),
      const SizedBox(height: 8),
      Row(children: [
        Icon(Icons.circle, size: 12, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(label,
              overflow: TextOverflow.ellipsis,
              style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: color)),
        ),
      ]),
      const SizedBox(height: 12),
      Wrap(spacing: 24, runSpacing: 8, children: [
        _Stat(p?.forwardCalibrated == true ? 'Forward' : 'Tilt',
            p == null ? '—' : '${p.pitch.toStringAsFixed(1)}°'),
        if (p?.forwardCalibrated == true) _Stat('Side', '${p!.roll.toStringAsFixed(1)}°'),
        _Stat('Buzz in', p?.graceLeft == null ? '—' : '${p!.graceLeft} s'),
        _Stat('Buzzes', p == null ? '—' : '${p.alerts}'),
        if (p?.snoozed == true) const _Stat('Snoozed', 'yes'),
      ]),
    ]);
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label, value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Caption(label),
      Text(value, style: text.titleMedium),
    ]);
  }
}

/// Slider over a parameter's range; long ranges use "nice" stops instead of every integer.
class _ParamSlider extends StatelessWidget {
  const _ParamSlider({
    required this.param,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final CfgParam param;
  final int value;
  final bool enabled;
  final ValueChanged<int> onChanged;

  static const _nice = [
    0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 12, 15, 20, 25, 30, 40, 45, 50, 60, 75, 90, 100, 120, 150, 180,
    200, 240, 250, 300, 400, 450, 500, 600, 750, 800, 1000, 1200, 1500, 2000, 2500, 3000, 4000, 5000,
  ];

  List<int> get _stops {
    final span = param.max - param.min;
    final List<int> base;
    if (span ~/ param.step <= 40) {
      base = [for (var x = param.min; x <= param.max; x += param.step) x];
    } else {
      base = _nice.where((x) => x >= param.min && x <= param.max && x % param.step == 0).toList();
      if (base.first != param.min) base.insert(0, param.min);
      if (base.last != param.max) base.add(param.max);
    }
    if (!base.contains(value)) {
      base
        ..add(value)
        ..sort();
    }
    return base;
  }

  String _fmt(int x) {
    if (param.key == 'side' && x == 0) return 'off';
    if (param.key == 'repeat' && x == 0) return 'once';
    if (param.unit == 's' && x >= 60) return x % 60 == 0 ? '${x ~/ 60} min' : '${x ~/ 60} min ${x % 60} s';
    return '$x${param.unit == '°' ? '°' : param.unit.isEmpty ? '' : ' ${param.unit}'}';
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final stops = _stops;
    final i = stops.indexOf(value);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(param.label, style: text.titleSmall, overflow: TextOverflow.ellipsis)),
          Text(_fmt(value), style: text.titleSmall),
        ]),
        if (param.help.isNotEmpty)
          Text(param.help,
              style: text.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        Slider(
          value: i.toDouble(),
          max: (stops.length - 1).toDouble(),
          divisions: stops.length - 1,
          label: _fmt(value),
          onChanged: enabled ? (x) => onChanged(stops[x.round()]) : null,
        ),
      ]),
    );
  }
}
