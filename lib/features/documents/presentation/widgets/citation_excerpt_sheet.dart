import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/shared/widgets/gold_button.dart';

/// Luxury dialog displaying the exact source excerpt and citation details
class CitationExcerptSheet extends StatelessWidget {
  final String documentName;
  final int pageNumber;
  final String excerptText;

  const CitationExcerptSheet({
    super.key,
    required this.documentName,
    required this.pageNumber,
    required this.excerptText,
  });

  static Future<void> show(
    BuildContext context, {
    required String documentName,
    required int pageNumber,
    required String excerptText,
  }) {
    return showDialog(
      context: context,
      builder: (ctx) => CitationExcerptSheet(
        documentName: documentName,
        pageNumber: pageNumber,
        excerptText: excerptText,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;
    final subtextColor = isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText;
    final bgColor = isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurface;
    final borderColor = isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight;

    return Dialog(
      backgroundColor: bgColor,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.lgBorderRadius,
        side: BorderSide(color: borderColor, width: 1.0),
      ),
      insetPadding: const EdgeInsets.all(AppSpacing.lg),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540.0, maxHeight: 500.0),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.xs + 2),
                    decoration: BoxDecoration(
                      color: goldColor.withValues(alpha: 0.15),
                      borderRadius: AppRadius.smBorderRadius,
                    ),
                    child: Icon(Icons.menu_book_rounded, color: goldColor, size: 20.0),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Source Citation Verification',
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 18.0,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),
                        Text(
                          '$documentName • Page $pageNumber',
                          style: GoogleFonts.inter(fontSize: 12.0, color: subtextColor),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    color: subtextColor,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              const Divider(height: 1),
              const SizedBox(height: AppSpacing.md),

              // Excerpt passage
              Text(
                'EXACT SOURCE PASSAGE:',
                style: GoogleFonts.inter(
                  fontSize: 11.0,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                  color: goldColor,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: goldColor.withValues(alpha: 0.05),
                    borderRadius: AppRadius.mdBorderRadius,
                    border: Border.all(color: goldColor.withValues(alpha: 0.15)),
                  ),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      excerptText,
                      style: GoogleFonts.inter(
                        fontSize: 13.0,
                        height: 1.5,
                        color: textColor,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Action button
              Align(
                alignment: Alignment.centerRight,
                child: GoldButton(
                  text: 'Close Excerpt',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
