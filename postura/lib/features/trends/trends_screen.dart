import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/page_body.dart';
import '../history/export.dart';
import '../history/history_math.dart';
import '../history/history_providers.dart';
import '../history/history_repository.dart';
import '../history/insights.dart';

enum TrendRange { day, week, month }

/// Hours/days scoring below this are highlighted as slouch spikes.
const _spikeScore = 60;

class TrendsScreen extends ConsumerStatefulWidget {
  const TrendsScreen({super.key});

  @override
  ConsumerState<TrendsScreen> createState() => _TrendsScreenState();
}

class _TrendsScreenState extends ConsumerState<TrendsScreen> {
  TrendRange _range = TrendRange.day;
  bool _allSessions = false;

  int get _days => switch (_range) { TrendRange.day => 1, TrendRange.week => 7, TrendRange.month => 30 };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final pc = context.postureColors;
    final now = ref.watch(clockProvider)();
    final all = ref.watch(trendDaysProvider(_days)).value; // previous period + this period
    final current = all?.sublist(all.length - _days);
    final previous = all?.sublist(0, all.length - _days);

    // bars: hours of today, or days of the range
    final List<int?> bars;
    final List<String> labels;
    if (_range == TrendRange.day) {
      final today = current?.last;
      bars = [for (var h = 0; h < 24; h++) today?.hours[h].score];
      labels = ['12 AM', '6 AM', '12 PM', '6 PM', '11 PM'];
    } else {
      bars = [for (final d in current ?? const <DayStats>[]) d.score];
      labels = _range == TrendRange.week
          ? [for (final d in current ?? const <DayStats>[]) const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][d.day.weekday - 1]]
          : [
              for (var i = 0; i < (current?.length ?? 0); i += 7) '${current![i].day.day}/${current[i].day.month}',
            ];
    }
    final hasData = bars.any((b) => b != null);
    final spike = bars.any((b) => b != null && b < _spikeScore);

    final avg = current == null ? null : averageScore(current);
    final prevAvg = previous == null ? null : averageScore(previous);
    final episodes = current?.fold<int>(0, (a, d) => a + d.episodes) ?? 0;
    final from = DateTime(now.year, now.month, now.day - (_days - 1));
    final sessions = (ref.watch(recentSessionsProvider).value ?? const <SessionSummary>[])
        .where((s) => !s.end.isBefore(from))
        .toList();
    final reflections = ref.watch(recentReflectionsProvider(30)).value ?? const [];
    final factorCount = <String, int>{};
    for (final r in reflections) {
      if (r.day.compareTo(dayKey(from)) < 0) continue;
      for (final f in r.factors.split(',').where((f) => f.isNotEmpty)) {
        factorCount[f] = (factorCount[f] ?? 0) + 1;
      }
    }
    final topFactor = factorCount.isEmpty
        ? null
        : (factorCount.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;

    final avgLabel = switch (_range) {
      TrendRange.day => 'Today',
      TrendRange.week => 'Weekly Average',
      TrendRange.month => '30-Day Average',
    };
    final vsLabel = switch (_range) {
      TrendRange.day => 'vs yesterday',
      TrendRange.week => 'vs last week',
      TrendRange.month => 'vs previous 30 days',
    };
    final shown = _allSessions ? sessions : sessions.take(4).toList();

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
                  Text(_range == TrendRange.day ? 'Performance Hourly' : 'Performance Daily',
                      style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                  if (hasData)
                    Chip(
                      avatar: Icon(Icons.circle, size: 10, color: spike ? pc.bad : pc.good),
                      label: Text(spike ? 'SLOUCH SPIKE DETECTED' : 'NO SLOUCH SPIKES'),
                      labelStyle: text.labelSmall
                          ?.copyWith(color: spike ? pc.bad : pc.good, fontWeight: FontWeight.w700),
                      side: BorderSide(color: (spike ? pc.bad : pc.good).withValues(alpha: 0.5)),
                      backgroundColor: (spike ? pc.bad : pc.good).withValues(alpha: 0.12),
                    ),
                ],
              ),
              Text(hasData ? 'Score per ${_range == TrendRange.day ? 'hour' : 'day'} (goal $kScoreGoal)' : 'No data yet',
                  style: text.labelLarge),
              const SizedBox(height: 16),
              SizedBox(height: 200, child: _BarChart(values: bars)),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [for (final l in labels) Text(l, style: text.labelMedium)],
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
                  Caption(avgLabel),
                  const SizedBox(height: 8),
                  Text(avg == null ? '—' : '$avg',
                      style: text.displayMedium?.copyWith(color: scheme.primary, fontWeight: FontWeight.w800)),
                  if (avg != null && prevAvg != null)
                    Row(children: [
                      Icon(avg >= prevAvg ? Icons.trending_up : Icons.trending_down,
                          color: avg >= prevAvg ? scheme.primary : pc.bad),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text('${avg - prevAvg >= 0 ? '+' : ''}${avg - prevAvg} $vsLabel',
                            style: text.titleSmall?.copyWith(color: avg >= prevAvg ? scheme.primary : pc.bad)),
                      ),
                    ])
                  else
                    Text('$episodes slouch episode${episodes == 1 ? '' : 's'}', style: text.titleSmall),
                ],
              ),
            ),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Caption('Most Frequent Factor'),
                  const SizedBox(height: 12),
                  if (topFactor != null)
                    Chip(avatar: Icon(Icons.label_outline, color: scheme.primary), label: Text(topFactor))
                  else
                    Text('Add a daily reflection in Coach', style: text.bodyMedium),
                  const SizedBox(height: 8),
                  Text('$episodes slouch episode${episodes == 1 ? '' : 's'} in this period',
                      style: text.titleMedium),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Row(children: [
          Expanded(
            child: Text('Session Log', style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
          ),
          if (sessions.length > 4)
            TextButton(
              onPressed: () => setState(() => _allSessions = !_allSessions),
              child: Text(_allSessions ? 'Show less' : 'View All'),
            ),
        ]),
        const SizedBox(height: 8),
        if (sessions.isEmpty)
          Text('No pendant sessions in this period. A session runs from switching the pendant on to off.',
              style: text.bodyMedium)
        else
          ResponsiveGrid(
            maxColumns: 2,
            children: [for (final s in shown) _SessionTile(s)],
          ),
        const SizedBox(height: 24),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              try {
                final path = await exportHistoryCsv(ref.read(historyRepositoryProvider));
                messenger.showSnackBar(SnackBar(content: Text('Exported CSV files to $path')));
              } catch (e) {
                messenger.showSnackBar(SnackBar(content: Text('Export failed: $e')));
              }
            },
            icon: const Icon(Icons.file_download_outlined),
            label: const Text('Export data (CSV / Excel)'),
          ),
        ),
      ],
    );
  }
}

class _BarChart extends StatelessWidget {
  const _BarChart({required this.values});

  /// Score 0..100 per bar; null = no data.
  final List<int?> values;

  @override
  Widget build(BuildContext context) {
    final pc = context.postureColors;
    return LayoutBuilder(builder: (context, c) {
      final gap = values.isEmpty ? 0.0 : c.maxWidth / values.length * 0.25;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final v in values)
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: gap / 2),
                child: FractionallySizedBox(
                  heightFactor: v == null ? 0.03 : (v / 100).clamp(0.03, 1.0),
                  alignment: Alignment.bottomCenter,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: v == null
                          ? pc.track
                          : v < _spikeScore
                              ? pc.bad.withValues(alpha: 0.7)
                              : pc.good.withValues(alpha: v >= kScoreGoal ? 0.8 : 0.4),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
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

class _SessionTile extends ConsumerWidget {
  const _SessionTile(this.s);
  final SessionSummary s;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final pc = context.postureColors;
    final scheme = Theme.of(context).colorScheme;
    final score = s.score;
    final color = score == null ? scheme.outline : (score >= 70 ? pc.good : pc.bad);
    final h = s.start.hour;
    final icon = h < 12 ? Icons.light_mode_outlined : (h < 17 ? Icons.coffee_outlined : Icons.nightlight_outlined);
    final title = s.row.label?.isNotEmpty == true
        ? s.row.label!
        : '${h < 12 ? 'Morning' : (h < 17 ? 'Afternoon' : 'Evening')} session · ${s.start.day}/${s.start.month}';
    final bat = s.batteryUsed;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => showDialog<void>(context: context, builder: (_) => _RateSessionDialog(s)),
      child: AppCard(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          CircleAvatar(radius: 24, backgroundColor: color.withValues(alpha: 0.12), child: Icon(icon, color: color)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                Text(
                  '${formatDuration(s.duration.inSeconds.toDouble())} · ${s.row.episodes} slouch'
                  '${bat != null ? ' · battery −$bat%' : ''}',
                  style: text.bodyMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Row(children: [
                  for (var i = 1; i <= 5; i++)
                    Icon(i <= (s.row.rating ?? 0) ? Icons.star : Icons.star_border, size: 16, color: scheme.primary),
                ]),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(score == null ? '—' : '$score',
                  style: text.headlineSmall?.copyWith(color: color, fontWeight: FontWeight.w800)),
              const Caption('Score'),
            ],
          ),
        ]),
      ),
    );
  }
}

/// SRS "session rating": the user rates a session 1–5 and can name it.
class _RateSessionDialog extends ConsumerStatefulWidget {
  const _RateSessionDialog(this.s);
  final SessionSummary s;

  @override
  ConsumerState<_RateSessionDialog> createState() => _RateSessionDialogState();
}

class _RateSessionDialogState extends ConsumerState<_RateSessionDialog> {
  late int? _rating = widget.s.row.rating;
  late final _label = TextEditingController(text: widget.s.row.label ?? '');

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('Rate this session'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Wrap(children: [
          for (var i = 1; i <= 5; i++)
            IconButton(
              tooltip: '$i star${i == 1 ? '' : 's'}',
              onPressed: () => setState(() => _rating = i),
              icon: Icon(i <= (_rating ?? 0) ? Icons.star : Icons.star_border, color: scheme.primary),
            ),
        ]),
        TextField(
          controller: _label,
          decoration: const InputDecoration(labelText: 'Name (e.g. Desk work)'),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: () async {
            final nav = Navigator.of(context);
            await ref
                .read(historyRepositoryProvider)
                .rateSession(widget.s.row.id, rating: _rating, label: _label.text.trim());
            nav.pop();
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
