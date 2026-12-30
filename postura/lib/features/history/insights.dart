import 'package:flutter/foundation.dart';

import 'history_math.dart';
import 'history_repository.dart';

/// Rule-based coach (no AI / paid API this phase, docs/HISTORY.md "Coach rules").

@immutable
class Exercise {
  const Exercise(this.title, this.summary, this.steps);
  final String title;
  final String summary;
  final List<String> steps;
}

@immutable
class Tip {
  const Tip(this.title, this.text);
  final String title;
  final String text;
}

const exercises = {
  'thoracic': Exercise(
    'Thoracic Spine Stretch',
    'Reset your shoulder blades and open your chest to counteract hours of forward leaning.',
    [
      'Sit tall at the front of your chair, feet flat.',
      'Hands behind your head, elbows wide.',
      'Lean back over the chair backrest, lifting your chest — hold 5 s.',
      'Return to upright. Repeat 8 times.',
      'Finish with 5 slow shoulder rolls backwards.',
    ],
  ),
  'chin': Exercise(
    'Chin Tucks',
    'Pull your head back over your shoulders to undo a forward-head posture.',
    [
      'Sit or stand tall, look straight ahead.',
      'Glide your chin straight back (make a "double chin") — hold 5 s.',
      'Relax. Repeat 10 times.',
      'Gently tilt each ear towards the shoulder, 15 s per side.',
    ],
  ),
  'scapula': Exercise(
    'Shoulder Blade Squeeze',
    'Wake up the upper-back muscles that hold you upright.',
    [
      'Sit tall, arms relaxed at your sides.',
      'Squeeze your shoulder blades together and down — hold 5 s.',
      'Relax. Repeat 12 times.',
      'Stand up and walk for 30 s.',
    ],
  ),
};

const tips = {
  'monitor': Tip('Monitor Height Adjustment',
      'Long slouch periods suggest a downward gaze. Raise your screen so your eye level is at the top third of the monitor.'),
  'breaks': Tip('Take Micro-Breaks',
      'Your posture drops later in the session. Stand up for 1–2 minutes every 30 minutes to reset.'),
  'chair': Tip('Chair & Lumbar Support',
      'Sit back in the chair with your lower back supported and feet flat; it makes upright sitting effortless.'),
};

@immutable
class CoachReport {
  const CoachReport({
    required this.summary,
    this.highlight,
    required this.recommendation,
    required this.exercise,
    required this.tip,
  });

  final String summary;

  /// Coloured part of the summary, e.g. "between 2 PM and 4 PM".
  final String? highlight;
  final String recommendation;
  final Exercise exercise;
  final Tip tip;

  /// One line for the dashboard card.
  String get headline => highlight != null ? '$summary $highlight.' : summary;
}

/// The 2-hour window with the lowest score (≥ 10 min tracked), as (start hour, score).
(int, int)? worstWindow(DayStats d) {
  (int, int)? worst;
  var worstTracked = 0.0;
  for (var h = 0; h < 23; h++) {
    final t = d.hours[h] + d.hours[h + 1];
    final s = t.trackedS >= 600 ? t.score : null;
    if (s == null) continue;
    // lowest score; on a tie the window with more data (both hours worn) wins
    if (worst == null || s < worst.$2 || (s == worst.$2 && t.trackedS > worstTracked)) {
      worst = (h, s);
      worstTracked = t.trackedS;
    }
  }
  return worst;
}

/// SRS "smart warning": hours of the day where the user usually slouches — over the given days,
/// at least 2 days with ≥ 15 min tracked in that hour and an average score below 70.
List<int> riskHours(List<DayStats> days) {
  final out = <int>[];
  for (var h = 0; h < 24; h++) {
    final scores = [
      for (final d in days)
        if (d.hours[h].trackedS >= 900 && d.hours[h].score != null) d.hours[h].score!,
    ];
    if (scores.length >= 2 && scores.reduce((a, b) => a + b) / scores.length < 70) out.add(h);
  }
  return out;
}

/// Mean of the daily scores (days without a score are skipped).
int? averageScore(Iterable<DayStats> days) {
  final s = [for (final d in days) if (d.score != null) d.score!];
  return s.isEmpty ? null : (s.reduce((a, b) => a + b) / s.length).round();
}

CoachReport coachReport(DayStats today) {
  final t = today.totals;
  final score = t.score;
  if (score == null) {
    return CoachReport(
      summary: 'No posture data yet today. Wear your pendant — the app collects what it measured, '
          'even while the phone was away.',
      recommendation: 'Start with a quick mobility routine',
      exercise: exercises['thoracic']!,
      tip: tips['chair']!,
    );
  }
  final slouchShare = t.trackedS > 0 ? t.slouchS / t.trackedS : 0.0;
  final worst = worstWindow(today);
  final summary = 'Score $score today (goal $kScoreGoal): upright ${formatDuration(t.goodS)} of '
      '${formatDuration(t.trackedS)}, ${today.episodes} slouch episode${today.episodes == 1 ? '' : 's'}.'
      '${worst != null && worst.$2 < score ? ' Your posture dropped most' : ''}';
  final highlight =
      worst != null && worst.$2 < score ? 'between ${formatHour(worst.$1)} and ${formatHour(worst.$1 + 2)}' : null;

  String rec;
  var ex = exercises['scapula']!;
  if (today.avgReactionS != null && today.avgReactionS! > 30) {
    rec = 'You took ~${today.avgReactionS!.round()} s to sit up after a buzz — try a stronger vibration or the '
        'Strict preset';
  } else if (today.episodes >= 3 && today.dismissed * 2 > today.episodes) {
    rec = 'You dismissed most alerts — if they come too often, try the Gentle preset';
  } else if (slouchShare > 0.3) {
    rec = 'Thoracic mobility needed';
    ex = exercises['thoracic']!;
  } else if (today.episodes >= 8) {
    rec = 'Frequent short slouches — take a 2-minute break every 30 minutes';
    ex = exercises['chin']!;
  } else if (score >= kScoreGoal) {
    rec = 'Great posture — keep your current setup';
  } else {
    rec = 'Keep building the habit: sit tall when the pendant buzzes';
  }
  final tip = worst != null && worst.$1 >= 12 && worst.$2 < score
      ? tips['breaks']!
      : slouchShare > 0.3
          ? tips['monitor']!
          : tips['chair']!;
  return CoachReport(summary: summary, highlight: highlight, recommendation: rec, exercise: ex, tip: tip);
}
