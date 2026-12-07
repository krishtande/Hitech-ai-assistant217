import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:hitech/core/theme/app_theme_id.dart';

/// Complete token definition and color palette for a HiTech theme.
class AppPalette {
  final AppThemeId themeId;
  final Brightness brightness;

  // Backgrounds & Surfaces
  final Color bg;
  final Color surface;
  final Color surfaceHigh;
  final Color glassFill;

  // Accents
  final Color primary;
  final Color secondary;
  final Color glowColor;
  final List<Color> orbColors;

  // Borders
  final Color border;
  final Color borderMuted;

  // Typography
  final Color text;
  final Color mutedText;

  // Semantics
  final Color success;
  final Color warning;
  final Color error;

  const AppPalette({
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
  });

  bool get isDark => brightness == Brightness.dark;

  /// Primary -> Secondary brand gradient (135° diagonal: top-left to bottom-right)
  LinearGradient get brandGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [primary, secondary],
      );

  /// Subtle translucent surface gradient for message bubbles and cards
  LinearGradient get subtleSurfaceGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          primary.withValues(alpha: isDark ? 0.14 : 0.08),
          secondary.withValues(alpha: isDark ? 0.05 : 0.03),
        ],
      );

  /// Scales glow and gradient strength based on user setting (0.8 subtle to 1.2 vivid)
  AppPalette withIntensity(double intensity) {
    final clamped = intensity.clamp(0.8, 1.2);
    return copyWith(
      glowColor: glowColor.withValues(alpha: (glowColor.a * clamped).clamp(0.0, 1.0)),
    );
  }

  /// Blends persona accent color with active theme palette so it never clashes
  AppPalette withPersona(String persona, {bool enabled = true}) {
    if (!enabled) return this;

    Color personaAccent;
    switch (persona.toLowerCase()) {
      case 'tech strategist':
        personaAccent = const Color(0xFF38BDF8); // Electric sky cyan
        break;
      case 'concise operator':
      case 'concise helper':
        personaAccent = const Color(0xFF34D399); // Crisp emerald
        break;
      case 'executive advisor':
      case 'friendly advisor':
      default:
        personaAccent = const Color(0xFFE2B755); // Warm amber
        break;
    }

    // Blend: 70% theme primary, 30% persona accent
    final blendedPrimary = Color.lerp(primary, personaAccent, 0.30)!;
    final blendedSecondary = Color.lerp(secondary, personaAccent, 0.20)!;
    final blendedOrb = [
      Color.lerp(orbColors.first, personaAccent, 0.35)!,
      Color.lerp(orbColors.last, blendedSecondary, 0.25)!,
    ];

    return copyWith(
      primary: blendedPrimary,
      secondary: blendedSecondary,
      orbColors: blendedOrb,
      glowColor: Color.lerp(glowColor, personaAccent, 0.25)!,
    );
  }

  AppPalette copyWith({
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
  }) {
    return AppPalette(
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
    );
  }

  // ---------------------------------------------------------------------------
  // WCAG 2.1 AA Contrast Ratio Calculations
  // ---------------------------------------------------------------------------

  static double relativeLuminance(Color color) {
    double transform(double channel) {
      if (channel <= 0.04045) {
        return channel / 12.92;
      } else {
        return math.pow((channel + 0.055) / 1.055, 2.4).toDouble();
      }
    }

    final r = transform(color.r);
    final g = transform(color.g);
    final b = transform(color.b);
    return 0.2126 * r + 0.7152 * g + 0.0722 * b;
  }

  static double contrastRatio(Color a, Color b) {
    final l1 = relativeLuminance(a);
    final l2 = relativeLuminance(b);
    final lighter = math.max(l1, l2);
    final darker = math.min(l1, l2);
    return (lighter + 0.05) / (darker + 0.05);
  }

  // ---------------------------------------------------------------------------
  // The 6 Built-in Themes (Dark + Light mode pairs)
  // ---------------------------------------------------------------------------

  static AppPalette forTheme(AppThemeId themeId, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    switch (themeId) {
      case AppThemeId.auroraMidnight:
        return isDark ? _auroraMidnightDark : _auroraMidnightLight;
      case AppThemeId.emeraldMind:
        return isDark ? _emeraldMindDark : _emeraldMindLight;
      case AppThemeId.oceanPulse:
        return isDark ? _oceanPulseDark : _oceanPulseLight;
      case AppThemeId.roseNeon:
        return isDark ? _roseNeonDark : _roseNeonLight;
      case AppThemeId.royalGold:
        return isDark ? _royalGoldDark : _royalGoldLight;
      case AppThemeId.sunsetEmber:
        return isDark ? _sunsetEmberDark : _sunsetEmberLight;
      case AppThemeId.amethystSovereign:
        return isDark ? _amethystSovereignDark : _amethystSovereignLight;
      case AppThemeId.cyberMatrix:
        return isDark ? _cyberMatrixDark : _cyberMatrixLight;
      case AppThemeId.tokyoNeon:
        return isDark ? _tokyoNeonDark : _tokyoNeonLight;
      case AppThemeId.crimsonObsidian:
        return isDark ? _crimsonObsidianDark : _crimsonObsidianLight;
      case AppThemeId.arcticFrost:
        return isDark ? _arcticFrostDark : _arcticFrostLight;
      case AppThemeId.saharaMirage:
        return isDark ? _saharaMirageDark : _saharaMirageLight;
      case AppThemeId.solarFlare:
        return isDark ? _solarFlareDark : _solarFlareLight;
      case AppThemeId.alpineMoss:
        return isDark ? _alpineMossDark : _alpineMossLight;
      case AppThemeId.celestialOpal:
        return isDark ? _celestialOpalDark : _celestialOpalLight;
      case AppThemeId.stealthTitanium:
        return isDark ? _stealthTitaniumDark : _stealthTitaniumLight;
    }
  }

  // 1. AURORA MIDNIGHT (Default Luxury Glassmorphism)
  static const AppPalette _auroraMidnightDark = AppPalette(
    themeId: AppThemeId.auroraMidnight,
    brightness: Brightness.dark,
    bg: Color(0xFF0E0F14),
    surface: Color(0xFF16171E),
    surfaceHigh: Color(0xFF1D1E28),
    glassFill: Color(0xB8181922),
    primary: Color(0xFFF97316), // Warm amber accent
    secondary: Color(0xFF10B981), // Emerald pulse
    glowColor: Color(0xFFF97316),
    orbColors: [Color(0xFFE26D34), Color(0xFFFBBF24)],
    border: Color(0x1AFFFFFF),
    borderMuted: Color(0x0EFFFFFF),
    text: Color(0xFFFFFFFF),
    mutedText: Color(0xFF94A3B8),
    success: Color(0xFF10B981),
    warning: Color(0xFFFBBF24),
    error: Color(0xFFF43F5E),
  );

  static const AppPalette _auroraMidnightLight = AppPalette(
    themeId: AppThemeId.auroraMidnight,
    brightness: Brightness.light,
    bg: Color(0xFFF8FAFC),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFF1F5F9),
    glassFill: Color(0xFAFFFFFF),
    primary: Color(0xFF2563EB),
    secondary: Color(0xFF3B82F6),
    glowColor: Color(0xFF2563EB),
    orbColors: [Color(0xFF93C5FD), Color(0xFFBAE6FD)],
    border: Color(0xFFE2E8F0),
    borderMuted: Color(0xFFF1F5F9),
    text: Color(0xFF0F172A),
    mutedText: Color(0xFF64748B),
    success: Color(0xFF059669),
    warning: Color(0xFFD97706),
    error: Color(0xFFDC2626),
  );

  // 2. EMERALD MIND
  static const AppPalette _emeraldMindDark = AppPalette(
    themeId: AppThemeId.emeraldMind,
    brightness: Brightness.dark,
    bg: Color(0xFF06100D),
    surface: Color(0xFF0D1A16),
    surfaceHigh: Color(0xFF142923),
    glassFill: Color(0xB80E1C17),
    primary: Color(0xFF10B981),
    secondary: Color(0xFFA3E635),
    glowColor: Color(0xFF10B981),
    orbColors: [Color(0xFF10B981), Color(0xFFA3E635)],
    border: Color(0x3810B981),
    borderMuted: Color(0x1F10B981),
    text: Color(0xFFF0FDF4),
    mutedText: Color(0xFF86EFAC),
    success: Color(0xFF10B981),
    warning: Color(0xFFFBBF24),
    error: Color(0xFFF87171),
  );

  static const AppPalette _emeraldMindLight = AppPalette(
    themeId: AppThemeId.emeraldMind,
    brightness: Brightness.light,
    bg: Color(0xFFF2F9F6),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFE3F3EC),
    glassFill: Color(0xE6FFFFFF),
    primary: Color(0xFF047857),
    secondary: Color(0xFF4D7C0F),
    glowColor: Color(0xFF047857),
    orbColors: [Color(0xFF047857), Color(0xFF4D7C0F)],
    border: Color(0x33047857),
    borderMuted: Color(0x1A047857),
    text: Color(0xFF0B1713),
    mutedText: Color(0xFF475569),
    success: Color(0xFF047857),
    warning: Color(0xFFD97706),
    error: Color(0xFFDC2626),
  );

  // 3. OCEAN PULSE
  static const AppPalette _oceanPulseDark = AppPalette(
    themeId: AppThemeId.oceanPulse,
    brightness: Brightness.dark,
    bg: Color(0xFF050B16),
    surface: Color(0xFF0C1626),
    surfaceHigh: Color(0xFF13223B),
    glassFill: Color(0xB80D192C),
    primary: Color(0xFF3B82F6),
    secondary: Color(0xFF06B6D4),
    glowColor: Color(0xFF3B82F6),
    orbColors: [Color(0xFF3B82F6), Color(0xFF06B6D4)],
    border: Color(0x383B82F6),
    borderMuted: Color(0x1F3B82F6),
    text: Color(0xFFF0F9FF),
    mutedText: Color(0xFF93C5FD),
    success: Color(0xFF10B981),
    warning: Color(0xFFF59E0B),
    error: Color(0xFFEF4444),
  );

  static const AppPalette _oceanPulseLight = AppPalette(
    themeId: AppThemeId.oceanPulse,
    brightness: Brightness.light,
    bg: Color(0xFFF1F6FD),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFE1EDFC),
    glassFill: Color(0xE6FFFFFF),
    primary: Color(0xFF1D4ED8),
    secondary: Color(0xFF0E7490),
    glowColor: Color(0xFF1D4ED8),
    orbColors: [Color(0xFF1D4ED8), Color(0xFF0E7490)],
    border: Color(0x331D4ED8),
    borderMuted: Color(0x1A1D4ED8),
    text: Color(0xFF0A1322),
    mutedText: Color(0xFF475569),
    success: Color(0xFF059669),
    warning: Color(0xFFD97706),
    error: Color(0xFFDC2626),
  );

  // 4. ROSE NEON
  static const AppPalette _roseNeonDark = AppPalette(
    themeId: AppThemeId.roseNeon,
    brightness: Brightness.dark,
    bg: Color(0xFF0C0710),
    surface: Color(0xFF17101C),
    surfaceHigh: Color(0xFF24192B),
    glassFill: Color(0xB81A1220),
    primary: Color(0xFFF43F5E),
    secondary: Color(0xFFA855F7),
    glowColor: Color(0xFFF43F5E),
    orbColors: [Color(0xFFF43F5E), Color(0xFFA855F7)],
    border: Color(0x38F43F5E),
    borderMuted: Color(0x1FF43F5E),
    text: Color(0xFFFFF1F2),
    mutedText: Color(0xFFFDA4AF),
    success: Color(0xFF10B981),
    warning: Color(0xFFF59E0B),
    error: Color(0xFFE11D48),
  );

  static const AppPalette _roseNeonLight = AppPalette(
    themeId: AppThemeId.roseNeon,
    brightness: Brightness.light,
    bg: Color(0xFFFAF3F6),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFF4E5ED),
    glassFill: Color(0xE6FFFFFF),
    primary: Color(0xFFBE123C),
    secondary: Color(0xFF7E22CE),
    glowColor: Color(0xFFBE123C),
    orbColors: [Color(0xFFBE123C), Color(0xFF7E22CE)],
    border: Color(0x33BE123C),
    borderMuted: Color(0x1ABE123C),
    text: Color(0xFF1A0B18),
    mutedText: Color(0xFF64748B),
    success: Color(0xFF059669),
    warning: Color(0xFFD97706),
    error: Color(0xFFBE123C),
  );

  // 5. ROYAL GOLD
  static const AppPalette _royalGoldDark = AppPalette(
    themeId: AppThemeId.royalGold,
    brightness: Brightness.dark,
    bg: Color(0xFF0A0A0C),
    surface: Color(0xFF141418),
    surfaceHigh: Color(0xFF1E1E24),
    glassFill: Color(0xB816161C),
    primary: Color(0xFFD4AF37),
    secondary: Color(0xFFF5E6B8),
    glowColor: Color(0xFFD4AF37),
    orbColors: [Color(0xFFD4AF37), Color(0xFFF5E6B8)],
    border: Color(0x38D4AF37),
    borderMuted: Color(0x1FD4AF37),
    text: Color(0xFFFDFBF7),
    mutedText: Color(0xFFD1C7B7),
    success: Color(0xFF10B981),
    warning: Color(0xFFF59E0B),
    error: Color(0xFFEF4444),
  );

  static const AppPalette _royalGoldLight = AppPalette(
    themeId: AppThemeId.royalGold,
    brightness: Brightness.light,
    bg: Color(0xFFFAF8F3),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFF3EFE3),
    glassFill: Color(0xE6FFFFFF),
    primary: Color(0xFF997514),
    secondary: Color(0xFF785D10),
    glowColor: Color(0xFF997514),
    orbColors: [Color(0xFF997514), Color(0xFF785D10)],
    border: Color(0x33997514),
    borderMuted: Color(0x1A997514),
    text: Color(0xFF141418),
    mutedText: Color(0xFF57534E),
    success: Color(0xFF059669),
    warning: Color(0xFFD97706),
    error: Color(0xFFDC2626),
  );

  // 6. SUNSET EMBER
  static const AppPalette _sunsetEmberDark = AppPalette(
    themeId: AppThemeId.sunsetEmber,
    brightness: Brightness.dark,
    bg: Color(0xFF0E0806),
    surface: Color(0xFF1A110D),
    surfaceHigh: Color(0xFF281B15),
    glassFill: Color(0xB81C130E),
    primary: Color(0xFFFB923C),
    secondary: Color(0xFFF472B6),
    glowColor: Color(0xFFFB923C),
    orbColors: [Color(0xFFFB923C), Color(0xFFF472B6)],
    border: Color(0x38FB923C),
    borderMuted: Color(0x1FFB923C),
    text: Color(0xFFFFF7ED),
    mutedText: Color(0xFFFED7AA),
    success: Color(0xFF10B981),
    warning: Color(0xFFF59E0B),
    error: Color(0xFFEF4444),
  );

  static const AppPalette _sunsetEmberLight = AppPalette(
    themeId: AppThemeId.sunsetEmber,
    brightness: Brightness.light,
    bg: Color(0xFFFAF4F2),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFF5E5E0),
    glassFill: Color(0xE6FFFFFF),
    primary: Color(0xFFC2410C),
    secondary: Color(0xFFBE185D),
    glowColor: Color(0xFFC2410C),
    orbColors: [Color(0xFFC2410C), Color(0xFFBE185D)],
    border: Color(0x33C2410C),
    borderMuted: Color(0x1AC2410C),
    text: Color(0xFF1C110C),
    mutedText: Color(0xFF64748B),
    success: Color(0xFF059669),
    warning: Color(0xFFD97706),
    error: Color(0xFFDC2626),
  );

  // 7. AMETHYST SOVEREIGN
  static const AppPalette _amethystSovereignDark = AppPalette(
    themeId: AppThemeId.amethystSovereign,
    brightness: Brightness.dark,
    bg: Color(0xFF090611),
    surface: Color(0xFF130E22),
    surfaceHigh: Color(0xFF1E1734),
    glassFill: Color(0xB8151028),
    primary: Color(0xFF9333EA),
    secondary: Color(0xFFC084FC),
    glowColor: Color(0xFF9333EA),
    orbColors: [Color(0xFF9333EA), Color(0xFFC084FC)],
    border: Color(0x389333EA),
    borderMuted: Color(0x1F9333EA),
    text: Color(0xFFFAF5FF),
    mutedText: Color(0xFFA855F7),
    success: Color(0xFF10B981),
    warning: Color(0xFFF59E0B),
    error: Color(0xFFF43F5E),
  );

  static const AppPalette _amethystSovereignLight = AppPalette(
    themeId: AppThemeId.amethystSovereign,
    brightness: Brightness.light,
    bg: Color(0xFFF9F5FF),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFF0E6FD),
    glassFill: Color(0xE6FFFFFF),
    primary: Color(0xFF7E22CE),
    secondary: Color(0xFFA855F7),
    glowColor: Color(0xFF7E22CE),
    orbColors: [Color(0xFF7E22CE), Color(0xFFA855F7)],
    border: Color(0x337E22CE),
    borderMuted: Color(0x1A7E22CE),
    text: Color(0xFF170F2B),
    mutedText: Color(0xFF6B5888),
    success: Color(0xFF059669),
    warning: Color(0xFFD97706),
    error: Color(0xFFE11D48),
  );

  // 8. CYBER MATRIX
  static const AppPalette _cyberMatrixDark = AppPalette(
    themeId: AppThemeId.cyberMatrix,
    brightness: Brightness.dark,
    bg: Color(0xFF030C07),
    surface: Color(0xFF08180E),
    surfaceHigh: Color(0xFF0E2517),
    glassFill: Color(0xB8091A10),
    primary: Color(0xFF00FF66),
    secondary: Color(0xFF00F0FF),
    glowColor: Color(0xFF00FF66),
    orbColors: [Color(0xFF00FF66), Color(0xFF00F0FF)],
    border: Color(0x3800FF66),
    borderMuted: Color(0x1F00FF66),
    text: Color(0xFFF0FDF4),
    mutedText: Color(0xFF86EFAC),
    success: Color(0xFF00FF66),
    warning: Color(0xFFFACC15),
    error: Color(0xFFF87171),
  );

  static const AppPalette _cyberMatrixLight = AppPalette(
    themeId: AppThemeId.cyberMatrix,
    brightness: Brightness.light,
    bg: Color(0xFFF0FDF4),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFDCFCE7),
    glassFill: Color(0xE6FFFFFF),
    primary: Color(0xFF047857),
    secondary: Color(0xFF0284C7),
    glowColor: Color(0xFF047857),
    orbColors: [Color(0xFF047857), Color(0xFF0284C7)],
    border: Color(0x33047857),
    borderMuted: Color(0x1A047857),
    text: Color(0xFF052E16),
    mutedText: Color(0xFF4B7558),
    success: Color(0xFF047857),
    warning: Color(0xFFB45309),
    error: Color(0xFFBE123C),
  );

  // 9. TOKYO NEON
  static const AppPalette _tokyoNeonDark = AppPalette(
    themeId: AppThemeId.tokyoNeon,
    brightness: Brightness.dark,
    bg: Color(0xFF080614),
    surface: Color(0xFF110D24),
    surfaceHigh: Color(0xFF1B1536),
    glassFill: Color(0xB8130E28),
    primary: Color(0xFFEC4899),
    secondary: Color(0xFF38BDF8),
    glowColor: Color(0xFFEC4899),
    orbColors: [Color(0xFFEC4899), Color(0xFF38BDF8)],
    border: Color(0x38EC4899),
    borderMuted: Color(0x1FEC4899),
    text: Color(0xFFFDF2F8),
    mutedText: Color(0xFFF472B6),
    success: Color(0xFF10B981),
    warning: Color(0xFFF59E0B),
    error: Color(0xFFF43F5E),
  );

  static const AppPalette _tokyoNeonLight = AppPalette(
    themeId: AppThemeId.tokyoNeon,
    brightness: Brightness.light,
    bg: Color(0xFFFDF2F8),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFFCE7F3),
    glassFill: Color(0xE6FFFFFF),
    primary: Color(0xFFBE185D),
    secondary: Color(0xFF0284C7),
    glowColor: Color(0xFFBE185D),
    orbColors: [Color(0xFFBE185D), Color(0xFF0284C7)],
    border: Color(0x33BE185D),
    borderMuted: Color(0x1ABE185D),
    text: Color(0xFF1D0E1F),
    mutedText: Color(0xFF7A4A6D),
    success: Color(0xFF059669),
    warning: Color(0xFFD97706),
    error: Color(0xFFE11D48),
  );

  // 10. CRIMSON OBSIDIAN
  static const AppPalette _crimsonObsidianDark = AppPalette(
    themeId: AppThemeId.crimsonObsidian,
    brightness: Brightness.dark,
    bg: Color(0xFF0C0607),
    surface: Color(0xFF170C0F),
    surfaceHigh: Color(0xFF241418),
    glassFill: Color(0xB8190D11),
    primary: Color(0xFFEF4444),
    secondary: Color(0xFFF87171),
    glowColor: Color(0xFFEF4444),
    orbColors: [Color(0xFFEF4444), Color(0xFFF87171)],
    border: Color(0x38EF4444),
    borderMuted: Color(0x1FEF4444),
    text: Color(0xFFFEF2F2),
    mutedText: Color(0xFFFCA5A5),
    success: Color(0xFF10B981),
    warning: Color(0xFFF59E0B),
    error: Color(0xFFEF4444),
  );

  static const AppPalette _crimsonObsidianLight = AppPalette(
    themeId: AppThemeId.crimsonObsidian,
    brightness: Brightness.light,
    bg: Color(0xFFFEF2F2),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFFEE2E2),
    glassFill: Color(0xE6FFFFFF),
    primary: Color(0xFFB91C1C),
    secondary: Color(0xFFE11D48),
    glowColor: Color(0xFFB91C1C),
    orbColors: [Color(0xFFB91C1C), Color(0xFFE11D48)],
    border: Color(0x33B91C1C),
    borderMuted: Color(0x1AB91C1C),
    text: Color(0xFF20090B),
    mutedText: Color(0xFF7A3E45),
    success: Color(0xFF059669),
    warning: Color(0xFFD97706),
    error: Color(0xFFB91C1C),
  );

  // 11. ARCTIC FROST
  static const AppPalette _arcticFrostDark = AppPalette(
    themeId: AppThemeId.arcticFrost,
    brightness: Brightness.dark,
    bg: Color(0xFF040A12),
    surface: Color(0xFF091422),
    surfaceHigh: Color(0xFF102035),
    glassFill: Color(0xB80B1728),
    primary: Color(0xFF0EA5E9),
    secondary: Color(0xFF7DD3FC),
    glowColor: Color(0xFF0EA5E9),
    orbColors: [Color(0xFF0EA5E9), Color(0xFF7DD3FC)],
    border: Color(0x380EA5E9),
    borderMuted: Color(0x1F0EA5E9),
    text: Color(0xFFF0F9FF),
    mutedText: Color(0xFFBAE6FD),
    success: Color(0xFF10B981),
    warning: Color(0xFFF59E0B),
    error: Color(0xFFF43F5E),
  );

  static const AppPalette _arcticFrostLight = AppPalette(
    themeId: AppThemeId.arcticFrost,
    brightness: Brightness.light,
    bg: Color(0xFFF0F9FF),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFE0F2FE),
    glassFill: Color(0xE6FFFFFF),
    primary: Color(0xFF0369A1),
    secondary: Color(0xFF0284C7),
    glowColor: Color(0xFF0369A1),
    orbColors: [Color(0xFF0369A1), Color(0xFF0284C7)],
    border: Color(0x330369A1),
    borderMuted: Color(0x1A0369A1),
    text: Color(0xFF061A28),
    mutedText: Color(0xFF476C87),
    success: Color(0xFF059669),
    warning: Color(0xFFD97706),
    error: Color(0xFFE11D48),
  );

  // 12. SAHARA MIRAGE
  static const AppPalette _saharaMirageDark = AppPalette(
    themeId: AppThemeId.saharaMirage,
    brightness: Brightness.dark,
    bg: Color(0xFF0E0A05),
    surface: Color(0xFF1A130A),
    surfaceHigh: Color(0xFF281E10),
    glassFill: Color(0xB81E160C),
    primary: Color(0xFFF59E0B),
    secondary: Color(0xFFFDE047),
    glowColor: Color(0xFFF59E0B),
    orbColors: [Color(0xFFF59E0B), Color(0xFFFDE047)],
    border: Color(0x38F59E0B),
    borderMuted: Color(0x1FF59E0B),
    text: Color(0xFFFFFBEB),
    mutedText: Color(0xFFFCD34D),
    success: Color(0xFF10B981),
    warning: Color(0xFFF59E0B),
    error: Color(0xFFF43F5E),
  );

  static const AppPalette _saharaMirageLight = AppPalette(
    themeId: AppThemeId.saharaMirage,
    brightness: Brightness.light,
    bg: Color(0xFFFFFBEB),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFFEF3C7),
    glassFill: Color(0xE6FFFFFF),
    primary: Color(0xFFB45309),
    secondary: Color(0xFFD97706),
    glowColor: Color(0xFFB45309),
    orbColors: [Color(0xFFB45309), Color(0xFFD97706)],
    border: Color(0x33B45309),
    borderMuted: Color(0x1AB45309),
    text: Color(0xFF231405),
    mutedText: Color(0xFF755B36),
    success: Color(0xFF059669),
    warning: Color(0xFFB45309),
    error: Color(0xFFE11D48),
  );

  // 13. SOLAR FLARE
  static const AppPalette _solarFlareDark = AppPalette(
    themeId: AppThemeId.solarFlare,
    brightness: Brightness.dark,
    bg: Color(0xFF0D0603),
    surface: Color(0xFF190C06),
    surfaceHigh: Color(0xFF27140B),
    glassFill: Color(0xB81D0E08),
    primary: Color(0xFFF97316),
    secondary: Color(0xFFFBBF24),
    glowColor: Color(0xFFF97316),
    orbColors: [Color(0xFFF97316), Color(0xFFFBBF24)],
    border: Color(0x38F97316),
    borderMuted: Color(0x1FF97316),
    text: Color(0xFFFFF7ED),
    mutedText: Color(0xFFFDBA74),
    success: Color(0xFF10B981),
    warning: Color(0xFFF59E0B),
    error: Color(0xFFEF4444),
  );

  static const AppPalette _solarFlareLight = AppPalette(
    themeId: AppThemeId.solarFlare,
    brightness: Brightness.light,
    bg: Color(0xFFFFF7ED),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFFFEDD5),
    glassFill: Color(0xE6FFFFFF),
    primary: Color(0xFFC2410C),
    secondary: Color(0xFFEA580C),
    glowColor: Color(0xFFC2410C),
    orbColors: [Color(0xFFC2410C), Color(0xFFEA580C)],
    border: Color(0x33C2410C),
    borderMuted: Color(0x1AC2410C),
    text: Color(0xFF240E03),
    mutedText: Color(0xFF7C5035),
    success: Color(0xFF059669),
    warning: Color(0xFFD97706),
    error: Color(0xFFE11D48),
  );

  // 14. ALPINE MOSS
  static const AppPalette _alpineMossDark = AppPalette(
    themeId: AppThemeId.alpineMoss,
    brightness: Brightness.dark,
    bg: Color(0xFF050E09),
    surface: Color(0xFF0A1B12),
    surfaceHigh: Color(0xFF122B1D),
    glassFill: Color(0xB80D2116),
    primary: Color(0xFF059669),
    secondary: Color(0xFF34D399),
    glowColor: Color(0xFF059669),
    orbColors: [Color(0xFF059669), Color(0xFF34D399)],
    border: Color(0x38059669),
    borderMuted: Color(0x1F059669),
    text: Color(0xFFECFDF5),
    mutedText: Color(0xFF6EE7B7),
    success: Color(0xFF10B981),
    warning: Color(0xFFF59E0B),
    error: Color(0xFFF43F5E),
  );

  static const AppPalette _alpineMossLight = AppPalette(
    themeId: AppThemeId.alpineMoss,
    brightness: Brightness.light,
    bg: Color(0xFFECFDF5),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFD1FAE5),
    glassFill: Color(0xE6FFFFFF),
    primary: Color(0xFF047857),
    secondary: Color(0xFF10B981),
    glowColor: Color(0xFF047857),
    orbColors: [Color(0xFF047857), Color(0xFF10B981)],
    border: Color(0x33047857),
    borderMuted: Color(0x1A047857),
    text: Color(0xFF032214),
    mutedText: Color(0xFF456D58),
    success: Color(0xFF047857),
    warning: Color(0xFFD97706),
    error: Color(0xFFE11D48),
  );

  // 15. CELESTIAL OPAL
  static const AppPalette _celestialOpalDark = AppPalette(
    themeId: AppThemeId.celestialOpal,
    brightness: Brightness.dark,
    bg: Color(0xFF090714),
    surface: Color(0xFF130F25),
    surfaceHigh: Color(0xFF1F1938),
    glassFill: Color(0xB815112B),
    primary: Color(0xFF8B5CF6),
    secondary: Color(0xFFF472B6),
    glowColor: Color(0xFF8B5CF6),
    orbColors: [Color(0xFF8B5CF6), Color(0xFFF472B6)],
    border: Color(0x388B5CF6),
    borderMuted: Color(0x1F8B5CF6),
    text: Color(0xFFF5F3FF),
    mutedText: Color(0xFFC4B5FD),
    success: Color(0xFF10B981),
    warning: Color(0xFFF59E0B),
    error: Color(0xFFF43F5E),
  );

  static const AppPalette _celestialOpalLight = AppPalette(
    themeId: AppThemeId.celestialOpal,
    brightness: Brightness.light,
    bg: Color(0xFFF5F3FF),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFEDE9FE),
    glassFill: Color(0xE6FFFFFF),
    primary: Color(0xFF6D28D9),
    secondary: Color(0xFFDB2777),
    glowColor: Color(0xFF6D28D9),
    orbColors: [Color(0xFF6D28D9), Color(0xFFDB2777)],
    border: Color(0x336D28D9),
    borderMuted: Color(0x1A6D28D9),
    text: Color(0xFF150B28),
    mutedText: Color(0xFF635282),
    success: Color(0xFF059669),
    warning: Color(0xFFD97706),
    error: Color(0xFFE11D48),
  );

  // 16. STEALTH TITANIUM
  static const AppPalette _stealthTitaniumDark = AppPalette(
    themeId: AppThemeId.stealthTitanium,
    brightness: Brightness.dark,
    bg: Color(0xFF08090C),
    surface: Color(0xFF111318),
    surfaceHigh: Color(0xFF1C2028),
    glassFill: Color(0xB8141720),
    primary: Color(0xFF94A3B8),
    secondary: Color(0xFFE2E8F0),
    glowColor: Color(0xFF94A3B8),
    orbColors: [Color(0xFF94A3B8), Color(0xFFE2E8F0)],
    border: Color(0x3894A3B8),
    borderMuted: Color(0x1F94A3B8),
    text: Color(0xFFF8FAFC),
    mutedText: Color(0xFF94A3B8),
    success: Color(0xFF10B981),
    warning: Color(0xFFF59E0B),
    error: Color(0xFFF43F5E),
  );

  static const AppPalette _stealthTitaniumLight = AppPalette(
    themeId: AppThemeId.stealthTitanium,
    brightness: Brightness.light,
    bg: Color(0xFFF8FAFC),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFE2E8F0),
    glassFill: Color(0xE6FFFFFF),
    primary: Color(0xFF475569),
    secondary: Color(0xFF64748B),
    glowColor: Color(0xFF475569),
    orbColors: [Color(0xFF475569), Color(0xFF64748B)],
    border: Color(0x33475569),
    borderMuted: Color(0x1A475569),
    text: Color(0xFF0F172A),
    mutedText: Color(0xFF475569),
    success: Color(0xFF059669),
    warning: Color(0xFFD97706),
    error: Color(0xFFE11D48),
  );
}
