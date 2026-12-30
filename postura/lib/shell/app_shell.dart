import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/history/pendant_recorder.dart';
import '../features/sensor/sensor_controller.dart';
import 'package:go_router/go_router.dart';

import '../core/layout/breakpoints.dart';

class _Dest {
  const _Dest(this.label, this.icon, this.selectedIcon);
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const _destinations = [
  _Dest('Dashboard', Icons.grid_view_outlined, Icons.grid_view_rounded),
  _Dest('Trends', Icons.insights_outlined, Icons.insights),
  _Dest('Coach', Icons.psychology_outlined, Icons.psychology),
  _Dest('Settings', Icons.settings_outlined, Icons.settings),
];

/// Responsive navigation shell:
/// - compact (phone portrait): top app bar + bottom NavigationBar
/// - medium/expanded (phone landscape, iPad): NavigationRail on the left
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _go(int i) => navigationShell.goBranch(
        i,
        initialLocation: i == navigationShell.currentIndex,
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // copies pendant stats/events into the local history DB while the app runs (after sign-in + consent)
    ref.watch(pendantRecorderProvider);
    final size = context.windowSize;
    final appBar = _PosturaAppBar();

    if (size == WindowSize.compact) {
      return Scaffold(
        appBar: appBar,
        body: navigationShell,
        bottomNavigationBar: NavigationBar(
          selectedIndex: navigationShell.currentIndex,
          onDestinationSelected: _go,
          destinations: [
            for (final d in _destinations)
              NavigationDestination(
                icon: Icon(d.icon),
                selectedIcon: Icon(d.selectedIcon),
                label: d.label,
              ),
          ],
        ),
      );
    }

    final extended = size == WindowSize.expanded &&
        MediaQuery.sizeOf(context).width >= 1100;
    return Scaffold(
      appBar: appBar,
      body: SafeArea(
        top: false,
        bottom: false,
        child: Row(
          children: [
            NavigationRail(
              selectedIndex: navigationShell.currentIndex,
              onDestinationSelected: _go,
              extended: extended,
              labelType: extended
                  ? NavigationRailLabelType.none
                  : NavigationRailLabelType.all,
              groupAlignment: -0.85,
              destinations: [
                for (final d in _destinations)
                  NavigationRailDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon),
                    label: Text(d.label),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: navigationShell),
          ],
        ),
      ),
    );
  }
}

final deviceConnectedProvider =
    Provider<bool>((ref) => ref.watch(sensorControllerProvider.select((s) => s.streaming)));

class _PosturaAppBar extends ConsumerWidget implements PreferredSizeWidget {
  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final connected = ref.watch(deviceConnectedProvider);
    return AppBar(
      toolbarHeight: 64,
      titleSpacing: 16,
      title: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: scheme.primaryContainer,
            child: Icon(Icons.person, color: scheme.onPrimaryContainer),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Postura',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle,
                      size: 8,
                      color: connected ? scheme.primary : scheme.outline),
                  const SizedBox(width: 6),
                  Text(
                    connected ? 'CONNECTED' : 'NO DEVICE',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          letterSpacing: 1.2,
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Device',
          icon: Icon(Icons.sensors, color: scheme.primary),
          onPressed: () => context.go('/settings'),
        ),
        const SizedBox(width: 8),
      ],
    );
  }
}
