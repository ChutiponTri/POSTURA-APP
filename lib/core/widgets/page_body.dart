import 'package:flutter/material.dart';

import '../layout/breakpoints.dart';

/// Scrollable page body with consistent padding and a max content width,
/// so screens look right on phones and iPads in both orientations.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children, this.title});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final compact = context.windowSize == WindowSize.compact;
    final pad = compact ? 16.0 : 24.0;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(pad, 8, pad, pad + 16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: kMaxContentWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (title != null) ...[
                  Text(
                    title!,
                    style: Theme.of(context)
                        .textTheme
                        .headlineMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 16),
                ],
                ...children,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Lays children out in 1-3 equal columns depending on available width.
class ResponsiveGrid extends StatelessWidget {
  const ResponsiveGrid({
    super.key,
    required this.children,
    this.spacing = 16,
    this.maxColumns = 3,
  });

  final List<Widget> children;
  final double spacing;
  final int maxColumns;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final cols = columnsFor(c.maxWidth).clamp(1, maxColumns);
      final itemW = (c.maxWidth - spacing * (cols - 1)) / cols;
      return Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children: [for (final w in children) SizedBox(width: itemW, child: w)],
      );
    });
  }
}

/// Rounded surface card used throughout (matches refimg cards).
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.accent,
  });

  final Widget child;
  final EdgeInsets padding;

  /// Optional coloured left border, like "Coach Insight" / "Ergonomic tip".
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: accent == null
              ? null
              : Border(left: BorderSide(color: accent!, width: 4)),
        ),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Small uppercase caption, e.g. "WEEKLY AVERAGE".
class Caption extends StatelessWidget {
  const Caption(this.text, {super.key, this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
        text.toUpperCase(),
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              letterSpacing: 1.4,
              fontWeight: FontWeight.w600,
              color: color ?? Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      );
}
