import 'package:material_ui/material_ui.dart';

/// Legacy AppColors alias class for backwards compatibility during migration.
/// All primary UI colors should now be retrieved dynamically via `Theme.of(context)`
/// or `context.appTheme` (`AppThemeExtension`).
class AppColors {
  AppColors._();

  // --- Aurora Midnight (Default Luxury Theme) ---
  static const Color onyxBackground = Color(0xFF0E0F14);
  static const Color onyxSurface = Color(0xFF16171E);
  static const Color onyxSurfaceElevated = Color(0xFF1D1E28);
  static const Color onyxGlassFill = Color(0xB8181922);

  // --- Light Mode Defaults ---
  static const Color pearlBackground = Color(0xFFF4F5FB);
  static const Color pearlSurface = Color(0xFFFFFFFF);
  static const Color pearlSurfaceElevated = Color(0xFFEAEBFA);
  static const Color pearlGlassFill = Color(0xE6FFFFFF);

  // --- Primary / Secondary Accents ---
  static const Color champagneGold = Color(0xFFF97316);
  static const Color champagneGoldLight = Color(0xFFFBBF24);
  static const Color champagneGoldMuted = Color(0xFFE26D34);
  static const Color champagneGoldDeep = Color(0xFFEA580C);

  // --- Typography Colors ---
  static const Color ivoryText = Color(0xFFFFFFFF);
  static const Color mutedGreyText = Color(0xFF94A3B8);

  static const Color darkCharcoalText = Color(0xFF0F1120);
  static const Color darkSecondaryText = Color(0xFF64748B);

  // --- Hairline Borders ---
  static const Color goldBorderDark = Color(0x1AFFFFFF);
  static const Color goldBorderLight = Color(0x18000000);

  // --- Gradients ---
  static const LinearGradient goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFE26D34),
      Color(0xFFF97316),
    ],
  );

  static const LinearGradient subtleGoldSurfaceGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0x22F97316),
      Color(0x0AE26D34),
    ],
  );
}
