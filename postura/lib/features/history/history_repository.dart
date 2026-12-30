import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../sensor/data/pendant_protocol.dart';
import 'data/history_db.dart';
import 'history_math.dart';

/// "Now" for history code; tests override it.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// One day of history.
@immutable
class DayStats {
  const DayStats({
    required this.day,
    required this.totals,
    required this.hours,
    this.episodes = 0,
    this.alerts = 0,
    this.dismissed = 0,
    this.avgReactionS,
    this.episodeHours = const [],
  });

  final DateTime day;
  final PostureTotals totals;

  /// 24 entries, local clock hours 0..23.
  final List<PostureTotals> hours;

  /// Slouch episodes that ended this day (END events).
  final int episodes;

  /// Buzzes (ALERT events).
  final int alerts;

  /// Episodes the user dismissed in the app.
  final int dismissed;

  /// Mean seconds from the first buzz to sitting up (episodes with a buzz, not dismissed).
  final double? avgReactionS;

  /// Hour of day of each ended episode (slouch count per hour).
  final List<int> episodeHours;

  int? get score => totals.score;
  bool get hasData => totals.wornS > 0;
}

/// Summary of a pendant session (power-on → power-off).
@immutable
class SessionSummary {
  const SessionSummary(this.row);
  final Session row;

  DateTime get start => fromUnixS(row.start);
  DateTime get end => fromUnixS(row.end);
  Duration get duration => end.difference(start);
  PostureTotals get totals => PostureTotals(
      goodS: row.goodS, warnS: row.warnS, slouchS: row.slouchS, movingS: row.movingS, nocalS: row.nocalS);
  int? get score => totals.score;
  /// Battery % used in the session; null if unknown or the pendant was charged meanwhile.
  int? get batteryUsed {
    final a = row.batteryStart, b = row.batteryEnd;
    return a == null || b == null || b > a ? null : a - b;
  }
}

class HistoryRepository {
  HistoryRepository(this.db, this.now);

  final HistoryDb db;
  final DateTime Function() now;

  // ---------------------------------------------------------------------------
  // Writes
  // ---------------------------------------------------------------------------

  /// Stores a `STATS?` reading. Returns the session start (unix s) used to date pendant events.
  /// Same session (same power-on): the difference to the last reading is spread over the time since it.
  /// New session (pendant was switched off/on): everything since power-on is spread over the uptime.
  Future<int> addStats(String deviceId, String? deviceName, PendantStats s) async {
    final t = now();
    final tS = unixS(t);
    final start = tS - s.upS;
    final cur = PostureTotals(
        goodS: s.goodS, warnS: s.warnS, slouchS: s.slouchS, movingS: s.movingS, nocalS: s.nocalS);

    return db.transaction(() async {
      final last = await (db.select(db.sessions)
            ..where((x) => x.deviceId.equals(deviceId))
            ..orderBy([(x) => OrderingTerm.desc(x.start)])
            ..limit(1))
          .getSingleOrNull();

      final same = last != null && (last.start - start).abs() <= 30 && s.upS >= last.upS;
      PostureTotals delta;
      DateTime from;
      int sessionStart;
      if (same) {
        sessionStart = last.start;
        delta = (cur +
                PostureTotals(
                        goodS: last.goodS,
                        warnS: last.warnS,
                        slouchS: last.slouchS,
                        movingS: last.movingS,
                        nocalS: last.nocalS)
                    .scaled(-1))
            .clampPositive();
        from = fromUnixS(last.end);
        await (db.update(db.sessions)..where((x) => x.id.equals(last.id))).write(SessionsCompanion(
          end: Value(tS),
          upS: Value(s.upS),
          goodS: Value(s.goodS),
          warnS: Value(s.warnS),
          slouchS: Value(s.slouchS),
          movingS: Value(s.movingS),
          nocalS: Value(s.nocalS),
          episodes: Value(s.episodes),
          alerts: Value(s.alerts),
          acks: Value(s.acks),
          batteryStart: Value(last.batteryStart ?? s.batteryStart),
          batteryEnd: Value(s.battery ?? last.batteryEnd),
          deviceName: Value(deviceName ?? last.deviceName),
        ));
      } else {
        sessionStart = start;
        delta = cur;
        from = fromUnixS(start);
        await db.into(db.sessions).insert(SessionsCompanion.insert(
              deviceId: deviceId,
              deviceName: Value(deviceName),
              start: start,
              end: tS,
              upS: s.upS,
              goodS: Value(s.goodS),
              warnS: Value(s.warnS),
              slouchS: Value(s.slouchS),
              movingS: Value(s.movingS),
              nocalS: Value(s.nocalS),
              episodes: Value(s.episodes),
              alerts: Value(s.alerts),
              acks: Value(s.acks),
              batteryStart: Value(s.batteryStart),
              batteryEnd: Value(s.battery),
            ));
      }
      if (delta.wornS > 0) await _addToHours(splitByHour(from, t, delta));
      return sessionStart;
    });
  }

  Future<void> _addToHours(Map<int, PostureTotals> parts) async {
    for (final e in parts.entries) {
      final p = e.value;
      await db.into(db.hourBuckets).insert(
            HourBucketsCompanion.insert(
              hourStart: Value(e.key),
              goodS: Value(p.goodS),
              warnS: Value(p.warnS),
              slouchS: Value(p.slouchS),
              movingS: Value(p.movingS),
              nocalS: Value(p.nocalS),
            ),
            onConflict: DoUpdate((old) => HourBucketsCompanion.custom(
                  goodS: old.goodS + Variable(p.goodS),
                  warnS: old.warnS + Variable(p.warnS),
                  slouchS: old.slouchS + Variable(p.slouchS),
                  movingS: old.movingS + Variable(p.movingS),
                  nocalS: old.nocalS + Variable(p.nocalS),
                )),
          );
    }
  }

  /// Stores a pendant event (duplicates from a `LOG?` replay are ignored).
  /// [sessionStart] (unix s) dates events whose pendant clock was not set yet.
  Future<void> addEvent(String deviceId, PendantEvent e, {int? sessionStart}) async {
    final time = e.timeSynced ? e.time : (sessionStart ?? unixS(now()) - 0) + e.time;
    await db.into(db.pendantEvents).insert(
          PendantEventsCompanion.insert(
            deviceId: deviceId,
            eventId: e.id,
            time: time,
            kind: e.rawKind,
            count: e.count,
            durationS: e.durationS,
            peakDeg: e.peakDeg,
            dismissed: e.dismissed,
            reactionS: Value(e.reactionS),
            battery: Value(e.battery),
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  Future<void> rateSession(int id, {int? rating, String? label}) =>
      (db.update(db.sessions)..where((x) => x.id.equals(id)))
          .write(SessionsCompanion(rating: Value(rating), label: Value(label)));

  Future<void> saveReflection(DateTime day, {required List<String> factors, required String note}) =>
      db.into(db.reflections).insertOnConflictUpdate(
          ReflectionsCompanion.insert(day: dayKey(day), factors: Value(factors.join(',')), note: Value(note)));

  // ---------------------------------------------------------------------------
  // Reads (streams re-run when the tables change)
  // ---------------------------------------------------------------------------

  Stream<T> _watch<T>(Future<T> Function() query, Set<ResultSetImplementation> tables) async* {
    yield await query();
    await for (final _ in db.tableUpdates(TableUpdateQuery.onAllTables(tables))) {
      yield await query();
    }
  }

  /// Days [first, first + count) as DayStats (empty days included).
  Future<List<DayStats>> days(DateTime first, int count) async {
    final from = dayOf(first);
    final to = DateTime(from.year, from.month, from.day + count);
    final buckets = await (db.select(db.hourBuckets)
          ..where((x) => x.hourStart.isBiggerOrEqualValue(unixS(from)) & x.hourStart.isSmallerThanValue(unixS(to))))
        .get();
    final events = await (db.select(db.pendantEvents)
          ..where((x) => x.time.isBiggerOrEqualValue(unixS(from)) & x.time.isSmallerThanValue(unixS(to))))
        .get();

    final out = <DayStats>[];
    for (var i = 0; i < count; i++) {
      final d = DateTime(from.year, from.month, from.day + i);
      final dEnd = DateTime(d.year, d.month, d.day + 1);
      final hours = List<PostureTotals>.filled(24, PostureTotals.zero);
      for (final b in buckets) {
        final h = fromUnixS(b.hourStart);
        if (h.isBefore(d) || !h.isBefore(dEnd)) continue;
        hours[h.hour] = hours[h.hour] +
            PostureTotals(goodS: b.goodS, warnS: b.warnS, slouchS: b.slouchS, movingS: b.movingS, nocalS: b.nocalS);
      }
      final dayEvents = events.where((e) {
        final t = fromUnixS(e.time);
        return !t.isBefore(d) && t.isBefore(dEnd);
      }).toList();
      final ends = dayEvents.where((e) => e.kind == 2).toList();
      final reactions = ends.where((e) => e.count > 0 && !e.dismissed && e.reactionS != null).toList();
      out.add(DayStats(
        day: d,
        totals: hours.fold(PostureTotals.zero, (a, b) => a + b),
        hours: hours,
        episodes: ends.length,
        alerts: dayEvents.where((e) => e.kind == 1).length,
        dismissed: ends.where((e) => e.dismissed).length,
        avgReactionS: reactions.isEmpty
            ? null
            : reactions.map((e) => e.reactionS!).reduce((a, b) => a + b) / reactions.length,
        episodeHours: [for (final e in ends) fromUnixS(e.time).hour],
      ));
    }
    return out;
  }

  Stream<List<DayStats>> watchDays(DateTime first, int count) =>
      _watch(() => days(first, count), {db.hourBuckets, db.pendantEvents});

  Future<List<SessionSummary>> sessions(DateTime from, DateTime to) async {
    final rows = await (db.select(db.sessions)
          ..where((x) => x.end.isBiggerOrEqualValue(unixS(from)) & x.start.isSmallerThanValue(unixS(to)))
          ..orderBy([(x) => OrderingTerm.desc(x.start)]))
        .get();
    return rows.map(SessionSummary.new).toList();
  }

  Stream<List<SessionSummary>> watchSessions(DateTime from, DateTime to) =>
      _watch(() => sessions(from, to), {db.sessions});

  Stream<Reflection?> watchReflection(DateTime day) => (db.select(db.reflections)
        ..where((x) => x.day.equals(dayKey(day))))
      .watchSingleOrNull();

  Future<List<Reflection>> reflections(DateTime from, DateTime to) => (db.select(db.reflections)
        ..where((x) => x.day.isBiggerOrEqualValue(dayKey(from)) & x.day.isSmallerThanValue(dayKey(to))))
      .get();

  Stream<List<Reflection>> watchReflections(DateTime from, DateTime to) =>
      _watch(() => reflections(from, to), {db.reflections});

  // ---------------------------------------------------------------------------
  // Export (CSV, opens in Excel)
  // ---------------------------------------------------------------------------

  Future<Map<String, String>> exportCsv() async {
    String iso(int s) => fromUnixS(s).toIso8601String();
    String q(String? v) => '"${(v ?? '').replaceAll('"', '""')}"';
    final hours = await (db.select(db.hourBuckets)..orderBy([(x) => OrderingTerm.asc(x.hourStart)])).get();
    final sessions = await (db.select(db.sessions)..orderBy([(x) => OrderingTerm.asc(x.start)])).get();
    final events = await (db.select(db.pendantEvents)..orderBy([(x) => OrderingTerm.asc(x.time)])).get();
    final refl = await (db.select(db.reflections)..orderBy([(x) => OrderingTerm.asc(x.day)])).get();
    const kinds = {1: 'ALERT', 2: 'END', 3: 'ACK', 4: 'SNOOZE', 5: 'LOWBAT'};
    return {
      'hourly.csv': [
        'hour_start,good_s,warning_s,slouch_s,moving_s,not_calibrated_s,score',
        for (final h in hours)
          '${iso(h.hourStart)},${h.goodS.round()},${h.warnS.round()},${h.slouchS.round()},${h.movingS.round()},'
              '${h.nocalS.round()},${PostureTotals(goodS: h.goodS, warnS: h.warnS, slouchS: h.slouchS).score ?? ''}',
      ].join('\n'),
      'sessions.csv': [
        'start,end,duration_s,device,good_s,warning_s,slouch_s,moving_s,episodes,alerts,app_dismissed,'
            'battery_start,battery_end,score,rating,label',
        for (final s in sessions)
          '${iso(s.start)},${iso(s.end)},${s.end - s.start},${q(s.deviceName ?? s.deviceId)},${s.goodS.round()},'
              '${s.warnS.round()},${s.slouchS.round()},${s.movingS.round()},${s.episodes},${s.alerts},${s.acks},'
              '${s.batteryStart ?? ''},${s.batteryEnd ?? ''},${SessionSummary(s).score ?? ''},${s.rating ?? ''},'
              '${q(s.label)}',
      ].join('\n'),
      'events.csv': [
        'time,kind,count,duration_s,peak_deg,dismissed,reaction_s,battery',
        for (final e in events)
          '${iso(e.time)},${kinds[e.kind] ?? e.kind},${e.count},${e.durationS},${e.peakDeg.toStringAsFixed(1)},'
              '${e.dismissed ? 1 : 0},${e.reactionS ?? ''},${e.battery ?? ''}',
      ].join('\n'),
      'reflections.csv': [
        'day,factors,note',
        for (final r in refl) '${r.day},${q(r.factors)},${q(r.note)}',
      ].join('\n'),
    };
  }
}

final historyRepositoryProvider =
    Provider<HistoryRepository>((ref) => HistoryRepository(ref.watch(historyDbProvider), ref.watch(clockProvider)));
