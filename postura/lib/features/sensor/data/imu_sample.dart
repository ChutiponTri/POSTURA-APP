import 'dart:math' as math;

/// One accelerometer (+ optional gyro) reading from the pendant.
///
/// Accel is in g, gyro in °/s. [tMicros] is a monotonic arrival/sample time
/// (microseconds since the link started) — use it for filter dt, never wall
/// clock. [at] is wall-clock time for display/CSV.
class ImuSample {
  const ImuSample({
    required this.tMicros,
    required this.at,
    required this.ax,
    required this.ay,
    required this.az,
    this.azEstimated = false,
    this.gx,
    this.gy,
    this.gz,
    this.seq,
  });

  final int tMicros;
  final DateTime at;
  final double ax, ay, az;

  /// True when AZ was rebuilt from AX/AY (legacy firmware truncates AZ).
  final bool azEstimated;
  final double? gx, gy, gz;
  final int? seq;

  bool get hasGyro => gx != null;

  double get magnitude => math.sqrt(ax * ax + ay * ay + az * az);

  /// Angle (°) between the measured gravity vector and the sensor's +Z axis.
  double get tiltFromZ =>
      math.acos((az / (magnitude == 0 ? 1 : magnitude)).clamp(-1.0, 1.0)) *
      180 /
      math.pi;

  @override
  String toString() =>
      'ImuSample(t=$tMicros, ax=$ax, ay=$ay, az=$az${azEstimated ? '~' : ''})';
}

/// Wire formats the parser understands (see docs/BLE_PROTOCOL.md).
enum SensorFormat { unknown, legacyAscii, binaryV1 }
