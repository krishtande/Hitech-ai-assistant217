import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/theme/app_palette.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/core/theme/app_theme_id.dart';

/// Complete Obsidian Dark Glassmorphic Theme Engine for HiTech
class AppTheme {
  // Photo-inspired luxury tokens
  static const Color obsidianBackground = Color(0xFF0D0F15);
  static const Color obsidianSurface = Color(0xFF141722);
  static const Color glassSurface = Color(0x331E2333);
  static const Color glassBorder = Color(0x1FFFFFFF);
  static const Color accentOrange = Color(0xFFFF6E1A);
  static const Color accentAmber = Color(0xFFFF9E2C);
  static const Color textMain = Color(0xFFF3F4F6);
  static const Color textMuted = Color(0xFF8E95A5);

  static List<String>? _cachedDevanagariFallback;

  /// Shared font fallback list ensuring Devanagari (Hindi) renders cleanly across Web/Desktop/Mobile.
  static List<String> get devanagariFallback {
    if (_cachedDevanagariFallback != null) return _cachedDevanagariFallback!;
    String? devanagariFamily;
    if (GoogleFonts.config.allowRuntimeFetching) {
      try {
        devanagariFamily = GoogleFonts.notoSansDevanagari().fontFamily;
      } catch (_) {}
    }
    _cachedDevanagariFallback = <String>[
      if (devanagariFamily != null) devanagariFamily,
      'Noto Sans Devanagari',
      'Nirmala UI',
      'Mangal',
    ];
    return _cachedDevanagariFallback!;
  }

  /// Appends [devanagariFallback] to any [TextStyle] so Hindi glyphs never render as missing boxes.
  static TextStyle withDevanagariFallback(TextStyle style) {
    final existing = style.fontFamilyFallback ?? const <String>[];
    return style.copyWith(fontFamilyFallback: [...existing, ...devanagariFallback]);
  }

  /// Builds a ThemeData fully wired with HiTech's 16 luxury palettes and AppThemeExtension
  static ThemeData buildTheme(
    AppThemeId themeId,
    Brightness brightness, {
    double accentIntensity = 1.0,
    bool personaTint = true,
    String selectedPersona = 'Executive Advisor',
    TextTheme? textThemeOverride,
  }) {
    var palette = AppPalette.forTheme(themeId, brightness);
    palette = palette.withIntensity(accentIntensity);
    if (personaTint) {
      palette = palette.withPersona(selectedPersona);
    }

    final isDark = brightness == Brightness.dark;
    final onPrimaryColor =
        ThemeData.estimateBrightnessForColor(palette.primary) == Brightness.dark
            ? Colors.white
            : const Color(0xFF0F172A);
    final extension = AppThemeExtension.fromPalette(palette);

    final baseTextTheme = textThemeOverride ?? GoogleFonts.interTextTheme(
      isDark ? ThemeData.dark().textTheme : ThemeData.light().textTheme,
    );

    TextStyle? withFallback(TextStyle? s) {
      if (s == null) return null;
      return withDevanagariFallback(s);
    }

    final resolvedTextTheme = baseTextTheme.copyWith(
      displayLarge: withFallback(baseTextTheme.displayLarge),
      displayMedium: withFallback(baseTextTheme.displayMedium),
      displaySmall: withFallback(baseTextTheme.displaySmall),
      headlineLarge: withFallback(baseTextTheme.headlineLarge),
      headlineMedium: withFallback(baseTextTheme.headlineMedium),
      headlineSmall: withFallback(baseTextTheme.headlineSmall),
      titleLarge: withFallback(baseTextTheme.titleLarge),
      titleMedium: withFallback(baseTextTheme.titleMedium),
      titleSmall: withFallback(baseTextTheme.titleSmall),
      bodyLarge: withFallback(baseTextTheme.bodyLarge),
      bodyMedium: withFallback(baseTextTheme.bodyMedium),
      bodySmall: withFallback(baseTextTheme.bodySmall),
      labelLarge: withFallback(baseTextTheme.labelLarge),
      labelMedium: withFallback(baseTextTheme.labelMedium),
      labelSmall: withFallback(baseTextTheme.labelSmall),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: palette.bg,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: palette.primary,
        onPrimary: onPrimaryColor,
        secondary: palette.secondary,
        onSecondary: Colors.white,
        error: palette.error,
        onError: Colors.white,
        surface: palette.surface,
        onSurface: palette.text,
      ),
      extensions: [extension],
      textTheme: resolvedTextTheme.apply(
        bodyColor: palette.text,
        displayColor: palette.text,
      ),
      cardTheme: CardThemeData(
        color: palette.glassFill,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: palette.border, width: 1),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: palette.text,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: palette.primary,
          foregroundColor: onPrimaryColor,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surfaceHigh,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: palette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: palette.primary, width: 1.5),
        ),
        hintStyle: TextStyle(color: palette.mutedText, fontSize: 14),
      ),
    );
  }

  static ThemeData get darkTheme => buildTheme(AppThemeId.auroraMidnight, Brightness.dark);
  static ThemeData get lightTheme => buildTheme(AppThemeId.auroraMidnight, Brightness.light);
}
