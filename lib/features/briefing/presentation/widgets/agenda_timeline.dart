import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/shared/widgets/glass_card.dart';

class AgendaTimeline extends StatelessWidget {
  final List<AgendaItem> agenda;
  final ValueChanged<String> onToggleItem;

  const AgendaTimeline({
    super.key,
    required this.agenda,
    required this.onToggleItem,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.calendar_today_rounded, color: gold, size: 20.0),
            const SizedBox(width: AppSpacing.sm),
            Text(
              "Today's Strategic Engagements",
              style: GoogleFonts.playfairDisplay(
                fontSize: 18.0,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const Spacer(),
            Text(
              '${agenda.where((a) => a.isCompleted).length}/${agenda.length} Completed',
              style: GoogleFonts.inter(
                fontSize: 12.0,
                fontWeight: FontWeight.w600,
                color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),

        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: agenda.length,
          separatorBuilder: (context, index) => const SizedBox(height: AppSpacing.sm),
          itemBuilder: (context, index) {
            final item = agenda[index];

            Color priorityColor;
            switch (item.priority) {
              case 'Critical':
                priorityColor = const Color(0xFFE11D48); // Rose red
                break;
              case 'Strategic':
                priorityColor = gold;
                break;
              default:
                priorityColor = const Color(0xFF64748B); // Slate
            }

            return GlassCard(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Checkbox
                      Transform.scale(
                        scale: 0.9,
                        child: Checkbox(
                          value: item.isCompleted,
                          onChanged: (_) => onToggleItem(item.id),
                          activeColor: gold,
                          checkColor: const Color(0xFF0A0A0C),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4.0),
                          ),
                          side: BorderSide(
                            color: gold.withValues(alpha: 0.5),
                            width: 1.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4.0),

                      // Time Badge
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                        decoration: BoxDecoration(
                          color: (isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurfaceElevated),
                          borderRadius: AppRadius.smBorderRadius,
                          border: Border.all(
                            color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                          ),
                        ),
                        child: Text(
                          item.time,
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: gold,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),

                      // Title & Location
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              style: GoogleFonts.inter(
                                fontSize: 14.0,
                                fontWeight: FontWeight.w600,
                                color: item.isCompleted
                                    ? (isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText)
                                    : textColor,
                                decoration: item.isCompleted ? TextDecoration.lineThrough : null,
                              ),
                            ),
                            const SizedBox(height: 3.0),
                            Row(
                              children: [
                                Icon(
                                  Icons.location_on_outlined,
                                  size: 13.0,
                                  color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                                ),
                                const SizedBox(width: 4.0),
                                Expanded(
                                  child: Text(
                                    item.location,
                                    style: GoogleFonts.inter(
                                      fontSize: 12.0,
                                      color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),

                      // Priority Pill
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                        decoration: BoxDecoration(
                          color: priorityColor.withValues(alpha: 0.14),
                          borderRadius: AppRadius.pillBorderRadius,
                          border: Border.all(color: priorityColor.withValues(alpha: 0.35)),
                        ),
                        child: Text(
                          item.priority.toUpperCase(),
                          style: GoogleFonts.inter(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                            color: priorityColor,
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Preparation Note Card & Prep in Chat button
                  if (item.preparationNote.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
                      margin: const EdgeInsets.only(left: 42.0),
                      decoration: BoxDecoration(
                        color: gold.withValues(alpha: 0.05),
                        borderRadius: AppRadius.smBorderRadius,
                        border: Border.all(color: gold.withValues(alpha: 0.15)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.lightbulb_outline_rounded, size: 15.0, color: gold),
                          const SizedBox(width: 8.0),
                          Expanded(
                            child: Text(
                              item.preparationNote,
                              style: GoogleFonts.inter(
                                fontSize: 12.0,
                                fontStyle: FontStyle.italic,
                                color: isDark ? AppColors.ivoryText.withValues(alpha: 0.85) : AppColors.darkCharcoalText,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8.0),
                          TextButton(
                            onPressed: () {
                              context.go('/chat');
                            },
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                              visualDensity: VisualDensity.compact,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Prep in Chat',
                                  style: GoogleFonts.inter(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: gold,
                                  ),
                                ),
                                const SizedBox(width: 3.0),
                                Icon(Icons.arrow_forward_rounded, size: 12.0, color: gold),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
