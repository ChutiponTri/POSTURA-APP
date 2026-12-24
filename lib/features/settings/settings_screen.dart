import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/theme_mode_provider.dart';
import '../../core/widgets/page_body.dart';
import '../auth/auth_controller.dart';
import '../orgs/org_card.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  // TODO(phase 2): move to a settings provider persisted in local DB.
  static const _delays = [3, 5, 10];
  int _delayIndex = 1;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final themeMode = ref.watch(themeModeProvider);

    final deviceCard = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Posture Sensor',
                      style: text.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Row(children: [
                    Icon(Icons.circle, size: 10, color: scheme.outline),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text('Not connected',
                          overflow: TextOverflow.ellipsis,
                          style: text.labelLarge
                              ?.copyWith(color: scheme.onSurfaceVariant)),
                    ),
                  ]),
                ],
              ),
            ),
            const Caption('Firmware\n—'),
          ]),
          const SizedBox(height: 20),
          const Caption('Battery life'),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(value: 0, minHeight: 10),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            // TODO(phase 1): BLE scan sheet (SmartHealth-* devices, NUS).
            onPressed: () {},
            icon: const Icon(Icons.bluetooth_searching),
            label: const Text('Scan for devices'),
          ),
        ],
      ),
    );

    final calibrate = FilledButton(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      onPressed: null, // enabled once a device is streaming
      child: Column(children: [
        Text('Calibrate Neutral Posture',
            style: text.titleLarge?.copyWith(
                fontWeight: FontWeight.w700, color: scheme.onPrimary)),
        const SizedBox(height: 4),
        Text('Sit straight and tap to set your neutral position',
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: scheme.onPrimary)),
      ]),
    );

    final alerts = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.timer_outlined, color: scheme.primary),
            const SizedBox(width: 12),
            Expanded(child: Text('Warning Delay', style: text.titleMedium)),
            Chip(label: Text('${_delays[_delayIndex]} sec')),
          ]),
          Slider(
            value: _delayIndex.toDouble(),
            max: (_delays.length - 1).toDouble(),
            divisions: _delays.length - 1,
            onChanged: (v) => setState(() => _delayIndex = v.round()),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [for (final d in _delays) Text('$d sec')],
          ),
        ],
      ),
    );

    final appearance = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.palette_outlined, color: scheme.primary),
            const SizedBox(width: 12),
            Text('Appearance', style: text.titleMedium),
          ]),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(
                    value: ThemeMode.system,
                    icon: Icon(Icons.brightness_auto),
                    label: Text('System')),
                ButtonSegment(
                    value: ThemeMode.light,
                    icon: Icon(Icons.light_mode),
                    label: Text('Light')),
                ButtonSegment(
                    value: ThemeMode.dark,
                    icon: Icon(Icons.dark_mode),
                    label: Text('Dark')),
              ],
              selected: {themeMode},
              onSelectionChanged: (s) =>
                  ref.read(themeModeProvider.notifier).set(s.first),
            ),
          ),
        ],
      ),
    );

    return PageBody(
      title: 'Device & Settings',
      children: [
        ResponsiveGrid(
          maxColumns: 2,
          children: [
            deviceCard,
            Column(children: [
              SizedBox(width: double.infinity, child: calibrate),
              const SizedBox(height: 16),
              alerts,
            ]),
          ],
        ),
        const SizedBox(height: 24),
        const Caption('Preferences'),
        const SizedBox(height: 12),
        ResponsiveGrid(
            maxColumns: 2,
            children: [const _AccountCard(), const OrgCard(), appearance]),
      ],
    );
  }
}

class _AccountCard extends ConsumerWidget {
  const _AccountCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    final (icon, status, color) = switch (auth.mode) {
      AuthMode.online => (Icons.cloud_done_outlined, 'Online · syncing', scheme.primary),
      AuthMode.offline => (
          Icons.cloud_off_outlined,
          'Offline · will sync when back online',
          scheme.tertiary
        ),
      AuthMode.localOnly => (
          Icons.phone_android,
          'Local only · cloud not configured',
          scheme.onSurfaceVariant
        ),
      AuthMode.signedOut => (Icons.person_off_outlined, 'Signed out', scheme.outline),
    };

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.account_circle_outlined, color: scheme.primary),
            const SizedBox(width: 12),
            Expanded(child: Text('Account', style: text.titleMedium)),
          ]),
          const SizedBox(height: 12),
          if (auth.email != null)
            Text(auth.email!,
                style: text.bodyLarge, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 4),
          Row(children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 6),
            Expanded(
              child: Text(status,
                  style: text.labelLarge?.copyWith(color: color),
                  overflow: TextOverflow.ellipsis),
            ),
          ]),
          if (auth.mode == AuthMode.online || auth.mode == AuthMode.offline) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: const Text('Sign out?'),
                    content: const Text(
                        'Data that has not synced yet stays on this device '
                        'and will upload after you sign in again.'),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(c, false),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: () => Navigator.pop(c, true),
                          child: const Text('Sign out')),
                    ],
                  ),
                );
                if (ok == true) {
                  await ref.read(authControllerProvider.notifier).signOut();
                }
              },
            ),
          ],
        ],
      ),
    );
  }
}
