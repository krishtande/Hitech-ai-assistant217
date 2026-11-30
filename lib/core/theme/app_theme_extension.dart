import 'package:material_ui/material_ui.dart';
import 'package:hitech/core/theme/app_palette.dart';
import 'package:hitech/core/theme/app_theme_id.dart';

/// Flutter ThemeExtension exposing HiTech luxury tokens with smooth cross-fade lerping.
class AppThemeExtension extends ThemeExtension<AppThemeExtension> {
  final AppThemeId themeId;
  final Brightness brightness;
  final Color bg;
  final Color surface;
  final Color surfaceHigh;
  final Color glassFill;
  final Color primary;
  final Color secondary;
  final Color glowColor;
  final List<Color> orbColors;
  final Color border;
  final Color borderMuted;
  final Color text;
  final Color mutedText;
  final Color success;
  final Color warning;
  final Color error;
  final LinearGradient brandGradient;
  final LinearGradient subtleSurfaceGradient;

  const AppThemeExtension({
    required this.themeId,
    required this.brightness,
    required this.bg,
    required this.surface,
    required this.surfaceHigh,
    required this.glassFill,
    required this.primary,
    required this.secondary,
    required this.glowColor,
    required this.orbColors,
    required this.border,
    required this.borderMuted,
    required this.text,
    required this.mutedText,
    required this.success,
    required this.warning,
    required this.error,
    required this.brandGradient,
    required this.subtleSurfaceGradient,
  });

  /// Convenience helper to check if this theme extension is dark mode.
  bool get isDark => brightness == Brightness.dark;

  factory AppThemeExtension.fromPalette(AppPalette palette) {
    return AppThemeExtension(
      themeId: palette.themeId,
      brightness: palette.brightness,
      bg: palette.bg,
      surface: palette.surface,
      surfaceHigh: palette.surfaceHigh,
      glassFill: palette.glassFill,
      primary: palette.primary,
      secondary: palette.secondary,
      glowColor: palette.glowColor,
      orbColors: palette.orbColors,
      border: palette.border,
      borderMuted: palette.borderMuted,
      text: palette.text,
      mutedText: palette.mutedText,
      success: palette.success,
      warning: palette.warning,
      error: palette.error,
      brandGradient: palette.brandGradient,
      subtleSurfaceGradient: palette.subtleSurfaceGradient,
    );
  }

  @override
  ThemeExtension<AppThemeExtension> copyWith({
    AppThemeId? themeId,
    Brightness? brightness,
    Color? bg,
    Color? surface,
    Color? surfaceHigh,
    Color? glassFill,
    Color? primary,
    Color? secondary,
    Color? glowColor,
    List<Color>? orbColors,
    Color? border,
    Color? borderMuted,
    Color? text,
    Color? mutedText,
    Color? success,
    Color? warning,
    Color? error,
    LinearGradient? brandGradient,
    LinearGradient? subtleSurfaceGradient,
  }) {
    return AppThemeExtension(
      themeId: themeId ?? this.themeId,
      brightness: brightness ?? this.brightness,
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surfaceHigh: surfaceHigh ?? this.surfaceHigh,
      glassFill: glassFill ?? this.glassFill,
      primary: primary ?? this.primary,
      secondary: secondary ?? this.secondary,
      glowColor: glowColor ?? this.glowColor,
      orbColors: orbColors ?? this.orbColors,
      border: border ?? this.border,
      borderMuted: borderMuted ?? this.borderMuted,
      text: text ?? this.text,
      mutedText: mutedText ?? this.mutedText,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      error: error ?? this.error,
      brandGradient: brandGradient ?? this.brandGradient,
      subtleSurfaceGradient: subtleSurfaceGradient ?? this.subtleSurfaceGradient,
    );
  }

  @override
  ThemeExtension<AppThemeExtension> lerp(
    covariant ThemeExtension<AppThemeExtension>? other,
    double t,
  ) {
    if (other is! AppThemeExtension) return this;

    final lerpedOrb = <Color>[];
    for (int i = 0; i < orbColors.length; i++) {
      final oOther = i < other.orbColors.length ? other.orbColors[i] : other.orbColors.last;
      lerpedOrb.add(Color.lerp(orbColors[i], oOther, t)!);
    }

    final pLerp = Color.lerp(primary, other.primary, t)!;
    final sLerp = Color.lerp(secondary, other.secondary, t)!;

    return AppThemeExtension(
      themeId: t < 0.5 ? themeId : other.themeId,
      brightness: t < 0.5 ? brightness : other.brightness,
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceHigh: Color.lerp(surfaceHigh, other.surfaceHigh, t)!,
      glassFill: Color.lerp(glassFill, other.glassFill, t)!,
      primary: pLerp,
      secondary: sLerp,
      glowColor: Color.lerp(glowColor, other.glowColor, t)!,
      orbColors: lerpedOrb,
      border: Color.lerp(border, other.border, t)!,
      borderMuted: Color.lerp(borderMuted, other.borderMuted, t)!,
      text: Color.lerp(text, other.text, t)!,
      mutedText: Color.lerp(mutedText, other.mutedText, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      error: Color.lerp(error, other.error, t)!,
      brandGradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [pLerp, sLerp],
      ),
      subtleSurfaceGradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          pLerp.withValues(alpha: brightness == Brightness.dark ? 0.14 : 0.08),
          sLerp.withValues(alpha: brightness == Brightness.dark ? 0.05 : 0.03),
        ],
      ),
    );
  }
}

/// Extension helper on BuildContext to quickly access tokens
extension AppThemeContext on BuildContext {
  AppThemeExtension get appTheme =>
      Theme.of(this).extension<AppThemeExtension>() ??
      AppThemeExtension.fromPalette(
        AppPalette.forTheme(AppThemeId.auroraMidnight, Theme.of(this).brightness),
      );
}
