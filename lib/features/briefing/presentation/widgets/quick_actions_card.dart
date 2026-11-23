import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hitech/features/chat/state/chat_controller.dart';
import 'package:hitech/shared/widgets/glass_card.dart';

class QuickActionsCard extends ConsumerWidget {
  final List<String> actions;

  const QuickActionsCard({super.key, required this.actions});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.flash_on_rounded, color: gold, size: 20.0),
            const SizedBox(width: AppSpacing.sm),
            Text(
              'Recommended Strategic Actions',
              style: GoogleFonts.playfairDisplay(
                fontSize: 18.0,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),

        // Featured Primary "Plan My Day" Action Card
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              ref.read(chatControllerProvider.notifier).newChat();
              ref.read(chatControllerProvider.notifier).sendMessage('Plan my day');
              context.go('/chat');
            },
            borderRadius: AppRadius.mdBorderRadius,
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                gradient: AppColors.subtleGoldSurfaceGradient,
                borderRadius: AppRadius.mdBorderRadius,
                border: Border.all(
                  color: gold.withValues(alpha: 0.5),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: gold.withValues(alpha: 0.12),
                    blurRadius: 16.0,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 40.0,
                    height: 40.0,
                    decoration: BoxDecoration(
                      color: gold.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.calendar_today_outlined, color: gold, size: 20.0),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Plan My Day & Operating Schedule',
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: 2.0),
                        Text(
                          'Calibrate peak focus windows, meeting milestones & priority deep work blocks',
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 6.0),
                    decoration: BoxDecoration(
                      color: gold,
                      borderRadius: AppRadius.pillBorderRadius,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Plan Now',
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.black,
                          ),
                        ),
                        const SizedBox(width: 4.0),
                        const Icon(Icons.arrow_forward_rounded, color: Colors.black, size: 14.0),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: actions.length,
          separatorBuilder: (context, index) => const SizedBox(height: AppSpacing.sm),
          itemBuilder: (context, index) {
            final actionText = actions[index];

            return Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  ref.read(chatControllerProvider.notifier).newChat();
                  ref.read(chatControllerProvider.notifier).sendMessage(actionText);
                  context.go('/chat');
                },
                borderRadius: AppRadius.mdBorderRadius,
                child: GlassCard(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 12.0),
                  child: Row(
                    children: [
                      Container(
                        width: 32.0,
                        height: 32.0,
                        decoration: BoxDecoration(
                          color: gold.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.arrow_forward_rounded, color: gold, size: 16.0),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Text(
                          actionText,
                          style: GoogleFonts.inter(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: textColor,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                        size: 20.0,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
