import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/theme_mode_provider.dart';
import 'data/history_db.dart';
import 'history_repository.dart';
import 'insights.dart';

/// Today + the 13 days before (dashboard: today, weekly average vs last week, smart-warning hours).
final recentDaysProvider = StreamProvider<List<DayStats>>((ref) {
  final now = ref.watch(clockProvider)();
  final first = DateTime(now.year, now.month, now.day - 13);
  return ref.watch(historyRepositoryProvider).watchDays(first, 14);
});

/// Last [count] days ending today (Trends week/month), plus the [count] before for the comparison.
final trendDaysProvider = StreamProvider.family<List<DayStats>, int>((ref, count) {
  final now = ref.watch(clockProvider)();
  final first = DateTime(now.year, now.month, now.day - (2 * count - 1));
  return ref.watch(historyRepositoryProvider).watchDays(first, 2 * count);
});

final recentSessionsProvider = StreamProvider<List<SessionSummary>>((ref) {
  final now = ref.watch(clockProvider)();
  return ref
      .watch(historyRepositoryProvider)
      .watchSessions(DateTime(now.year, now.month, now.day - 30), now.add(const Duration(days: 1)));
});

final todayReflectionProvider = StreamProvider<Reflection?>((ref) {
  return ref.watch(historyRepositoryProvider).watchReflection(ref.watch(clockProvider)());
});

final recentReflectionsProvider = StreamProvider.family<List<Reflection>, int>((ref, days) {
  final now = ref.watch(clockProvider)();
  return ref
      .watch(historyRepositoryProvider)
      .watchReflections(DateTime(now.year, now.month, now.day - (days - 1)), now.add(const Duration(days: 1)));
});

/// Dashboard / coach view of the recent days.
class RecentView {
  RecentView(this.days, this.now);
  final List<DayStats> days; // oldest first, last = today
  final DateTime now;

  DayStats get today => days.last;
  List<DayStats> get thisWeek => days.sublist(days.length - 7);
  List<DayStats> get lastWeek => days.sublist(days.length - 14, days.length - 7);
  int? get weeklyAverage => averageScore(thisWeek);
  int? get lastWeekAverage => averageScore(lastWeek);

  /// Smart warning: hours (from the previous 7 days, not today) where the user usually slouches.
  List<int> get usualSlouchHours => riskHours(days.sublist(days.length - 8, days.length - 1));
  bool get inRiskHour => usualSlouchHours.contains(now.hour);
  CoachReport get coach => coachReport(today);
}

final recentViewProvider = Provider<AsyncValue<RecentView>>((ref) {
  final now = ref.watch(clockProvider)();
  return ref.watch(recentDaysProvider).whenData((d) => RecentView(d, now));
});

/// "Smart warnings" switch (Settings → Posture alerts). On by default.
const kSmartWarningsPref = 'alerts.smart_warnings';

class SmartWarnings extends Notifier<bool> {
  @override
  bool build() => ref.read(sharedPrefsProvider).getBool(kSmartWarningsPref) ?? true;

  Future<void> set(bool on) async {
    state = on;
    await ref.read(sharedPrefsProvider).setBool(kSmartWarningsPref, on);
  }
}

final smartWarningsProvider = NotifierProvider<SmartWarnings, bool>(SmartWarnings.new);
