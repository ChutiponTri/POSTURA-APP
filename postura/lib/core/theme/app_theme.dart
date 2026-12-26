import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/material.dart';

/// Brand colours taken from the refimg/ screenshots (dark charcoal + cyan,
/// coral-red for bad posture). Light mode uses a deeper teal so text on white
/// keeps enough contrast.
abstract final class AppColors {
  static const cyan = Color(0xFF00E5F0);
  static const tealDeep = Color(0xFF00838F);
  static const coral = Color(0xFFF26B6B);
  static const coralDeep = Color(0xFFD64545);
  static const amber = Color(0xFFFFB547);

  static const darkScaffold = Color(0xFF111316);
  static const darkSurface = Color(0xFF1B1E23);
  static const lightScaffold = Color(0xFFF4F7F8);
}

/// Posture-state colours that are not part of the Material scheme.
@immutable
class PostureColors extends ThemeExtension<PostureColors> {
  const PostureColors({
    required this.good,
    required this.warning,
    required this.bad,
    required this.track,
  });

  final Color good;
  final Color warning;
  final Color bad;
  final Color track; // empty part of ring gauges / bars

  static const dark = PostureColors(
    good: AppColors.cyan,
    warning: AppColors.amber,
    bad: AppColors.coral,
    track: Color(0xFF2A2E34),
  );

  static const light = PostureColors(
    good: AppColors.tealDeep,
    warning: Color(0xFFE08A00),
    bad: AppColors.coralDeep,
    track: Color(0xFFDDE3E6),
  );

  @override
  PostureColors copyWith({Color? good, Color? warning, Color? bad, Color? track}) =>
      PostureColors(
        good: good ?? this.good,
        warning: warning ?? this.warning,
        bad: bad ?? this.bad,
        track: track ?? this.track,
      );

  @override
  PostureColors lerp(PostureColors? other, double t) {
    if (other == null) return this;
    return PostureColors(
      good: Color.lerp(good, other.good, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      bad: Color.lerp(bad, other.bad, t)!,
      track: Color.lerp(track, other.track, t)!,
    );
  }
}

extension PostureColorsX on BuildContext {
  PostureColors get postureColors => Theme.of(this).extension<PostureColors>()!;
}

abstract final class AppTheme {
  static const _subThemes = FlexSubThemesData(
    cardRadius: 20,
    defaultRadius: 16,
    inputDecoratorRadius: 14,
    chipRadius: 24,
    navigationBarIndicatorRadius: 12,
    navigationRailIndicatorRadius: 12,
    segmentedButtonRadius: 14,
    sliderTrackHeight: 6,
    navigationBarLabelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
  );

  static ThemeData light() {
    final base = FlexThemeData.light(
      colors: const FlexSchemeColor(
        primary: AppColors.tealDeep,
        primaryContainer: Color(0xFFB2EBF2),
        secondary: AppColors.tealDeep,
        secondaryContainer: Color(0xFFCCF5F7),
        tertiary: AppColors.coralDeep,
        tertiaryContainer: Color(0xFFFFDAD6),
        error: AppColors.coralDeep,
      ),
      surfaceMode: FlexSurfaceMode.levelSurfacesLowScaffold,
      blendLevel: 2,
      subThemesData: _subThemes,
      visualDensity: FlexColorScheme.comfortablePlatformDensity,
    );
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.lightScaffold,
      extensions: const [PostureColors.light],
    );
  }

  static ThemeData dark() {
    final base = FlexThemeData.dark(
      colors: const FlexSchemeColor(
        primary: AppColors.cyan,
        primaryContainer: Color(0xFF004F55),
        secondary: AppColors.cyan,
        secondaryContainer: Color(0xFF0E3A3E),
        tertiary: AppColors.coral,
        tertiaryContainer: Color(0xFF4A1F22),
        error: AppColors.coral,
      ),
      surfaceMode: FlexSurfaceMode.levelSurfacesLowScaffold,
      blendLevel: 4,
      subThemesData: _subThemes,
      visualDensity: FlexColorScheme.comfortablePlatformDensity,
    );
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.darkScaffold,
      cardTheme: base.cardTheme.copyWith(color: AppColors.darkSurface),
      extensions: const [PostureColors.dark],
    );
  }
}
