import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/theme_mode_provider.dart';
import 'data/imu_sample.dart';
import 'data/packet_parser.dart';
import 'data/sensor_link.dart';

enum SensorStatus { radioOff, idle, scanning, connecting, streaming, reconnecting }

@immutable
class SensorState {
  const SensorState({
    this.status = SensorStatus.idle,
    this.radio = RadioState.unknown,
    this.deviceId,
    this.deviceName,
    this.found = const [],
    this.last,
    this.rateHz = 0,
    this.lossRatio = 0,
    this.packets = 0,
    this.format = SensorFormat.unknown,
    this.battery,
    this.error,
  });

  final SensorStatus status;
  final RadioState radio;

  /// Current or remembered device.
  final String? deviceId;
  final String? deviceName;
  final List<FoundSensor> found;
  final ImuSample? last;
  final double rateHz;
  final double lossRatio;
  final int packets;
  final SensorFormat format;
  final int? battery;
  final String? error;

  bool get streaming => status == SensorStatus.streaming;

  SensorState copyWith({
    SensorStatus? status,
    RadioState? radio,
    String? deviceId,
    String? deviceName,
    List<FoundSensor>? found,
    ImuSample? last,
    double? rateHz,
    double? lossRatio,
    int? packets,
    SensorFormat? format,
    int? battery,
    String? error,
    bool clearError = false,
    bool clearDevice = false,
    bool clearLive = false,
  }) =>
      SensorState(
        status: status ?? this.status,
        radio: radio ?? this.radio,
        deviceId: clearDevice ? null : deviceId ?? this.deviceId,
        deviceName: clearDevice ? null : deviceName ?? this.deviceName,
        found: found ?? this.found,
        last: clearLive ? null : last ?? this.last,
        rateHz: clearLive ? 0 : rateHz ?? this.rateHz,
        lossRatio: clearLive ? 0 : lossRatio ?? this.lossRatio,
        packets: clearLive ? 0 : packets ?? this.packets,
        format: clearLive ? SensorFormat.unknown : format ?? this.format,
        battery: clearLive ? null : battery ?? this.battery,
        error: clearError ? null : error ?? this.error,
      );
}

/// Owns the BLE connection: scan → connect → parse → stats, remembers the
/// last device and reconnects with back-off when the link drops.
class SensorController extends Notifier<SensorState> {
  static const _kId = 'sensor.last_id';
  static const _kName = 'sensor.last_name';
  static const _backoff = [1, 2, 5, 10, 20, 30];
  static const historyWindow = Duration(seconds: 30);

  /// Converts a back-off step (seconds) to a delay; tests shrink it.
  @visibleForTesting
  static Duration Function(int seconds) retryDelay = (s) => Duration(seconds: s);

  late SensorLink _link;
  final SensorParser parser = SensorParser();
  final Stopwatch _clock = Stopwatch()..start();
  final ListQueue<ImuSample> _history = ListQueue();
  final _samples = StreamController<ImuSample>.broadcast();
  final _raw = StreamController<(int, Uint8List)>.broadcast();

  StreamSubscription<FoundSensor>? _scanSub;
  StreamSubscription<Uint8List>? _txSub;
  StreamSubscription<bool>? _connSub;
  StreamSubscription<RadioState>? _radioSub;
  Timer? _scanTimer, _retryTimer, _uiTimer;
  int _attempt = 0; // bumps to cancel stale connect attempts
  int _retryIndex = 0;
  bool _wantConnected = false;
  bool _dirty = false;

  /// Last 30 s of samples (oldest first) for charts.
  Iterable<ImuSample> get history => _history;
  Stream<ImuSample> get samples => _samples.stream;

  /// Raw notifications (monotonic µs, bytes) for CSV/debug.
  Stream<(int, Uint8List)> get rawPackets => _raw.stream;
  int get nowMicros => _clock.elapsedMicroseconds;

  @override
  SensorState build() {
    _link = ref.watch(sensorLinkProvider);
    final prefs = ref.watch(sharedPrefsProvider);
    ref.onDispose(_dispose);
    final id = prefs.getString(_kId);
    Future.microtask(() => _start(rememberedId: id));
    return SensorState(deviceId: id, deviceName: prefs.getString(_kName));
  }

  Future<void> _start({String? rememberedId}) async {
    _radioSub = _link.radioChanges.listen(_onRadio, onError: (_) {});
    try {
      _onRadio(await _link.radioState());
    } catch (e) {
      _set(state.copyWith(radio: RadioState.unsupported, error: '$e'));
      return;
    }
    if (rememberedId != null && state.radio == RadioState.on) {
      unawaited(connect(rememberedId, name: state.deviceName));
    }
  }

  void _onRadio(RadioState r) {
    final wasOff = state.radio != RadioState.on;
    if (r == RadioState.on) {
      _set(state.copyWith(
          radio: r,
          status: state.status == SensorStatus.radioOff ? SensorStatus.idle : null));
      if (wasOff && _wantConnected && state.deviceId != null) _scheduleRetry(now: true);
    } else {
      _teardownLink();
      _set(state.copyWith(radio: r, status: SensorStatus.radioOff, clearLive: true));
    }
  }

  Future<bool> turnRadioOn() async {
    try {
      return await _link.turnRadioOn();
    } catch (_) {
      return false;
    }
  }

  // ---------------- scanning ----------------
  Future<void> startScan({Duration duration = const Duration(seconds: 12)}) async {
    if (state.radio != RadioState.on) return;
    await stopScan();
    _set(state.copyWith(
        status: state.streaming ? null : SensorStatus.scanning,
        found: const [],
        clearError: true));
    _scanSub = _link.scanResults.listen((d) {
      final list = [...state.found.where((f) => f.id != d.id), d]
        ..sort((a, b) => (b.rssi ?? -999).compareTo(a.rssi ?? -999));
      _set(state.copyWith(found: list));
    });
    try {
      await _link.startScan();
      _scanTimer = Timer(duration, stopScan);
    } catch (e) {
      await stopScan();
      _set(state.copyWith(error: 'Scan failed: $e'));
    }
  }

  Future<void> stopScan() async {
    _scanTimer?.cancel();
    await _scanSub?.cancel();
    _scanSub = null;
    if (state.status == SensorStatus.scanning) {
      _set(state.copyWith(status: SensorStatus.idle));
    }
    try {
      await _link.stopScan();
    } catch (_) {}
  }

  bool get isScanning => _scanSub != null;

  // ---------------- connection ----------------
  Future<void> connect(String id, {String? name}) async {
    await stopScan();
    if (state.deviceId != null && state.deviceId != id) await disconnect();
    _wantConnected = true;
    _retryTimer?.cancel();
    final attempt = ++_attempt;
    _set(state.copyWith(
        status: state.status == SensorStatus.reconnecting
            ? SensorStatus.reconnecting
            : SensorStatus.connecting,
        deviceId: id,
        deviceName: name ?? state.deviceName,
        clearError: true));
    try {
      await _link.connect(id, timeout: const Duration(seconds: 15));
      if (attempt != _attempt) return;
      final tx = await _link.openTx(id);
      if (attempt != _attempt) return;
      parser
        ..reset()
        ..battery = null;
      _history.clear();
      _connSub = _link.connectionChanges(id).listen((up) {
        if (!up) _onLinkLost();
      });
      _txSub = tx.listen(_onPacket, onError: (_) => _onLinkLost());
      _retryIndex = 0;
      _uiTimer = Timer.periodic(const Duration(milliseconds: 100), (_) => _flushUi());
      final prefs = ref.read(sharedPrefsProvider);
      await prefs.setString(_kId, id);
      if (state.deviceName != null) await prefs.setString(_kName, state.deviceName!);
      _set(state.copyWith(status: SensorStatus.streaming, clearLive: true));
    } catch (e) {
      if (attempt != _attempt) return;
      _teardownLink();
      _set(state.copyWith(status: SensorStatus.reconnecting, error: _friendly(e)));
      _scheduleRetry();
    }
  }

  /// User-initiated disconnect: stops auto-reconnect but keeps the device remembered.
  Future<void> disconnect() async {
    _wantConnected = false;
    _attempt++;
    _retryTimer?.cancel();
    final id = state.deviceId;
    _teardownLink();
    _set(state.copyWith(status: SensorStatus.idle, clearLive: true, clearError: true));
    if (id != null) {
      try {
        await _link.disconnect(id);
      } catch (_) {}
    }
  }

  /// Disconnects and forgets the remembered device.
  Future<void> forget() async {
    await disconnect();
    final prefs = ref.read(sharedPrefsProvider);
    await prefs.remove(_kId);
    await prefs.remove(_kName);
    _set(state.copyWith(clearDevice: true));
  }

  void _onLinkLost() {
    if (state.status != SensorStatus.streaming) return;
    _teardownLink();
    _set(state.copyWith(status: SensorStatus.reconnecting, clearLive: true));
    _scheduleRetry();
  }

  void _scheduleRetry({bool now = false}) {
    if (!_wantConnected || state.deviceId == null || state.radio != RadioState.on) return;
    _retryTimer?.cancel();
    final secs = now ? 0 : _backoff[_retryIndex.clamp(0, _backoff.length - 1)];
    _retryIndex++;
    _set(state.copyWith(status: SensorStatus.reconnecting));
    _retryTimer = Timer(retryDelay(secs), () {
      if (_wantConnected && state.deviceId != null) connect(state.deviceId!);
    });
  }

  void _teardownLink() {
    _txSub?.cancel();
    _connSub?.cancel();
    _uiTimer?.cancel();
    _txSub = null;
    _connSub = null;
  }

  // ---------------- data ----------------
  void _onPacket(Uint8List data) {
    final t = nowMicros;
    _raw.add((t, data));
    for (final s in parser.feed(data, t)) {
      _history.addLast(s);
      _samples.add(s);
    }
    final cutoff = t - historyWindow.inMicroseconds;
    while (_history.isNotEmpty && _history.first.tMicros < cutoff) {
      _history.removeFirst();
    }
    _dirty = true;
  }

  /// UI state is refreshed at most 10×/s regardless of the sensor rate.
  void _flushUi() {
    if (!_dirty) return;
    _dirty = false;
    final now = nowMicros;
    const window = 5000000;
    final recent = _history.where((s) => s.tMicros >= now - window).length;
    final span = _history.isEmpty ? 0 : now - _history.first.tMicros;
    final rate = span <= 0 ? 0.0 : recent / (span < window ? span : window) * 1e6;
    _set(state.copyWith(
      last: _history.isEmpty ? null : _history.last,
      rateHz: rate,
      lossRatio: parser.stats.lossRatio,
      packets: parser.stats.packets,
      format: parser.format,
      battery: parser.battery,
    ));
  }

  static String _friendly(Object e) {
    final s = '$e';
    if (s.contains('imeout')) return 'Sensor not found — is it on and nearby?';
    return s.length > 120 ? '${s.substring(0, 120)}…' : s;
  }

  void _set(SensorState s) {
    if (ref.mounted) state = s;
  }

  void _dispose() {
    _scanTimer?.cancel();
    _retryTimer?.cancel();
    _scanSub?.cancel();
    _radioSub?.cancel();
    _teardownLink();
    _samples.close();
    _raw.close();
  }
}

final sensorControllerProvider =
    NotifierProvider<SensorController, SensorState>(SensorController.new);
