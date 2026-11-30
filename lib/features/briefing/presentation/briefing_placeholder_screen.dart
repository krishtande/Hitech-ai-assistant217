import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/section_header.dart';

class BriefingPlaceholderScreen extends StatelessWidget {
  const BriefingPlaceholderScreen({super.key});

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
                title: 'Executive Daily Briefing',
                subtitle: 'High-signal distillation of your agenda, intelligence feeds, and critical actions',
              ),
              const SizedBox(height: AppSpacing.lg),
              // Main GlassCard announcement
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
                      child: Icon(Icons.wb_sunny_rounded, color: goldColor, size: 28.0),
                    ),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Daily Executive Digest · Coming Soon',
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 20.0,
                              fontWeight: FontWeight.w700,
                              color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                            ),
                          ),
                          const SizedBox(height: 4.0),
                          Text(
                            'Personalized agenda synthesis, market monitors, and action items will sync here seamlessly in Phase 2.',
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
                'UPCOMING CAPABILITIES',
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 2.0,
                  color: goldColor,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              // Grid of preview cards
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: MediaQuery.of(context).size.width > 768 ? 3 : 1,
                mainAxisSpacing: AppSpacing.md,
                crossAxisSpacing: AppSpacing.md,
                childAspectRatio: MediaQuery.of(context).size.width > 768 ? 1.4 : 2.5,
                children: const [
                  _BriefingModulePreview(
                    title: 'Schedule Optimization',
                    desc: 'Calendar synthesis with travel buffers and context reminders.',
                    icon: Icons.calendar_today_rounded,
                  ),
                  _BriefingModulePreview(
                    title: 'Strategic Highlights',
                    desc: 'Real-time summarization of your priority topics and communications.',
                    icon: Icons.lightbulb_outline_rounded,
                  ),
                  _BriefingModulePreview(
                    title: 'Market & Macro Signals',
                    desc: 'Discreet sentiment and volatility monitors tailored to your holdings.',
                    icon: Icons.insights_rounded,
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

class _BriefingModulePreview extends StatelessWidget {
  final String title;
  final String desc;
  final IconData icon;

  const _BriefingModulePreview({
    required this.title,
    required this.desc,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;

    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: goldColor, size: 22.0),
          const SizedBox(height: AppSpacing.sm),
          Text(
            title,
            style: GoogleFonts.playfairDisplay(
              fontSize: 16.0,
              fontWeight: FontWeight.w700,
              color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
            ),
          ),
          const SizedBox(height: 4.0),
          Text(
            desc,
            style: GoogleFonts.inter(
              fontSize: 12.0,
              color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
