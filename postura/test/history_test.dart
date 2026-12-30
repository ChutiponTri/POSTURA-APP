import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:postura/core/theme/theme_mode_provider.dart';
import 'package:postura/features/history/data/history_db.dart';
import 'package:postura/features/history/history_math.dart';
import 'package:postura/features/history/history_repository.dart';
import 'package:postura/features/history/insights.dart';
import 'package:postura/features/history/pendant_recorder.dart';
import 'package:postura/features/sensor/data/pendant_protocol.dart';
import 'package:postura/features/sensor/data/sensor_link.dart';
import 'package:postura/features/sensor/sensor_controller.dart';
import 'package:postura/features/consent/privacy_notice.dart';
import 'package:postura/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_pendant.dart';
import 'support/fake_sensor_link.dart';
import 'support/test_db.dart';

PendantStats stats(int up, {double good = 0, double warn = 0, double slouch = 0, double moving = 0, int ep = 0}) =>
    PendantStats(
        upS: up,
        goodS: good,
        warnS: warn,
        slouchS: slouch,
        movingS: moving,
        nocalS: 0,
        episodes: ep,
        alerts: 0,
        acks: 0,
        batteryStart: 90,
        battery: 85);

void main() {
  renderWithDataTests();

  test('score (D-030) and hour split', () {
    expect(const PostureTotals(goodS: 80, warnS: 20, slouchS: 0).score, 90);
    expect(const PostureTotals(goodS: 30).score, isNull); // < 60 s tracked
    expect(const PostureTotals(goodS: 3000, slouchS: 1000, movingS: 5000).score, 75); // moving excluded

    final parts = splitByHour(DateTime(2026, 12, 29, 9, 30), DateTime(2026, 12, 29, 11, 0),
        const PostureTotals(goodS: 5400));
    expect(parts.length, 2);
    expect(parts[unixS(DateTime(2026, 12, 29, 9))]!.goodS, closeTo(1800, 1e-6));
    expect(parts[unixS(DateTime(2026, 12, 29, 10))]!.goodS, closeTo(3600, 1e-6));
  });

  group('repository', () {
    late HistoryDb db;
    late DateTime now;
    late HistoryRepository repo;
    setUp(() {
      db = testHistoryDb();
      now = DateTime(2026, 12, 29, 10, 0);
      repo = HistoryRepository(db, () => now);
    });
    tearDown(() => db.close());

    test('sessions from STATS: deltas while running, new session after a power cycle', () async {
      // pendant switched on at 9:00, first seen at 10:00 (offline hour spread over 9..10)
      final s1 = await repo.addStats('dev', 'SmartHealth-XIAO-1', stats(3600, good: 3000, slouch: 600, ep: 2));
      expect(s1, unixS(DateTime(2026, 12, 29, 9)));
      now = DateTime(2026, 12, 29, 10, 30);
      await repo.addStats('dev', null, stats(5400, good: 4200, slouch: 1200, ep: 3));
      var d = (await repo.days(now, 1)).single;
      expect(d.totals.goodS, closeTo(4200, 1e-6));
      expect(d.hours[9].goodS, closeTo(3000, 1e-6));
      expect(d.hours[10].slouchS, closeTo(600, 1e-6));
      var sessions = await repo.sessions(DateTime(2026, 12, 29), DateTime(2026, 12, 30));
      expect(sessions.single.duration, const Duration(minutes: 90));
      expect(sessions.single.row.episodes, 3);
      expect(sessions.single.batteryUsed, 5);

      // power cycle at 11:00, seen at 11:10 with 10 min uptime
      now = DateTime(2026, 12, 29, 11, 10);
      await repo.addStats('dev', null, stats(600, good: 600));
      sessions = await repo.sessions(DateTime(2026, 12, 29), DateTime(2026, 12, 30));
      expect(sessions.length, 2);
      d = (await repo.days(now, 1)).single;
      expect(d.totals.goodS, closeTo(4800, 1e-6));
      expect(d.score, 80); // 4800 good / 6000 tracked
    });

    test('events: unsynced pendant time is dated from the session start; replays are ignored', () async {
      final start = await repo.addStats('dev', null, stats(3600, good: 3600));
      final unsynced = PendantEvent.parse(
          Uint8ListOf(FakePendant.eventBytes(id: 1, time: 1800, synced: false, kind: 2, reactionS: 12)));
      await repo.addEvent('dev', unsynced, sessionStart: start);
      await repo.addEvent('dev', unsynced, sessionStart: start); // LOG? replay
      final alert = PendantEvent.parse(
          Uint8ListOf(FakePendant.eventBytes(id: 2, time: unixS(now) - 60, kind: 1)));
      await repo.addEvent('dev', alert, sessionStart: start);
      final d = (await repo.days(now, 1)).single;
      expect(d.episodes, 1);
      expect(d.episodeHours, [9]); // 9:00 + 1800 s
      expect(d.alerts, 1);
      expect(d.avgReactionS, 12);
    });

    test('export has one row per hour / session / event', () async {
      await repo.addStats('dev', 'P', stats(1800, good: 1800));
      final csv = await repo.exportCsv();
      expect(csv.keys, containsAll(['hourly.csv', 'sessions.csv', 'events.csv', 'reflections.csv']));
      expect(csv['hourly.csv']!.split('\n').length, 2);
      expect(csv['sessions.csv']!, contains('"P"'));
    });
  });

  test('coach rules + smart-warning hours', () {
    DayStats day(Map<int, PostureTotals> h, {int episodes = 0, int dismissed = 0, double? reaction}) {
      final hours = List<PostureTotals>.filled(24, PostureTotals.zero);
      h.forEach((k, v) => hours[k] = v);
      return DayStats(
          day: DateTime(2026, 12, 29),
          totals: hours.fold(PostureTotals.zero, (a, b) => a + b),
          hours: hours,
          episodes: episodes,
          dismissed: dismissed,
          avgReactionS: reaction);
    }

    expect(coachReport(day({})).summary, startsWith('No posture data'));
    final afternoonDip = day({
      9: const PostureTotals(goodS: 3500, slouchS: 100),
      10: const PostureTotals(goodS: 3500, slouchS: 100),
      14: const PostureTotals(goodS: 1200, slouchS: 2400),
      15: const PostureTotals(goodS: 1200, slouchS: 2400),
    }, episodes: 6);
    final r = coachReport(afternoonDip);
    expect(r.highlight, 'between 2 PM and 4 PM');
    expect(r.recommendation, 'Thoracic mobility needed');
    expect(r.tip.title, 'Take Micro-Breaks');
    expect(coachReport(day({9: const PostureTotals(goodS: 3000, slouchS: 300)}, reaction: 45)).recommendation,
        contains('45 s'));

    expect(riskHours([afternoonDip, afternoonDip]), [14, 15]);
    expect(riskHours([afternoonDip]), isEmpty); // needs ≥ 2 days
  });

  test('recorder: STATS + LOG on connect, events stored, LOG ACK, periodic STATS', () async {
    SensorController.commandTimeout = const Duration(milliseconds: 200);
    PendantRecorder.statsInterval = const Duration(milliseconds: 100);
    addTearDown(() {
      SensorController.commandTimeout = const Duration(seconds: 3);
      PendantRecorder.statsInterval = const Duration(seconds: 60);
    });
    SharedPreferences.setMockInitialValues({'sensor.last_id': 'aa', 'sensor.last_name': 'SmartHealth-XIAO-TEST'});
    final prefs = await SharedPreferences.getInstance();
    final link = FakeSensorLink();
    final pendant = FakePendant(link)
      ..statsLine = 'STATS up=600 good=500 warn=40 slouch=60 moving=0 nocal=0 episodes=1 alerts=1 acks=0 '
          'score=87 bat0=90 bat=88'
      ..log.addAll([
        FakePendant.eventBytes(id: 4, time: 100, synced: false, kind: 1),
        FakePendant.eventBytes(id: 5, time: 130, synced: false, kind: 2),
      ]);
    final db = testHistoryDb();
    final c = ProviderContainer(overrides: [
      sharedPrefsProvider.overrideWithValue(prefs),
      sensorLinkProvider.overrideWithValue(link),
      historyDbProvider.overrideWithValue(db),
    ]);
    addTearDown(() async {
      c.dispose();
      await db.close();
    });
    c.read(pendantRecorderProvider);
    c.read(sensorControllerProvider);
    await Future.delayed(const Duration(milliseconds: 250));

    expect(link.commands, containsAllInOrder(['STATS?', 'LOG?', 'LOG ACK 5']));
    expect(pendant.log, isEmpty);
    final repo = c.read(historyRepositoryProvider);
    final today = (await repo.days(DateTime.now(), 1)).single;
    expect(today.totals.goodS, closeTo(500, 1e-6));
    expect(today.episodes, 1);
    expect(today.alerts, 1);
    expect(link.commands.where((x) => x == 'STATS?').length, greaterThan(1)); // periodic
  });
}

// ignore: non_constant_identifier_names
Uint8List Uint8ListOf(List<int> b) => Uint8List.fromList(b);

/// Seeded history + a connected, slouching pendant: every tab and dialog at 4 sizes × 2 themes, no overflow.
void renderWithDataTests() {
  const sizes = {
    'iPhone portrait': Size(390, 844),
    'iPhone landscape': Size(844, 390),
    'iPad portrait': Size(820, 1180),
    'iPad landscape': Size(1180, 820),
  };
  final now = DateTime(2026, 12, 29, 14, 30);

  Future<void> seed(HistoryDb db) async {
    for (var d = 0; d < 8; d++) {
      final day = DateTime(now.year, now.month, now.day - d);
      for (var h = 9; h < (d == 0 ? 15 : 18); h++) {
        final slouchy = h == 14 || h == 15;
        await db.into(db.hourBuckets).insert(HourBucketsCompanion.insert(
              hourStart: Value(unixS(DateTime(day.year, day.month, day.day, h))),
              goodS: Value(slouchy ? 1500 : 3000),
              warnS: const Value(300),
              slouchS: Value(slouchy ? 1800 : 300),
            ));
      }
    }
    final repo = HistoryRepository(db, () => now);
    await repo.addStats('aa', 'SmartHealth-XIAO-TEST', stats(1800, good: 1500, slouch: 300, ep: 1));
    for (var i = 0; i < 5; i++) {
      await repo.addEvent(
          'aa',
          PendantEvent.parse(Uint8ListOf(FakePendant.eventBytes(
              id: i + 1, time: unixS(now) - 3600 * i, kind: 2, reactionS: 40, dismissed: i == 0))));
    }
    await repo.saveReflection(now, factors: ['Desk Work', 'Stress'], note: 'Long meeting');
  }

  for (final dark in [false, true]) {
    for (final e in sizes.entries) {
      testWidgets('app with data ${e.key} ${dark ? 'dark' : 'light'}', (tester) async {
        SensorController.commandTimeout = const Duration(milliseconds: 200);
        addTearDown(() => SensorController.commandTimeout = const Duration(seconds: 3));
        late ProviderContainer c;
        late FakeSensorLink link;
        late HistoryDb db;
        await tester.runAsync(() async {
          SharedPreferences.setMockInitialValues({
            'theme_mode': dark ? 'dark' : 'light',
            'consent.local': kPrivacyVersion,
            'sensor.last_id': 'aa',
            'sensor.last_name': 'SmartHealth-XIAO-TEST',
          });
          final prefs = await SharedPreferences.getInstance();
          link = FakeSensorLink();
          FakePendant(link);
          db = testHistoryDb();
          await seed(db);
          c = ProviderContainer(overrides: [
            sharedPrefsProvider.overrideWithValue(prefs),
            sensorLinkProvider.overrideWithValue(link),
            historyDbProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(() => now),
          ]);
          c.read(sensorControllerProvider);
          await Future.delayed(const Duration(milliseconds: 80));
        });
        tester.view.physicalSize = e.value * 3;
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const PosturaApp()));
        // DB streams hop between real async (sqlite) and fake time: alternate a few times
        Future<void> real([int ms = 60]) async {
          for (var i = 0; i < 4; i++) {
            await tester.runAsync(() => Future.delayed(Duration(milliseconds: ms ~/ 4)));
            await tester.pump(const Duration(milliseconds: 10));
          }
        }

        await tester.runAsync(() async {
          link.sendBytes(FakePendant.postureBytes(pitch: 27, state: 3, alerts: 2, grace: 0));
          await Future.delayed(const Duration(milliseconds: 150));
        });
        await real();
        expect(find.text('SLOUCH'), findsOneWidget);
        expect(find.text('Dismiss'), findsOneWidget);
        expect(find.textContaining('you usually slouch around 2 PM'), findsOneWidget);
        expect(find.text('5'), findsWidgets); // slouch count today

        await tester.ensureVisible(find.text('Dismiss'));
        await tester.pump();
        await tester.runAsync(() async {
          await tester.tap(find.text('Dismiss'));
          await Future.delayed(const Duration(milliseconds: 50));
        });
        await real();
        expect(link.commands, contains('ACK'));

        await tester.tap(find.text('Trends').last);
        await real();
        expect(find.text('SLOUCH SPIKE DETECTED'), findsOneWidget);
        for (final r in ['Week', 'Month']) {
          await tester.tap(find.text(r));
          await real();
        }
        expect(find.text('Desk Work'), findsOneWidget); // most frequent factor
        await tester.ensureVisible(find.textContaining('session ·').first);
        await tester.pump();
        await tester.tap(find.textContaining('session ·').first);
        await real();
        expect(find.text('Rate this session'), findsOneWidget);
        await tester.tap(find.byTooltip('4 stars'));
        await tester.runAsync(() async {
          await tester.tap(find.text('Save'));
          await Future.delayed(const Duration(milliseconds: 50));
        });
        await real();

        await tester.tap(find.text('Coach').last);
        await real();
        expect(find.textContaining('between 2 PM and 4 PM'), findsOneWidget);
        expect(find.textContaining('40 s to sit up'), findsOneWidget);
        await tester.ensureVisible(find.text('Start 2-Min Exercise'));
        await tester.pump();
        await tester.tap(find.text('Start 2-Min Exercise'));
        await real();
        await tester.tap(find.text('Start'));
        await tester.pump(const Duration(seconds: 2));
        await tester.tap(find.text('Close'));
        await real();

        await tester.tap(find.text('Settings').last);
        await real();
        await tester.ensureVisible(find.text('Add profile'));
        await tester.pump();
        await tester.tap(find.text('Add profile'));
        await real();
        expect(find.text('Birth year'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await real();

        await tester.pumpWidget(const SizedBox());
        await tester.runAsync(() async {
          c.dispose();
          await db.close();
        });
        await tester.pump(const Duration(seconds: 5));
      });
    }
  }
}
