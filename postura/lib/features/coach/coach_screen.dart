import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/page_body.dart';
import '../history/history_providers.dart';
import '../history/history_repository.dart';
import '../history/insights.dart';

/// Reflection factors offered as chips (SRS "daily reflection"); anything else goes in via "Other".
const reflectionFactors = ['Desk Work', 'Driving', 'Stress', 'Gaming', 'Phone Use', 'Fatigue'];

class CoachScreen extends ConsumerWidget {
  const CoachScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final pc = context.postureColors;
    final report = ref.watch(recentViewProvider).value?.coach;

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
                  child: Text('Daily Summary', style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                ),
              ]),
              const SizedBox(height: 12),
              Text.rich(
                TextSpan(style: text.bodyLarge, children: [
                  TextSpan(text: report?.summary ?? 'Loading…'),
                  if (report?.highlight != null) ...[
                    const TextSpan(text: ' '),
                    TextSpan(
                      text: report!.highlight,
                      style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w700),
                    ),
                    const TextSpan(text: '.'),
                  ],
                ]),
              ),
              if (report != null) ...[
                const SizedBox(height: 12),
                Text('●  Recommendation: ${report.recommendation}',
                    style: text.labelLarge?.copyWith(color: scheme.primary)),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text('Actionable Insights', style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        if (report != null)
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
                      child: Icon(Icons.self_improvement, size: 72, color: scheme.primary),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Expanded(child: Text(report.exercise.title, style: text.titleLarge)),
                            Caption('Exercise', color: scheme.primary),
                          ]),
                          const SizedBox(height: 8),
                          Text(report.exercise.summary, style: text.bodyLarge),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: () => showDialog<void>(
                              context: context,
                              builder: (_) => _ExerciseDialog(report.exercise),
                            ),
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
                          Text(report.tip.title, style: text.titleLarge),
                          Caption('Ergonomic tip', color: pc.bad),
                          const SizedBox(height: 8),
                          Text(report.tip.text, style: text.bodyLarge),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        const SizedBox(height: 16),
        const _ReflectionCard(),
      ],
    );
  }
}

/// Guided 2-minute exercise: steps + countdown.
class _ExerciseDialog extends StatefulWidget {
  const _ExerciseDialog(this.exercise);
  final Exercise exercise;

  @override
  State<_ExerciseDialog> createState() => _ExerciseDialogState();
}

class _ExerciseDialogState extends State<_ExerciseDialog> {
  static const _total = 120;
  int _left = _total;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _toggle() {
    setState(() {
      if (_timer != null) {
        _timer!.cancel();
        _timer = null;
      } else {
        if (_left == 0) _left = _total;
        _timer = Timer.periodic(const Duration(seconds: 1), (t) {
          setState(() {
            _left--;
            if (_left <= 0) {
              _left = 0;
              t.cancel();
              _timer = null;
            }
          });
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final steps = widget.exercise.steps;
    // which step to show: the 2 minutes are divided evenly over the steps
    final step = ((_total - _left) * steps.length ~/ _total).clamp(0, steps.length - 1);
    return AlertDialog(
      title: Text(widget.exercise.title),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(
            child: Text('${_left ~/ 60}:${(_left % 60).toString().padLeft(2, '0')}',
                style: text.displaySmall?.copyWith(color: scheme.primary, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text('${i + 1}. ${steps[i]}',
                  style: text.bodyMedium?.copyWith(
                    fontWeight: i == step && _left < _total ? FontWeight.w700 : null,
                    color: i == step && _left < _total ? scheme.primary : null,
                  )),
            ),
          if (_left == 0) Text('Done — nice work!', style: text.titleMedium),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
        FilledButton(
          onPressed: _toggle,
          child: Text(_timer != null ? 'Pause' : (_left == _total || _left == 0 ? 'Start' : 'Resume')),
        ),
      ],
    );
  }
}

/// SRS "daily reflection": factors + note for today, stored locally (Trends shows the most frequent factor).
class _ReflectionCard extends ConsumerStatefulWidget {
  const _ReflectionCard();

  @override
  ConsumerState<_ReflectionCard> createState() => _ReflectionCardState();
}

class _ReflectionCardState extends ConsumerState<_ReflectionCard> {
  Set<String>? _selected;
  final _note = TextEditingController();
  bool _dirty = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await ref.read(historyRepositoryProvider).saveReflection(
          ref.read(clockProvider)(),
          factors: _selected!.toList(),
          note: _note.text.trim(),
        );
    if (!mounted) return;
    setState(() => _dirty = false);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text('Reflection saved')));
  }

  Future<void> _addOther() async {
    final c = TextEditingController();
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Other factor'),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'e.g. Reading'),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Add')),
        ],
      ),
    );
    c.dispose();
    final f = v?.trim().replaceAll(',', ' ');
    if (f == null || f.isEmpty) return;
    setState(() {
      _selected!.add(f);
      _dirty = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final saved = ref.watch(todayReflectionProvider);
    if (_selected == null && saved.hasValue) {
      final r = saved.value;
      _selected = {...?r?.factors.split(',').where((f) => f.isNotEmpty)};
      _note.text = r?.note ?? '';
    }
    final selected = _selected ?? <String>{};
    final chips = {...reflectionFactors, ...selected};

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Daily Reflection', style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text('What caused poor posture today?', style: text.bodyLarge),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final f in chips)
                FilterChip(
                  label: Text(f),
                  selected: selected.contains(f),
                  onSelected: _selected == null
                      ? null
                      : (v) => setState(() {
                            v ? _selected!.add(f) : _selected!.remove(f);
                            _dirty = true;
                          }),
                ),
              ActionChip(
                avatar: const Icon(Icons.add),
                label: const Text('Other'),
                onPressed: _selected == null ? null : _addOther,
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _note,
            minLines: 1,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Note (optional)'),
            onChanged: (_) => setState(() => _dirty = true),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: _dirty && _selected != null ? _save : null,
              child: const Text('Save reflection'),
            ),
          ),
        ],
      ),
    );
  }
}
