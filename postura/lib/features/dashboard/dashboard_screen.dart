import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/layout/breakpoints.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/page_body.dart';
import '../../core/widgets/ring_gauge.dart';
import '../history/history_math.dart';
import '../history/history_providers.dart';
import '../sensor/data/pendant_protocol.dart';
import '../sensor/sensor_controller.dart';

/// Live posture from the pendant + today's history (docs/HISTORY.md).
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wide = context.windowSize != WindowSize.compact;
    const status = _LiveStatus();
    const cards = _DashboardCards();

    return PageBody(
      children: [
        const _SmartWarningBanner(),
        if (wide)
          // Landscape / iPad: live ring on the left, cards on the right.
          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 5, child: status),
              SizedBox(width: 24),
              Expanded(flex: 6, child: cards),
            ],
          )
        else ...[
          status,
          const SizedBox(height: 24),
          cards,
        ],
      ],
    );
  }
}

/// SRS "smart warning": heads-up during an hour of the day when the user usually slouches.
class _SmartWarningBanner extends ConsumerWidget {
  const _SmartWarningBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(smartWarningsProvider);
    final view = ref.watch(recentViewProvider).value;
    if (!on || view == null || !view.inRiskHour) return const SizedBox.shrink();
    final pc = context.postureColors;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: AppCard(
        accent: pc.warning,
        child: Row(children: [
          Icon(Icons.schedule, color: pc.warning),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Heads-up: you usually slouch around ${formatHour(view.now.hour)}. '
              'Sit tall and take a short break.',
              style: text.bodyLarge,
            ),
          ),
        ]),
      ),
    );
  }
}

class _LiveStatus extends ConsumerWidget {
  const _LiveStatus();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sensorControllerProvider);
    final ctl = ref.read(sensorControllerProvider.notifier);
    final pc = context.postureColors;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final p = s.posture;
    final slouchLimit = (s.pendantCfg?['slouch'] ?? 20).toDouble();

    final (String label, String detail, Color color, IconData icon, double value) = switch (s.status) {
      _ when !s.streaming => (
          s.status == SensorStatus.connecting || s.status == SensorStatus.reconnecting ? 'CONNECTING' : 'NO DEVICE',
          'CONNECT YOUR PENDANT',
          scheme.outline,
          Icons.bluetooth_searching,
          0.0,
        ),
      _ when p == null => ('CONNECTED', 'UPDATE PENDANT FIRMWARE', scheme.primary, Icons.sensors, 1.0),
      _ => switch (p.state) {
          PendantPosture.noCal => ('CALIBRATE', 'SIT STRAIGHT, THEN SET NEUTRAL', scheme.tertiary, Icons.tune, 0.0),
          PendantPosture.moving => ('MOVING', 'TIMER PAUSED', scheme.secondary, Icons.directions_walk, 1.0),
          PendantPosture.slouch => ('SLOUCH', _deg(p.pitch), pc.bad, Icons.airline_seat_recline_extra, 0.0),
          PendantPosture.warn => ('WARNING', _deg(p.pitch), pc.warning, Icons.accessibility, 0.0),
          _ => ('GOOD', _deg(p.pitch), pc.good, Icons.accessibility_new, 0.0),
        },
    };
    // ring = how upright: full at neutral, empty at 1.5 × the slouch angle
    final ring = p != null && s.streaming && value == 0 && p.state != PendantPosture.noCal
        ? (1 - p.pitch.abs() / (slouchLimit * 1.5)).clamp(0.05, 1.0)
        : value;

    return LayoutBuilder(builder: (context, c) {
      final size = (c.maxWidth * 0.8).clamp(200.0, 340.0);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(children: [
          Center(
            child: RingGauge(
              size: size,
              stroke: size / 28,
              value: ring,
              color: color,
              child: Padding(
                padding: EdgeInsets.all(size / 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, color: color, size: size / 7),
                    const SizedBox(height: 8),
                    FittedBox(
                      child: Text(label,
                          style: text.displaySmall?.copyWith(color: color, fontWeight: FontWeight.w800)),
                    ),
                    Text(detail,
                        textAlign: TextAlign.center,
                        style: text.labelLarge?.copyWith(letterSpacing: 1.2)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (!s.streaming)
            FilledButton.tonalIcon(
              onPressed: () => context.go('/settings'),
              icon: const Icon(Icons.bluetooth),
              label: const Text('Connect pendant'),
            )
          else if (p?.state == PendantPosture.noCal)
            FilledButton.icon(
              onPressed: s.configurable ? () => _run(context, ctl.calibrate()) : null,
              icon: const Icon(Icons.my_location),
              label: const Text('Set neutral now'),
            )
          else if (p != null)
            _AlertControls(frame: p),
        ]),
      );
    });
  }

  static String _deg(double d) => '${d >= 0 ? '+' : ''}${d.toStringAsFixed(0)}° FROM NEUTRAL';
}

/// SRS "warning feedback": the user can dismiss the current alert or snooze alerts from the app;
/// sitting up dismisses it automatically on the pendant.
class _AlertControls extends ConsumerWidget {
  const _AlertControls({required this.frame});
  final PostureFrame frame;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctl = ref.read(sensorControllerProvider.notifier);
    final text = Theme.of(context).textTheme;
    final pc = context.postureColors;
    if (frame.snoozed) {
      return Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [
          Text('Alerts snoozed', style: text.titleMedium),
          OutlinedButton(onPressed: () => _run(context, ctl.snooze(0)), child: const Text('Resume alerts')),
        ],
      );
    }
    if (frame.state != PendantPosture.slouch) {
      return Text(
        frame.alertsEnabled ? 'Vibration alerts on' : 'Vibration alerts off',
        style: text.labelLarge,
      );
    }
    final pending = frame.graceLeft;
    return Column(children: [
      Text(
        frame.alerts > 0
            ? 'Buzzed ${frame.alerts}× — sit up to stop'
            : pending != null
                ? 'Buzz in $pending s'
                : 'Slouching',
        style: text.titleMedium?.copyWith(color: pc.bad, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 8, children: [
        FilledButton.tonal(onPressed: () => _run(context, ctl.dismissAlert()), child: const Text('Dismiss')),
        OutlinedButton(onPressed: () => _run(context, ctl.snooze(30)), child: const Text('Snooze 30 min')),
      ]),
    ]);
  }
}

Future<void> _run(BuildContext context, Future<String?> action) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final err = await action;
  if (err != null) messenger?.showSnackBar(SnackBar(content: Text(err)));
}

class _DashboardCards extends ConsumerWidget {
  const _DashboardCards();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final pc = context.postureColors;
    final text = Theme.of(context).textTheme;
    final view = ref.watch(recentViewProvider).value;
    final today = view?.today;
    final score = today?.score;
    final weekly = view?.weeklyAverage;
    final lastWeek = view?.lastWeekAverage;
    final t = today?.totals;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Daily Progress', style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                      Text('Goal: $kScoreGoal+', style: text.labelLarge),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'How the score works',
                  onPressed: () => showDialog<void>(
                    context: context,
                    // Pop with the dialog's own context: the dashboard's context belongs to the
                    // tab's nested navigator, the dialog lives on the root one.
                    builder: (dialogContext) => AlertDialog(
                      title: const Text('Posture score'),
                      content: const Text(
                        'Share of the time your posture was upright today: good posture counts fully, '
                        'warning counts half, slouching counts zero. Time spent moving or before '
                        'calibration is not counted. Goal: $kScoreGoal.',
                      ),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('OK')),
                      ],
                    ),
                  ),
                  icon: Icon(Icons.info_outline, color: scheme.onSurfaceVariant),
                ),
              ]),
              const SizedBox(height: 16),
              Center(
                child: RingGauge(
                  size: 150,
                  stroke: 9,
                  value: (score ?? 0) / 100,
                  color: score == null ? scheme.outline : (score >= kScoreGoal ? pc.good : scheme.primary),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(score?.toString() ?? '—',
                        style: text.displayMedium?.copyWith(color: scheme.primary, fontWeight: FontWeight.w800)),
                    Caption(score == null ? 'No data yet' : 'Score'),
                  ]),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(children: [
                  Expanded(child: Text('Weekly Average', style: text.bodyLarge)),
                  if (weekly != null && lastWeek != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text('${weekly - lastWeek >= 0 ? '+' : ''}${weekly - lastWeek} vs last week',
                          style: text.labelMedium),
                    ),
                  Text(weekly == null ? '—' : '$weekly',
                      style: text.titleMedium?.copyWith(color: scheme.primary, fontWeight: FontWeight.w700)),
                ]),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: _StatTile(
              icon: Icons.warning_amber_rounded,
              iconColor: pc.bad,
              value: '${today?.episodes ?? 0}',
              label: 'Slouching Count',
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: _StatTile(
              icon: Icons.timer_outlined,
              iconColor: scheme.primary,
              value: formatDuration(t?.goodS ?? 0),
              label: 'Alignment (${((t?.alignedShare ?? 0) * 100).round()}%)',
            ),
          ),
        ]),
        const SizedBox(height: 16),
        AppCard(
          accent: scheme.primary,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.psychology_outlined, color: scheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Coach Insight', style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Text(view?.coach.headline ?? 'Loading…', style: text.bodyLarge),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Open coach',
                onPressed: () => context.go('/coach'),
                icon: const Icon(Icons.play_arrow_rounded),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor),
          ),
          const SizedBox(height: 28),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
          ),
          Text(label, style: text.labelLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}
