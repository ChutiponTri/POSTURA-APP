import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'history_db.g.dart';

/// Seconds per posture state in one clock hour (local DB, D-030 score inputs).
/// Filled from the pendant's `STATS?` counters: the difference between two readings is spread over the time
/// between them (exact while connected — read every 60 s; approximate for time the phone was away).
class HourBuckets extends Table {
  /// Unix seconds at the start of the local clock hour.
  IntColumn get hourStart => integer()();
  RealColumn get goodS => real().withDefault(const Constant(0))();
  RealColumn get warnS => real().withDefault(const Constant(0))();
  RealColumn get slouchS => real().withDefault(const Constant(0))();
  RealColumn get movingS => real().withDefault(const Constant(0))();
  RealColumn get nocalS => real().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {hourStart};
}

/// Pendant events (BLE event packet 0x82): ALERT, END (episode), ACK, SNOOZE, LOWBAT.
@DataClassName('StoredEvent')
@TableIndex(name: 'events_time', columns: {#time})
class PendantEvents extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get deviceId => text()();
  IntColumn get eventId => integer()();
  /// Unix seconds (pendant uptime converted with the session start when the pendant clock was not set).
  IntColumn get time => integer()();
  IntColumn get kind => integer()();
  IntColumn get count => integer()();
  IntColumn get durationS => integer()();
  RealColumn get peakDeg => real()();
  BoolColumn get dismissed => boolean()();
  IntColumn get reactionS => integer().nullable()();
  IntColumn get battery => integer().nullable()();

  @override
  List<Set<Column>> get uniqueKeys => [
        {deviceId, eventId, time},
      ];
}

/// A pendant session = power-on → power-off (SRS §5), detected from `STATS? up=`.
class Sessions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get deviceId => text()();
  TextColumn get deviceName => text().nullable()();
  /// Unix seconds when the pendant was switched on (now − uptime).
  IntColumn get start => integer()();
  /// Last time the app saw it running.
  IntColumn get end => integer()();
  IntColumn get upS => integer()();
  RealColumn get goodS => real().withDefault(const Constant(0))();
  RealColumn get warnS => real().withDefault(const Constant(0))();
  RealColumn get slouchS => real().withDefault(const Constant(0))();
  RealColumn get movingS => real().withDefault(const Constant(0))();
  RealColumn get nocalS => real().withDefault(const Constant(0))();
  IntColumn get episodes => integer().withDefault(const Constant(0))();
  IntColumn get alerts => integer().withDefault(const Constant(0))();
  IntColumn get acks => integer().withDefault(const Constant(0))();
  IntColumn get batteryStart => integer().nullable()();
  IntColumn get batteryEnd => integer().nullable()();
  /// User's rating 1..5 (SRS "session rating"), null = not rated.
  IntColumn get rating => integer().nullable()();
  TextColumn get label => text().nullable()();
}

/// Daily reflection (SRS "note reflect"): factors that made posture worse + free note.
class Reflections extends Table {
  /// Local date yyyy-mm-dd.
  TextColumn get day => text()();
  /// Comma-separated factor labels.
  TextColumn get factors => text().withDefault(const Constant(''))();
  TextColumn get note => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {day};
}

@DriftDatabase(tables: [HourBuckets, PendantEvents, Sessions, Reflections])
class HistoryDb extends _$HistoryDb {
  HistoryDb([QueryExecutor? e]) : super(e ?? driftDatabase(name: 'postura_history'));

  @override
  int get schemaVersion => 1;
}

/// Overridden in tests with `HistoryDb(NativeDatabase.memory())`.
final historyDbProvider = Provider<HistoryDb>((ref) {
  final db = HistoryDb();
  ref.onDispose(db.close);
  return db;
});
