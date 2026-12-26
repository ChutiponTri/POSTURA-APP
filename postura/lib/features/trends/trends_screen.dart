import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/page_body.dart';

enum TrendRange { day, week, month }

// Placeholder hourly scores 8 AM..10 PM (phase 3 replaces with local DB data).
const _demoHourly = [
  62, 66, 70, 74, 80, 76, 70, 52, 30, 26, 22, 28, 24, 34, 40, 46, 64, 68, 72, 76
];
const _spikeStart = 8, _spikeEnd = 15; // indices flagged as slouch spike

class TrendsScreen extends StatefulWidget {
  const TrendsScreen({super.key});

  @override
  State<TrendsScreen> createState() => _TrendsScreenState();
}

class _TrendsScreenState extends State<TrendsScreen> {
  TrendRange _range = TrendRange.day;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final pc = context.postureColors;

    return PageBody(
      title: 'Posture Trends',
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: SegmentedButton<TrendRange>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: TrendRange.day, label: Text('Day')),
              ButtonSegment(value: TrendRange.week, label: Text('Week')),
              ButtonSegment(value: TrendRange.month, label: Text('Month')),
            ],
            selected: {_range},
            onSelectionChanged: (s) => setState(() => _range = s.first),
          ),
        ),
        const SizedBox(height: 16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Performance Hourly',
                      style: text.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  Chip(
                    avatar: Icon(Icons.circle, size: 10, color: pc.bad),
                    label: const Text('SLOUCH SPIKE DETECTED'),
                    labelStyle: text.labelSmall
                        ?.copyWith(color: pc.bad, fontWeight: FontWeight.w700),
                    side: BorderSide(color: pc.bad.withValues(alpha: 0.5)),
                    backgroundColor: pc.bad.withValues(alpha: 0.12),
                  ),
                ],
              ),
              Text('Continuous monitoring enabled', style: text.labelLarge),
              const SizedBox(height: 16),
              SizedBox(
                height: 220,
                child: _BarChart(
                  values: _demoHourly,
                  highlightFrom: _spikeStart,
                  highlightTo: _spikeEnd,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final l in ['9 AM', '12 PM', '3 PM', '6 PM', '9 PM'])
                    Text(l, style: text.labelMedium),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ResponsiveGrid(
          maxColumns: 2,
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Caption('Weekly Average'),
                  const SizedBox(height: 8),
                  Text('79%',
                      style: text.displayMedium?.copyWith(
                          color: scheme.primary, fontWeight: FontWeight.w800)),
                  Row(children: [
                    Icon(Icons.trending_up, color: scheme.primary),
                    const SizedBox(width: 6),
                    Text('+4% vs last week',
                        style: text.titleSmall?.copyWith(color: scheme.primary)),
                  ]),
                ],
              ),
            ),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Caption('Most Frequent Factor'),
                  const SizedBox(height: 12),
                  Chip(
                    avatar: Icon(Icons.desktop_windows_outlined,
                        color: scheme.primary),
                    label: const Text('Desk Working'),
                  ),
                  const SizedBox(height: 8),
                  Text('Late Afternoon Fatigue', style: text.titleMedium),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Row(children: [
          Expanded(
            child: Text('Session Log',
                style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
          ),
          TextButton(onPressed: () {}, child: const Text('View All')),
        ]),
        const SizedBox(height: 8),
        ResponsiveGrid(
          maxColumns: 2,
          children: [
            _SessionTile(Icons.light_mode_outlined, 'Morning Work Session',
                '3h 15m', 88, pc.good),
            _SessionTile(Icons.coffee_outlined, 'Post-Lunch Focus', '1h 45m',
                64, pc.bad),
            _SessionTile(Icons.fitness_center, 'Evening Mobility', '45m', 92,
                pc.good),
          ],
        ),
      ],
    );
  }
}

class _BarChart extends StatelessWidget {
  const _BarChart({
    required this.values,
    required this.highlightFrom,
    required this.highlightTo,
  });

  final List<int> values;
  final int highlightFrom;
  final int highlightTo;

  @override
  Widget build(BuildContext context) {
    final pc = context.postureColors;
    final normal = pc.good.withValues(alpha: 0.35);
    return LayoutBuilder(builder: (context, c) {
      final gap = c.maxWidth / values.length * 0.25;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: gap / 2),
                child: FractionallySizedBox(
                  heightFactor: values[i] / 100,
                  alignment: Alignment.bottomCenter,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: i >= highlightFrom && i <= highlightTo
                          ? pc.bad.withValues(alpha: 0.7)
                          : normal,
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(4)),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    });
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile(this.icon, this.name, this.duration, this.score, this.color);

  final IconData icon;
  final String name;
  final String duration;
  final int score;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Row(children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(icon, color: color),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name,
                  style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
              Text('$duration duration', style: text.bodyMedium),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text('$score%',
                style: text.headlineSmall
                    ?.copyWith(color: color, fontWeight: FontWeight.w800)),
            const Caption('Score'),
          ],
        ),
      ]),
    );
  }
}
