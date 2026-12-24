import 'package:flutter/material.dart';

import '../../core/layout/breakpoints.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/page_body.dart';
import '../../core/widgets/ring_gauge.dart';

// Placeholder values until the posture engine + local DB exist (phases 2-3).
const _demoDeviation = 2.0;
const _demoScore = 84;
const _demoGoal = 85;
const _demoWeeklyAvg = 79;
const _demoSlouches = 12;
const _demoAligned = '5h 42m';
const _demoAlignedPct = 78;

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final wide = context.windowSize != WindowSize.compact;
    final status = const _LiveStatus();
    final cards = const _DashboardCards();

    return PageBody(
      children: [
        if (wide)
          // Landscape / iPad: live ring on the left, cards on the right.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 5, child: status),
              const SizedBox(width: 24),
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

class _LiveStatus extends StatelessWidget {
  const _LiveStatus();

  @override
  Widget build(BuildContext context) {
    final pc = context.postureColors;
    final text = Theme.of(context).textTheme;
    return LayoutBuilder(builder: (context, c) {
      final size = (c.maxWidth * 0.8).clamp(200.0, 340.0);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: RingGauge(
            size: size,
            stroke: size / 28,
            value: 0.9,
            color: pc.good,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.accessibility_new, color: pc.good, size: size / 7),
                const SizedBox(height: 8),
                Text('GOOD',
                    style: text.displaySmall?.copyWith(
                        color: pc.good, fontWeight: FontWeight.w800)),
                Text(
                  '+${_demoDeviation.toStringAsFixed(0)}° FROM NEUTRAL',
                  style: text.labelLarge?.copyWith(letterSpacing: 1.5),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }
}

class _DashboardCards extends StatelessWidget {
  const _DashboardCards();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pc = context.postureColors;
    final text = Theme.of(context).textTheme;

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
                      Text('Daily Progress',
                          style: text.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700)),
                      Text('Goal: $_demoGoal+', style: text.labelLarge),
                    ],
                  ),
                ),
                Icon(Icons.info_outline, color: scheme.onSurfaceVariant),
              ]),
              const SizedBox(height: 16),
              Center(
                child: RingGauge(
                  size: 150,
                  stroke: 9,
                  value: _demoScore / 100,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('$_demoScore',
                        style: text.displayMedium?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w800)),
                    const Caption('Score'),
                  ]),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(children: [
                  Expanded(child: Text('Weekly Average', style: text.bodyLarge)),
                  Text('$_demoWeeklyAvg%',
                      style: text.titleMedium?.copyWith(
                          color: scheme.primary, fontWeight: FontWeight.w700)),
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
              value: '$_demoSlouches',
              label: 'Slouching Count',
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: _StatTile(
              icon: Icons.timer_outlined,
              iconColor: scheme.primary,
              value: _demoAligned,
              label: 'Alignment ($_demoAlignedPct%)',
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
                    Text('Coach Insight',
                        style: text.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Text(
                      'Your posture drops between 2 PM and 4 PM. '
                      'Try a 2-minute "Desk Reset" stretch.',
                      style: text.bodyLarge,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: () {},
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
            child: Text(value,
                style:
                    text.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
          ),
          Text(label,
              style: text.labelLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}
