import 'dart:ffi';

import 'package:drift/drift.dart' show DatabaseConnection, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:postura/features/history/data/history_db.dart';
import 'package:sqlite3/open.dart';

/// In-memory history DB for tests (override `historyDbProvider` in every test that renders the app).
/// The Dart VM uses the system SQLite (Ubuntu ships only libsqlite3.so.0); the app bundles its own.
/// Streams close synchronously so widget tests don't end with pending timers.
HistoryDb testHistoryDb() {
  open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  return HistoryDb(DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true));
}
