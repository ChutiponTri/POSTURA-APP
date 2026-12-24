import 'package:flutter/widgets.dart';

/// Material 3 window size classes, used for phone/iPad in portrait and landscape.
///
/// compact  < 600  : phone portrait            -> bottom NavigationBar, 1 column
/// medium   < 840  : phone landscape, iPad split, small iPad portrait -> rail, 2 columns
/// expanded >= 840 : iPad portrait/landscape   -> extended rail, 2-3 columns
enum WindowSize { compact, medium, expanded }

extension WindowSizeX on BuildContext {
  WindowSize get windowSize {
    final w = MediaQuery.sizeOf(this).width;
    if (w < 600) return WindowSize.compact;
    if (w < 840) return WindowSize.medium;
    return WindowSize.expanded;
  }
}

/// Max width for page content so cards don't stretch absurdly on wide iPads.
const double kMaxContentWidth = 1200;

/// Number of grid columns for a given available width.
int columnsFor(double width) {
  if (width >= 1000) return 3;
  if (width >= 560) return 2;
  return 1;
}
