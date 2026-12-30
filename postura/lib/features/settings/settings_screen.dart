import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/theme_mode_provider.dart';
import '../../core/widgets/page_body.dart';
import '../auth/auth_controller.dart';
import '../history/export.dart';
import '../history/history_providers.dart';
import '../history/history_repository.dart';
import '../orgs/org_card.dart';
import '../profile/persona.dart';
import '../sensor/data/pendant_protocol.dart';
import '../sensor/sensor_card.dart';
import '../sensor/sensor_controller.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _calibrating = false;

  Future<void> _calibrate() async {
    setState(() => _calibrating = true);
    final err = await ref.read(sensorControllerProvider.notifier).calibrate();
    if (!mounted) return;
    setState(() => _calibrating = false);
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err ?? 'Neutral posture saved on the pendant')));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final themeMode = ref.watch(themeModeProvider);
    final sensor = ref.watch(sensorControllerProvider);

    const deviceCard = SensorCard();

    final calibrate = FilledButton(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      onPressed: sensor.configurable && !_calibrating ? _calibrate : null,
      child: Column(children: [
        Text('Calibrate Neutral Posture',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: text.titleLarge?.fontSize, fontWeight: FontWeight.w700)), // colour from button
        const SizedBox(height: 4),
        Text(
            sensor.configurable
                ? 'Sit straight, hold still and tap to set your neutral position'
                : 'Connect the pendant to calibrate',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: text.bodyMedium?.fontSize)),
      ]),
    );

    final cfg = sensor.pendantCfg;
    final preset = cfg == null ? null : PendantCfg.presetOf(cfg);
    String summary() {
      if (cfg == null) return 'Connect the pendant to view and change alert settings';
      if (cfg['en'] == 0) return 'Vibration alerts off';
      final rep = cfg['repeat'] == 0 ? 'once' : 'every ${cfg['repeat']} s (max ${cfg['maxrep']})';
      return 'Slouch > ${cfg['slouch']}° for ${cfg['grace']} s → buzz, then $rep';
    }

    final alerts = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.vibration, color: scheme.primary),
            const SizedBox(width: 12),
            Expanded(child: Text('Posture alerts', style: text.titleMedium)),
            if (cfg != null) Chip(label: Text(preset ?? 'Custom')),
          ]),
          const SizedBox(height: 8),
          Text(summary(), style: text.bodyMedium),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.tune),
            label: const Text('Adjust thresholds & vibration'),
            onPressed: () => context.go('/settings/alerts'),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Smart warnings'),
            subtitle: const Text('Heads-up on the dashboard at the hours you usually slouch'),
            value: ref.watch(smartWarningsProvider),
            onChanged: (v) => ref.read(smartWarningsProvider.notifier).set(v),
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
            children: [const _AccountCard(), const PersonaCard(), const OrgCard(), appearance, const _DataCard()]),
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

class _DataCard extends ConsumerWidget {
  const _DataCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.storage_outlined, color: scheme.primary),
          const SizedBox(width: 12),
          Expanded(child: Text('Your data', style: text.titleMedium)),
        ]),
        const SizedBox(height: 8),
        Text('Posture history is stored on this device. Export it as CSV files (open in Excel).',
            style: text.bodyMedium),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          icon: const Icon(Icons.file_download_outlined),
          label: const Text('Export CSV'),
          onPressed: () async {
            final messenger = ScaffoldMessenger.of(context);
            try {
              final path = await exportHistoryCsv(ref.read(historyRepositoryProvider));
              messenger.showSnackBar(SnackBar(content: Text('Exported to $path')));
            } catch (e) {
              messenger.showSnackBar(SnackBar(content: Text('Export failed: $e')));
            }
          },
        ),
      ]),
    );
  }
}
