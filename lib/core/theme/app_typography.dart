import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/theme/app_colors.dart';

class AppTypography {
  AppTypography._();

  // --- Dark Onyx Typography ---
  static TextTheme darkTextTheme = TextTheme(
    displayLarge: GoogleFonts.playfairDisplay(
      fontSize: 40.0,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.5,
      color: AppColors.ivoryText,
    ),
    displayMedium: GoogleFonts.playfairDisplay(
      fontSize: 32.0,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.5,
      color: AppColors.ivoryText,
    ),
    headlineLarge: GoogleFonts.playfairDisplay(
      fontSize: 26.0,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.2,
      color: AppColors.ivoryText,
    ),
    headlineMedium: GoogleFonts.playfairDisplay(
      fontSize: 22.0,
      fontWeight: FontWeight.w600,
      color: AppColors.ivoryText,
    ),
    titleLarge: GoogleFonts.playfairDisplay(
      fontSize: 18.0,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.2,
      color: AppColors.ivoryText,
    ),
    titleMedium: GoogleFonts.inter(
      fontSize: 16.0,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.1,
      color: AppColors.ivoryText,
    ),
    bodyLarge: GoogleFonts.inter(
      fontSize: 15.0,
      fontWeight: FontWeight.w400,
      height: 1.5,
      color: AppColors.ivoryText,
    ),
    bodyMedium: GoogleFonts.inter(
      fontSize: 14.0,
      fontWeight: FontWeight.w400,
      height: 1.45,
      color: AppColors.mutedGreyText,
    ),
    bodySmall: GoogleFonts.inter(
      fontSize: 12.0,
      fontWeight: FontWeight.w400,
      color: AppColors.mutedGreyText,
    ),
    labelLarge: GoogleFonts.inter(
      fontSize: 14.0,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.3,
      color: AppColors.ivoryText,
    ),
    labelMedium: GoogleFonts.inter(
      fontSize: 12.0,
      fontWeight: FontWeight.w500,
      letterSpacing: 0.2,
      color: AppColors.mutedGreyText,
    ),
    labelSmall: GoogleFonts.inter(
      fontSize: 10.0,
      fontWeight: FontWeight.w500,
      letterSpacing: 0.5,
      color: AppColors.champagneGold,
    ),
  );

  // --- Light Pearl Typography ---
  static TextTheme lightTextTheme = TextTheme(
    displayLarge: GoogleFonts.playfairDisplay(
      fontSize: 40.0,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.5,
      color: AppColors.darkCharcoalText,
    ),
    displayMedium: GoogleFonts.playfairDisplay(
      fontSize: 32.0,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.5,
      color: AppColors.darkCharcoalText,
    ),
    headlineLarge: GoogleFonts.playfairDisplay(
      fontSize: 26.0,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.2,
      color: AppColors.darkCharcoalText,
    ),
    headlineMedium: GoogleFonts.playfairDisplay(
      fontSize: 22.0,
      fontWeight: FontWeight.w600,
      color: AppColors.darkCharcoalText,
    ),
    titleLarge: GoogleFonts.playfairDisplay(
      fontSize: 18.0,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.2,
      color: AppColors.darkCharcoalText,
    ),
    titleMedium: GoogleFonts.inter(
      fontSize: 16.0,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.1,
      color: AppColors.darkCharcoalText,
    ),
    bodyLarge: GoogleFonts.inter(
      fontSize: 15.0,
      fontWeight: FontWeight.w400,
      height: 1.5,
      color: AppColors.darkCharcoalText,
    ),
    bodyMedium: GoogleFonts.inter(
      fontSize: 14.0,
      fontWeight: FontWeight.w400,
      height: 1.45,
      color: AppColors.darkSecondaryText,
    ),
    bodySmall: GoogleFonts.inter(
      fontSize: 12.0,
      fontWeight: FontWeight.w400,
      color: AppColors.darkSecondaryText,
    ),
    labelLarge: GoogleFonts.inter(
      fontSize: 14.0,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.3,
      color: AppColors.darkCharcoalText,
    ),
    labelMedium: GoogleFonts.inter(
      fontSize: 12.0,
      fontWeight: FontWeight.w500,
      letterSpacing: 0.2,
      color: AppColors.darkSecondaryText,
    ),
    labelSmall: GoogleFonts.inter(
      fontSize: 10.0,
      fontWeight: FontWeight.w500,
      letterSpacing: 0.5,
      color: AppColors.champagneGoldDeep,
    ),
  );
}
