import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../sensor/data/pendant_protocol.dart';
import '../sensor/sensor_controller.dart';
import 'history_repository.dart';

/// Copies what the pendant measured into the local history DB (docs/HISTORY.md):
/// - `STATS?` on every connect and every [statsInterval] → sessions + hourly time per state
/// - `LOG?` on connect → events recorded while the phone was away, then `LOG ACK` so the pendant can drop them
/// - live event packets (buzz, episode end, dismiss, snooze, low battery)
class PendantRecorder {
  PendantRecorder(this.ref) {
    _events = ref.read(sensorControllerProvider.notifier).events.listen(_onEvent);
    ref.listen<bool>(sensorControllerProvider.select((s) => s.configurable), (prev, ready) {
      ready ? _onReady() : _stop();
    }, fireImmediately: true);
    ref.onDispose(() {
      _stop();
      _events?.cancel();
    });
  }

  @visibleForTesting
  static Duration statsInterval = const Duration(seconds: 60);

  final Ref ref;
  StreamSubscription<PendantEvent>? _events;
  Timer? _timer;
  int? _sessionStart;
  String? _deviceId;
  final _writes = <Future<void>>[];
  int? _maxEventId;

  SensorController get _ctl => ref.read(sensorControllerProvider.notifier);
  HistoryRepository get _repo => ref.read(historyRepositoryProvider);

  Future<void> _onReady() async {
    _deviceId = ref.read(sensorControllerProvider).deviceId;
    await pollStats();
    await _syncLog();
    _timer?.cancel();
    _timer = Timer.periodic(statsInterval, (_) => pollStats());
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// Reads `STATS?` and stores it. Old firmware (no STATS) → ignored.
  Future<void> pollStats() async {
    final s = ref.read(sensorControllerProvider);
    final id = s.deviceId;
    if (!s.configurable || id == null) return;
    try {
      final lines = await _ctl.command('STATS?', until: (r) => r.startsWith('STATS ') || r.startsWith('ERR'));
      final stats = lines.map(PendantStats.parse).whereType<PendantStats>().firstOrNull;
      if (stats == null) return;
      _sessionStart = await _repo.addStats(id, s.deviceName, stats);
    } catch (_) {
      // not connected any more / firmware < 0.4.1
    }
  }

  Future<void> _syncLog() async {
    final id = _deviceId;
    if (id == null) return;
    _maxEventId = null;
    try {
      await _ctl.command('LOG?', until: (r) => r.startsWith('OK LOG') || r.startsWith('ERR'));
      await Future.wait(List.of(_writes));
      final last = _maxEventId;
      if (last != null) await _ctl.command('LOG ACK $last');
    } catch (_) {}
  }

  void _onEvent(PendantEvent e) {
    final id = _deviceId ?? ref.read(sensorControllerProvider).deviceId;
    if (id == null) return;
    if (_maxEventId == null || e.id > _maxEventId!) _maxEventId = e.id;
    late final Future<void> f;
    f = _repo.addEvent(id, e, sessionStart: _sessionStart).catchError((_) {}).whenComplete(() => _writes.remove(f));
    _writes.add(f);
  }
}

/// Started once by the app shell; lives as long as the app.
final pendantRecorderProvider = Provider<PendantRecorder>(PendantRecorder.new);
