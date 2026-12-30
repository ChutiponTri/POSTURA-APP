import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'history_math.dart';
import 'history_repository.dart';

/// Writes the history as CSV files (open in Excel / Sheets) to "Documents/Postura export YYYY-MM-DD".
/// Returns the folder path.
Future<String> exportHistoryCsv(HistoryRepository repo) async {
  final docs = await getApplicationDocumentsDirectory();
  final dir = Directory('${docs.path}${Platform.pathSeparator}Postura export ${dayKey(repo.now())}');
  await dir.create(recursive: true);
  final files = await repo.exportCsv();
  for (final e in files.entries) {
    await File('${dir.path}${Platform.pathSeparator}${e.key}').writeAsString('${e.value}\n');
  }
  return dir.path;
}
