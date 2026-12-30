import 'package:flutter/foundation.dart';

/// Posture score goal (D-030): upright 90 % of the tracked time.
const kScoreGoal = 90;

/// Less than this much tracked upright time → no score (not enough data).
const kMinTrackedS = 60.0;

/// Seconds per pendant state over some period.
@immutable
class PostureTotals {
  const PostureTotals({this.goodS = 0, this.warnS = 0, this.slouchS = 0, this.movingS = 0, this.nocalS = 0});

  final double goodS, warnS, slouchS, movingS, nocalS;

  static const zero = PostureTotals();

  /// Time the posture was judged (GOOD + WARNING + SLOUCH); moving / not calibrated excluded.
  double get trackedS => goodS + warnS + slouchS;
  double get wornS => trackedS + movingS + nocalS;

  /// D-030: 100 × (GOOD + ½ WARNING) / tracked; null when there is too little data.
  int? get score => trackedS < kMinTrackedS ? null : (100 * (goodS + 0.5 * warnS) / trackedS).round();

  /// Share of tracked time in GOOD (0..1).
  double get alignedShare => trackedS <= 0 ? 0 : goodS / trackedS;

  PostureTotals operator +(PostureTotals o) => PostureTotals(
        goodS: goodS + o.goodS,
        warnS: warnS + o.warnS,
        slouchS: slouchS + o.slouchS,
        movingS: movingS + o.movingS,
        nocalS: nocalS + o.nocalS,
      );

  PostureTotals scaled(double f) => PostureTotals(
        goodS: goodS * f,
        warnS: warnS * f,
        slouchS: slouchS * f,
        movingS: movingS * f,
        nocalS: nocalS * f,
      );

  /// Never negative (a pendant reboot is handled before deltas are taken).
  PostureTotals clampPositive() => PostureTotals(
        goodS: goodS < 0 ? 0 : goodS,
        warnS: warnS < 0 ? 0 : warnS,
        slouchS: slouchS < 0 ? 0 : slouchS,
        movingS: movingS < 0 ? 0 : movingS,
        nocalS: nocalS < 0 ? 0 : nocalS,
      );
}

/// Local clock hour containing [t].
DateTime hourOf(DateTime t) => DateTime(t.year, t.month, t.day, t.hour);
DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);
int unixS(DateTime t) => t.millisecondsSinceEpoch ~/ 1000;
DateTime fromUnixS(int s) => DateTime.fromMillisecondsSinceEpoch(s * 1000);
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Spreads [totals] measured over [from, to) evenly across the local clock hours it covers.
/// Returns hour start (unix s) → share. A zero-length interval goes entirely into the hour of [to].
Map<int, PostureTotals> splitByHour(DateTime from, DateTime to, PostureTotals totals) {
  final out = <int, PostureTotals>{};
  final span = to.difference(from).inMilliseconds;
  if (span <= 0) {
    out[unixS(hourOf(to))] = totals;
    return out;
  }
  var h = hourOf(from);
  while (h.isBefore(to)) {
    final next = DateTime(h.year, h.month, h.day, h.hour + 1);
    final a = from.isAfter(h) ? from : h;
    final b = to.isBefore(next) ? to : next;
    final part = b.difference(a).inMilliseconds;
    if (part > 0) out[unixS(h)] = totals.scaled(part / span);
    h = next;
  }
  return out;
}

String formatDuration(double seconds) {
  final m = (seconds / 60).round();
  if (m < 60) return '${m}m';
  return '${m ~/ 60}h ${(m % 60).toString().padLeft(2, '0')}m';
}

String formatHour(int hour) {
  final h = hour % 24;
  final ampm = h < 12 ? 'AM' : 'PM';
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$h12 $ampm';
}
