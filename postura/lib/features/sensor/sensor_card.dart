import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/page_body.dart';
import 'data/imu_sample.dart';
import 'data/sensor_link.dart';
import 'sensor_controller.dart';

/// Human label + colour for the current link status.
(String, Color) sensorStatusLabel(SensorState s, ColorScheme scheme) =>
    switch (s.status) {
      SensorStatus.streaming => ('Connected · ${s.rateHz.toStringAsFixed(1)} Hz', scheme.primary),
      SensorStatus.connecting => ('Connecting…', scheme.tertiary),
      SensorStatus.reconnecting => ('Reconnecting…', scheme.tertiary),
      SensorStatus.scanning => ('Scanning…', scheme.tertiary),
      SensorStatus.radioOff => (
          switch (s.radio) {
            RadioState.unsupported => 'Bluetooth not available',
            RadioState.unauthorized => 'Bluetooth permission needed',
            _ => 'Bluetooth is off',
          },
          scheme.error
        ),
      SensorStatus.idle =>
        (s.deviceId == null ? 'Not connected' : 'Disconnected', scheme.outline),
    };

/// Settings → device card: status, battery, scan / disconnect / debug.
class SensorCard extends ConsumerWidget {
  const SensorCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sensorControllerProvider);
    final ctl = ref.read(sensorControllerProvider.notifier);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final (label, color) = sensorStatusLabel(s, scheme);
    final busy = s.status == SensorStatus.connecting ||
        s.status == SensorStatus.reconnecting;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.deviceName ?? 'Posture Sensor',
                      overflow: TextOverflow.ellipsis,
                      style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Row(children: [
                    Icon(Icons.circle, size: 10, color: color),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(label,
                          overflow: TextOverflow.ellipsis,
                          style: text.labelLarge?.copyWith(color: scheme.onSurfaceVariant)),
                    ),
                  ]),
                ],
              ),
            ),
            Caption('Format\n${switch (s.format) {
              SensorFormat.legacyAscii => 'ASCII',
              SensorFormat.binaryV1 => 'v1',
              SensorFormat.unknown => '—',
            }}'),
          ]),
          if (s.error != null) ...[
            const SizedBox(height: 8),
            Text(s.error!, style: text.bodySmall?.copyWith(color: scheme.error)),
          ],
          const SizedBox(height: 20),
          Caption(s.batteryNotMeasured
              ? 'Battery · not measured on this board'
              : s.battery == null
                  ? 'Battery · not reported'
                  : 'Battery · ${s.battery}%${s.posture?.lowBattery == true ? ' · low' : ''}'),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
                value: busy && s.battery == null ? null : (s.battery ?? 0) / 100,
                minHeight: 10),
          ),
          const SizedBox(height: 20),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (s.status == SensorStatus.radioOff && s.radio == RadioState.off)
              FilledButton.tonalIcon(
                onPressed: ctl.turnRadioOn,
                icon: const Icon(Icons.bluetooth),
                label: const Text('Turn on Bluetooth'),
              )
            else if (s.streaming || busy)
              OutlinedButton.icon(
                onPressed: ctl.disconnect,
                icon: const Icon(Icons.bluetooth_disabled),
                label: Text(busy ? 'Cancel' : 'Disconnect'),
              )
            else ...[
              OutlinedButton.icon(
                onPressed: s.radio == RadioState.on
                    ? () => showSensorScanSheet(context)
                    : null,
                icon: const Icon(Icons.bluetooth_searching),
                label: const Text('Scan for devices'),
              ),
              if (s.deviceId != null)
                TextButton(
                  onPressed: () => ctl.connect(s.deviceId!, name: s.deviceName),
                  child: const Text('Reconnect'),
                ),
            ],
            TextButton.icon(
              onPressed: () => context.go('/settings/sensor'),
              icon: const Icon(Icons.monitor_heart_outlined),
              label: const Text('Live data'),
            ),
          ]),
        ],
      ),
    );
  }
}

Future<void> showSensorScanSheet(BuildContext context) {
  final container = ProviderScope.containerOf(context, listen: false);
  container.read(sensorControllerProvider.notifier).startScan();
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => const _ScanSheet(),
  ).whenComplete(() => container.read(sensorControllerProvider.notifier).stopScan());
}

class _ScanSheet extends ConsumerWidget {
  const _ScanSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sensorControllerProvider);
    final ctl = ref.read(sensorControllerProvider.notifier);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final scanning = ctl.isScanning;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(child: Text('Nearby sensors', style: text.titleLarge)),
                if (scanning)
                  const SizedBox.square(
                      dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                else
                  TextButton(onPressed: ctl.startScan, child: const Text('Scan again')),
              ]),
              const SizedBox(height: 4),
              Text('Looking for “${Nus.namePrefix}…” devices. Wake the pendant if it sleeps; '
                  'it can only be connected to one phone at a time.',
                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
              const SizedBox(height: 12),
              if (s.found.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(scanning ? 'Searching…' : 'No sensors found.',
                      textAlign: TextAlign.center, style: text.bodyMedium),
                )
              else
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final d in s.found)
                        ListTile(
                          leading: Icon(Icons.sensors, color: scheme.primary),
                          title: Text(d.name, overflow: TextOverflow.ellipsis),
                          subtitle: Text(d.id, overflow: TextOverflow.ellipsis),
                          trailing: d.rssi == null ? null : Text('${d.rssi} dBm'),
                          onTap: () {
                            ctl.connect(d.id, name: d.name);
                            Navigator.pop(context);
                          },
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
