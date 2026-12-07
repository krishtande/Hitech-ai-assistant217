import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hitech/features/chat/state/chat_controller.dart';
import 'package:hitech/shared/widgets/glass_card.dart';

class QuickActionsCard extends ConsumerWidget {
  final List<String> actions;

  const QuickActionsCard({super.key, required this.actions});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appTheme = context.appTheme;
    final gold = appTheme.primary;
    final textColor = appTheme.text;
    final mutedColor = appTheme.mutedText;
    final badgeFg = gold.computeLuminance() > 0.45 ? const Color(0xFF0A0A0C) : Colors.white;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.flash_on_rounded, color: gold, size: 20.0),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                'Recommended Actions',
                style: GoogleFonts.playfairDisplay(
                  fontSize: 18.0,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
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
                gradient: appTheme.subtleSurfaceGradient,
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
                            color: mutedColor,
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
                            color: badgeFg,
                          ),
                        ),
                        const SizedBox(width: 4.0),
                        Icon(Icons.arrow_forward_rounded, color: badgeFg, size: 14.0),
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
                        color: mutedColor,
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
