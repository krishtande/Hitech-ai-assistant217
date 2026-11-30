import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/theme/app_palette.dart';
import 'package:hitech/core/theme/app_theme.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/core/theme/app_theme_id.dart';
import 'package:hitech/core/theme/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('AppThemeId & AppPalette WCAG AA Contrast', () {
    test('Exactly 16 color themes are defined across 4 sovereign collections', () {
      expect(AppThemeId.values.length, 16);
      expect(
        AppThemeId.values.map((e) => e.name).toList(),
        containsAll([
          'auroraMidnight',
          'emeraldMind',
          'oceanPulse',
          'roseNeon',
          'royalGold',
          'sunsetEmber',
          'amethystSovereign',
          'cyberMatrix',
          'tokyoNeon',
          'crimsonObsidian',
          'arcticFrost',
          'saharaMirage',
          'solarFlare',
          'alpineMoss',
          'celestialOpal',
          'stealthTitanium',
        ]),
      );
    });

    test('All 16 themes in DARK mode meet WCAG AA contrast (ratio >= 4.5:1)', () {
      for (final id in AppThemeId.values) {
        final dark = AppPalette.forTheme(id, Brightness.dark);
        final bgContrast = AppPalette.contrastRatio(dark.text, dark.bg);
        final surfaceContrast =
            AppPalette.contrastRatio(dark.text, dark.surface);

        expect(
          bgContrast,
          greaterThanOrEqualTo(4.5),
          reason: '${id.displayName} dark text on bg fails WCAG AA: $bgContrast',
        );
        expect(
          surfaceContrast,
          greaterThanOrEqualTo(4.5),
          reason:
              '${id.displayName} dark text on surface fails WCAG AA: $surfaceContrast',
        );
      }
    });

    test('All 16 themes in LIGHT mode meet WCAG AA contrast (ratio >= 4.5:1)', () {
      for (final id in AppThemeId.values) {
        final light = AppPalette.forTheme(id, Brightness.light);
        final bgContrast = AppPalette.contrastRatio(light.text, light.bg);
        final surfaceContrast =
            AppPalette.contrastRatio(light.text, light.surface);

        expect(
          bgContrast,
          greaterThanOrEqualTo(4.5),
          reason:
              '${id.displayName} light text on bg fails WCAG AA: $bgContrast',
        );
        expect(
          surfaceContrast,
          greaterThanOrEqualTo(4.5),
          reason:
              '${id.displayName} light text on surface fails WCAG AA: $surfaceContrast',
        );
      }
    });

    test('Brand gradient has 135deg alignment across all themes', () {
      for (final id in AppThemeId.values) {
        final palette = AppPalette.forTheme(id, Brightness.dark);
        final gradient = palette.brandGradient;
        expect(gradient.begin, Alignment.topLeft);
        expect(gradient.end, Alignment.bottomRight);
        expect(gradient.colors.first, palette.primary);
        expect(gradient.colors.last, palette.secondary);
      }
    });

    test('Accent intensity scales glow alpha without crashing', () {
      final base = AppPalette.forTheme(AppThemeId.auroraMidnight, Brightness.dark);
      final subtle = base.withIntensity(0.8);
      final vivid = base.withIntensity(1.2);

      expect(subtle.glowColor, isNotNull);
      expect(vivid.glowColor, isNotNull);
      expect(vivid.glowColor.a, greaterThanOrEqualTo(subtle.glowColor.a));
    });

    test('Persona tint blends accent colors cleanly', () {
      final base = AppPalette.forTheme(AppThemeId.oceanPulse, Brightness.dark);
      final tinted = base.withPersona('Tech Strategist', enabled: true);

      expect(tinted.primary, isNotNull);
      expect(tinted.secondary, isNotNull);
      expect(tinted.orbColors, isNotEmpty);
    });
  });

  group('AppTheme & AppThemeExtension', () {
    test('AppTheme.buildTheme attaches AppThemeExtension correctly', () {
      final themeData = AppTheme.buildTheme(
        AppThemeId.emeraldMind,
        Brightness.dark,
        personaTint: false,
        textThemeOverride: const TextTheme(),
      );

      final ext = themeData.extension<AppThemeExtension>();
      expect(ext, isNotNull);
      expect(ext!.themeId, AppThemeId.emeraldMind);
      expect(ext.brightness, Brightness.dark);
      expect(ext.primary, const Color(0xFF10B981));
    });

    test('AppThemeExtension.lerp interpolates smoothly between themes', () {
      final extA = AppThemeExtension.fromPalette(
        AppPalette.forTheme(AppThemeId.auroraMidnight, Brightness.dark),
      );
      final extB = AppThemeExtension.fromPalette(
        AppPalette.forTheme(AppThemeId.roseNeon, Brightness.dark),
      );

      final lerped = extA.lerp(extB, 0.5) as AppThemeExtension;
      expect(lerped, isNotNull);
      expect(lerped.primary, isNotNull);
      expect(lerped.bg, isNotNull);
    });
  });

  group('ThemeController & State Persistence', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('Loads defaults when no preferences are saved', () async {
      final controller = ThemeController();
      // Allow async prefs loading to complete
      await controller.initialized;

      expect(controller.state.themeId, AppThemeId.auroraMidnight);
      expect(controller.state.mode, ThemeMode.light);
      expect(controller.state.accentIntensity, 1.0);
      expect(controller.state.ambientGlow, isTrue);
      expect(controller.state.personaTint, isFalse);
    });

    test('setThemeId updates state and writes to SharedPreferences', () async {
      final prefs = await SharedPreferences.getInstance();
      final controller = ThemeController();
      await controller.initialized;

      await controller.setThemeId(AppThemeId.sunsetEmber);
      expect(controller.state.themeId, AppThemeId.sunsetEmber);
      expect(prefs.getString('hitech_theme_id'), 'sunsetEmber');
    });

    test('setMode updates mode and writes to SharedPreferences', () async {
      final prefs = await SharedPreferences.getInstance();
      final controller = ThemeController();
      await controller.initialized;

      await controller.setMode(ThemeMode.light);
      expect(controller.state.mode, ThemeMode.light);
      expect(prefs.getString('hitech_theme_mode'), 'light');
    });

    test('setAccentIntensity clamps within valid 0.8..1.2 range', () async {
      final controller = ThemeController();
      await controller.initialized;

      await controller.setAccentIntensity(1.5); // Should clamp to 1.2
      expect(controller.state.accentIntensity, 1.2);

      await controller.setAccentIntensity(0.5); // Should clamp to 0.8
      expect(controller.state.accentIntensity, 0.8);
    });

    test('resetToDefaults resets all fields to factory settings', () async {
      final controller = ThemeController();
      await controller.initialized;

      await controller.setThemeId(AppThemeId.royalGold);
      await controller.setMode(ThemeMode.light);
      await controller.setAccentIntensity(1.15);
      await controller.setPersonaTint(true);

      await controller.resetToDefaults();

      expect(controller.state.themeId, AppThemeId.auroraMidnight);
      expect(controller.state.mode, ThemeMode.light);
      expect(controller.state.accentIntensity, 1.0);
      expect(controller.state.personaTint, isFalse);
      expect(controller.state.ambientGlow, isTrue);
    });
  });
}
