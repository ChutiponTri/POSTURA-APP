import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/page_body.dart';

class CoachScreen extends StatefulWidget {
  const CoachScreen({super.key});

  @override
  State<CoachScreen> createState() => _CoachScreenState();
}

class _CoachScreenState extends State<CoachScreen> {
  // TODO(phase 3): persist reflections in local DB.
  final _selected = <String>{};

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final pc = context.postureColors;

    return PageBody(
      title: 'Coach',
      children: [
        AppCard(
          accent: scheme.primary,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(Icons.info, color: scheme.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('Daily Summary',
                      style: text.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700)),
                ),
              ]),
              const SizedBox(height: 12),
              Text.rich(
                TextSpan(style: text.bodyLarge, children: [
                  const TextSpan(text: 'You slouched '),
                  TextSpan(
                    text: '45% more after 3 PM today',
                    style: TextStyle(
                        color: scheme.primary, fontWeight: FontWeight.w700),
                  ),
                  const TextSpan(
                      text: '. This suggests upper back fatigue from '
                          'prolonged desk sitting.'),
                ]),
              ),
              const SizedBox(height: 12),
              Text('●  Recommendation: Thoracic Mobility Needed',
                  style: text.labelLarge?.copyWith(color: scheme.primary)),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text('Actionable Insights',
            style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        ResponsiveGrid(
          maxColumns: 2,
          children: [
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: 140,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [
                        scheme.primary.withValues(alpha: 0.35),
                        scheme.primaryContainer.withValues(alpha: 0.2),
                      ]),
                    ),
                    child: Icon(Icons.self_improvement,
                        size: 72, color: scheme.primary),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                              child: Text('Thoracic Spine Stretch',
                                  style: text.titleLarge)),
                          Caption('Exercise', color: scheme.primary),
                        ]),
                        const SizedBox(height: 8),
                        Text(
                          'Reset your shoulder blades and open your chest to '
                          'counteract hours of forward leaning.',
                          style: text.bodyLarge,
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: () {},
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('Start 2-Min Exercise'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            AppCard(
              accent: pc.bad,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: pc.bad.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.desktop_windows_outlined, color: pc.bad),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Monitor Height Adjustment',
                            style: text.titleLarge),
                        Caption('Ergonomic tip', color: pc.bad),
                        const SizedBox(height: 8),
                        Text(
                          'Your posture data suggests a downward gaze. Raise '
                          'your screen so your eye level is at the top third '
                          'of the monitor.',
                          style: text.bodyLarge,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Daily Reflection',
                  style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text('What caused poor posture today?', style: text.bodyLarge),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final f in ['Desk Work', 'Driving', 'Stress', 'Gaming'])
                    FilterChip(
                      label: Text(f),
                      selected: _selected.contains(f),
                      onSelected: (v) => setState(
                          () => v ? _selected.add(f) : _selected.remove(f)),
                    ),
                  ActionChip(
                    avatar: const Icon(Icons.add),
                    label: const Text('Other'),
                    onPressed: () {},
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
