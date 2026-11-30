import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/gold_button.dart';
import 'package:hitech/shared/widgets/luxury_text_field.dart';
import 'package:hitech/shared/widgets/section_header.dart';
import 'package:hitech/shared/widgets/h_monogram_logo.dart';

class ChatPlaceholderScreen extends StatelessWidget {
  const ChatPlaceholderScreen({super.key});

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
                title: 'Conversational Core',
                subtitle: 'Next-generation executive intelligence and context-aware synthesis',
              ),
              const SizedBox(height: AppSpacing.lg),
              // Main Showcase GlassCard
              GlassCard(
                padding: const EdgeInsets.all(AppSpacing.xxl),
                child: Column(
                  children: [
                    HMonogramLogo(
                      size: 72.0,
                      showGlow: isDark,
                      glowOpacity: 0.4,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'AI Assistant Architecture Active',
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 26.0,
                        fontWeight: FontWeight.w700,
                        color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                        letterSpacing: 0.2,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 580.0),
                      child: Text(
                        'HiTech is initialized in Phase 1 mode. In accordance with strict development rules, real AI/LLM models and conversational endpoints will be integrated in Phase 2.',
                        style: GoogleFonts.inter(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w400,
                          height: 1.5,
                          color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    // Status Badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: 6.0,
                      ),
                      decoration: BoxDecoration(
                        color: goldColor.withValues(alpha: 0.12),
                        borderRadius: AppRadius.pillBorderRadius,
                        border: Border.all(color: goldColor.withValues(alpha: 0.3), width: 1.0),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.lock_clock_outlined, size: 15.0, color: goldColor),
                          const SizedBox(width: AppSpacing.xs),
                          Text(
                            'Phase 1: Shell & Design System Ready',
                            style: GoogleFonts.inter(
                              fontSize: 12.0,
                              fontWeight: FontWeight.w600,
                              color: goldColor,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    const Divider(),
                    const SizedBox(height: AppSpacing.lg),
                    // Design System Inputs
                    LuxuryTextField(
                      hintText: 'Type an inquiry to test input responsiveness...',
                      prefixIcon: const Icon(Icons.auto_awesome_rounded),
                      suffixIcon: Padding(
                        padding: const EdgeInsets.all(6.0),
                        child: GoldButton(
                          text: 'Send',
                          height: 36.0,
                          icon: Icons.arrow_upward_rounded,
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text('Chat model synthesis arrives in Phase 2.'),
                                backgroundColor: isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurfaceElevated,
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              // Secondary luxury highlights row
              Row(
                children: [
                  Expanded(
                    child: GlassCard(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.shield_outlined, color: goldColor, size: 24.0),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            'Zero Telemetry Leak',
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 17.0,
                              fontWeight: FontWeight.w700,
                              color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                            ),
                          ),
                          const SizedBox(height: 4.0),
                          Text(
                            'Offline encrypted memory and sandbox compliance built in.',
                            style: GoogleFonts.inter(
                              fontSize: 13.0,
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
                          Icon(Icons.speed_rounded, color: goldColor, size: 24.0),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            'Native Performance',
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 17.0,
                              fontWeight: FontWeight.w700,
                              color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                            ),
                          ),
                          const SizedBox(height: 4.0),
                          Text(
                            'Hardware-accelerated rendering on Android, iOS, Windows, Linux.',
                            style: GoogleFonts.inter(
                              fontSize: 13.0,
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
