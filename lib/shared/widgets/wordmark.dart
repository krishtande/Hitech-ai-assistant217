import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/shared/widgets/h_monogram_logo.dart';

class Wordmark extends StatelessWidget {
  final double fontSize;
  final bool showMonogram;
  final double monogramSize;
  final double letterSpacing;
  final Color? color;

  const Wordmark({
    super.key,
    this.fontSize = 24.0,
    this.showMonogram = true,
    this.monogramSize = 28.0,
    this.letterSpacing = 2.0,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = color ?? (isDark ? AppColors.ivoryText : AppColors.darkCharcoalText);

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (showMonogram) ...[
          HMonogramLogo(
            size: monogramSize,
            showGlow: isDark,
            glowOpacity: 0.35,
          ),
          const SizedBox(width: 12.0),
        ],
        RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: 'Hi',
                style: GoogleFonts.playfairDisplay(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w700,
                  letterSpacing: letterSpacing,
                  color: isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep,
                ),
              ),
              TextSpan(
                text: 'Tech',
                style: GoogleFonts.playfairDisplay(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w600,
                  letterSpacing: letterSpacing,
                  color: textColor,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
