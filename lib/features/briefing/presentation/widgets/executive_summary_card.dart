import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/gold_button.dart';

class ExecutiveSummaryCard extends StatelessWidget {
  final String summary;
  final List<String> takeaways;

  const ExecutiveSummaryCard({
    super.key,
    required this.summary,
    required this.takeaways,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;

    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            children: [
              Container(
                width: 38.0,
                height: 38.0,
                decoration: BoxDecoration(
                  gradient: AppColors.goldGradient,
                  borderRadius: AppRadius.smBorderRadius,
                  boxShadow: AppShadows.goldAura(opacity: 0.25, blur: 12.0),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: Color(0xFF0A0A0C),
                  size: 20.0,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'AI EXECUTIVE SYNTHESIS',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        color: gold,
                      ),
                    ),
                    Text(
                      'Strategic Digest & Key Takeaways',
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 18.0,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Main Summary Text
          Text(
            summary,
            style: GoogleFonts.inter(
              fontSize: 14.5,
              height: 1.6,
              fontWeight: FontWeight.w400,
              color: isDark ? AppColors.ivoryText.withValues(alpha: 0.92) : AppColors.darkCharcoalText,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // Divider
          Container(
            height: 1.0,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  gold.withValues(alpha: 0.4),
                  gold.withValues(alpha: 0.05),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Takeaways list
          Text(
            'KEY SIGNALS & TAKEAWAYS',
            style: GoogleFonts.inter(
              fontSize: 11.0,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
              color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),

          ...takeaways.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 7.0, right: 10.0),
                      width: 5.0,
                      height: 5.0,
                      decoration: BoxDecoration(
                        color: gold,
                        shape: BoxShape.circle,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        item,
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          height: 1.45,
                          fontWeight: FontWeight.w500,
                          color: textColor,
                        ),
                      ),
                    ),
                  ],
                ),
              )),

          const SizedBox(height: AppSpacing.lg),

          // Action Buttons
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              GoldButton(
                text: 'Deep Dive in Chat',
                icon: Icons.chat_bubble_outline_rounded,
                onPressed: () {
                  context.go('/chat');
                },
              ),
              OutlinedButton.icon(
                onPressed: () {
                  final textToCopy = '$summary\n\nTakeaways:\n${takeaways.map((t) => '• $t').join('\n')}';
                  Clipboard.setData(ClipboardData(text: textToCopy));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Row(
                        children: [
                          const Icon(Icons.check_circle_outline, color: AppColors.champagneGold, size: 18),
                          const SizedBox(width: AppSpacing.sm),
                          Text(
                            'Executive synthesis copied to clipboard',
                            style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                      behavior: SnackBarBehavior.floating,
                      duration: const Duration(seconds: 2),
                      backgroundColor: const Color(0xFF191822),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: AppColors.champagneGold.withValues(alpha: 0.3)),
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.copy_rounded, size: 16.0),
                label: Text(
                  'Copy Digest',
                  style: GoogleFonts.inter(fontSize: 13.0, fontWeight: FontWeight.w600),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: textColor,
                  side: BorderSide(
                    color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                  ),
                  shape: const RoundedRectangleBorder(
                    borderRadius: AppRadius.pillBorderRadius,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
