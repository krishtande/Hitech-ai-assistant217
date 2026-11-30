import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/shared/widgets/glass_card.dart';

class CognitiveGraphCard extends StatelessWidget {
  final int pinnedCount;
  final bool isInjectionActive;

  const CognitiveGraphCard({
    super.key,
    required this.pinnedCount,
    required this.isInjectionActive,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;

    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32.0,
                height: 32.0,
                decoration: BoxDecoration(
                  color: gold.withValues(alpha: 0.12),
                  borderRadius: AppRadius.smBorderRadius,
                ),
                child: Icon(Icons.hub_outlined, color: gold, size: 18.0),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ACTIVE CONTEXT INJECTION PIPELINE',
                      style: GoogleFonts.inter(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                        color: gold,
                      ),
                    ),
                    Text(
                      isInjectionActive
                          ? 'Synchronized with Active Neural Context ($pinnedCount items pinned)'
                          : 'Context Injection Paused (Assistant running in zero-history mode)',
                      style: GoogleFonts.inter(
                        fontSize: 13.0,
                        fontWeight: FontWeight.w500,
                        color: isInjectionActive ? textColor : (isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
                decoration: BoxDecoration(
                  color: isInjectionActive
                      ? const Color(0xFF10B981).withValues(alpha: 0.15)
                      : const Color(0xFF64748B).withValues(alpha: 0.15),
                  borderRadius: AppRadius.pillBorderRadius,
                  border: Border.all(
                    color: isInjectionActive
                        ? const Color(0xFF10B981).withValues(alpha: 0.4)
                        : const Color(0xFF64748B).withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6.0,
                      height: 6.0,
                      decoration: BoxDecoration(
                        color: isInjectionActive ? const Color(0xFF10B981) : const Color(0xFF64748B),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5.0),
                    Text(
                      isInjectionActive ? 'ACTIVE' : 'MUTED',
                      style: GoogleFonts.inter(
                        fontSize: 10.0,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: isInjectionActive ? const Color(0xFF10B981) : const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
            decoration: BoxDecoration(
              color: isDark ? AppColors.onyxBackground : AppColors.pearlBackground,
              borderRadius: AppRadius.smBorderRadius,
              border: Border.all(
                color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                width: 0.8,
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.terminal_rounded, size: 14.0, color: gold),
                const SizedBox(width: 8.0),
                Expanded(
                  child: Text(
                    '<system_context> [Active Memory: 5 constraints, 2 entities, BLUF formatting active] </system_context>',
                    style: GoogleFonts.jetBrainsMono(
                      fontSize: 11.5,
                      color: isDark ? AppColors.champagneGoldLight : AppColors.champagneGoldDeep,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
