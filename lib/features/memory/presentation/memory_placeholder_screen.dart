import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/section_header.dart';

class MemoryPlaceholderScreen extends StatelessWidget {
  const MemoryPlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(
                title: 'Cognitive Memory',
                subtitle: 'Personalized knowledge graphs and persistent context retained securely on-device',
              ),
              const SizedBox(height: AppSpacing.lg),
              // Main announcement
              GlassCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Row(
                  children: [
                    Container(
                      width: 56.0,
                      height: 56.0,
                      decoration: BoxDecoration(
                        color: goldColor.withValues(alpha: 0.12),
                        borderRadius: AppRadius.mdBorderRadius,
                        border: Border.all(color: goldColor.withValues(alpha: 0.35)),
                      ),
                      child: Icon(Icons.all_inclusive_rounded, color: goldColor, size: 28.0),
                    ),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Persistent Knowledge Vault · Coming Soon',
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 20.0,
                              fontWeight: FontWeight.w700,
                              color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                            ),
                          ),
                          const SizedBox(height: 4.0),
                          Text(
                            'HiTech remembers key preferences, business relationships, and strategic context without cloud compromise.',
                            style: GoogleFonts.inter(
                              fontSize: 13.5,
                              color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(
                'MEMORY REPOSITORIES',
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 2.0,
                  color: goldColor,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: GlassCard(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.person_pin_circle_outlined, color: goldColor, size: 22.0),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            'Identity & Directives',
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 16.0,
                              fontWeight: FontWeight.w700,
                              color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                            ),
                          ),
                          const SizedBox(height: 4.0),
                          Text(
                            'Leadership tone, decision heuristics, and communication preferences.',
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: GlassCard(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.folder_special_outlined, color: goldColor, size: 22.0),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            'Project Dossiers',
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 16.0,
                              fontWeight: FontWeight.w700,
                              color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                            ),
                          ),
                          const SizedBox(height: 4.0),
                          Text(
                            'Active venture context, stakeholder relationships, and milestones.',
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
