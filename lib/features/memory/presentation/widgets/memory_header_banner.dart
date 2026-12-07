import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/shared/widgets/gold_button.dart';

class MemoryHeaderBanner extends StatelessWidget {
  final int totalCount;
  final int pinnedCount;
  final bool isContextInjectionEnabled;
  final VoidCallback onToggleInjection;
  final VoidCallback onAddMemory;

  const MemoryHeaderBanner({
    super.key,
    required this.totalCount,
    required this.pinnedCount,
    required this.isContextInjectionEnabled,
    required this.onToggleInjection,
    required this.onAddMemory,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Security status pill
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
          decoration: BoxDecoration(
            color: gold.withValues(alpha: 0.12),
            borderRadius: AppRadius.pillBorderRadius,
            border: Border.all(color: gold.withValues(alpha: 0.35), width: 1.0),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline_rounded, color: gold, size: 13.0),
              const SizedBox(width: 6.0),
              Text(
                'ZERO-KNOWLEDGE ENCRYPTED · ON-DEVICE VAULT',
                style: GoogleFonts.inter(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                  color: gold,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        // Title and Add button row
        LayoutBuilder(
          builder: (context, constraints) {
            final isMobile = constraints.maxWidth < 650;

            final titleWidget = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cognitive Memory Vault',
                  style: GoogleFonts.playfairDisplay(
                    fontSize: isMobile ? 26.0 : 34.0,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    color: textColor,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 4.0),
                Text(
                  '$totalCount contextual entities retained · $pinnedCount active in prompt context',
                  style: GoogleFonts.inter(
                    fontSize: 14.0,
                    fontWeight: FontWeight.w400,
                    color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                  ),
                ),
              ],
            );

            final actionsWidget = Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                // Context Injection Toggle Pill
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurfaceElevated,
                    borderRadius: AppRadius.pillBorderRadius,
                    border: Border.all(
                      color: isContextInjectionEnabled
                          ? gold
                          : (isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Live Prompt Injection',
                        style: GoogleFonts.inter(
                          fontSize: 12.0,
                          fontWeight: FontWeight.w600,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(width: 8.0),
                      Switch(
                        value: isContextInjectionEnabled,
                        onChanged: (_) => onToggleInjection(),
                        activeThumbColor: gold,
                        activeTrackColor: gold.withValues(alpha: 0.35),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ],
                  ),
                ),

                GoldButton(
                  text: 'New Fact',
                  icon: Icons.add_rounded,
                  onPressed: onAddMemory,
                ),
              ],
            );

            if (isMobile) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  titleWidget,
                  const SizedBox(height: AppSpacing.md),
                  actionsWidget,
                ],
              );
            }

            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: titleWidget),
                const SizedBox(width: AppSpacing.md),
                actionsWidget,
              ],
            );
          },
        ),
      ],
    );
  }
}
