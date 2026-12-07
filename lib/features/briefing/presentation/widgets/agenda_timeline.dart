import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/shared/widgets/glass_card.dart';

class AgendaTimeline extends StatelessWidget {
  final List<AgendaItem> agenda;
  final bool isDemoData;
  final ValueChanged<String> onToggleItem;

  const AgendaTimeline({
    super.key,
    required this.agenda,
    this.isDemoData = true,
    required this.onToggleItem,
  });

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final gold = appTheme.primary;
    final textColor = appTheme.text;
    final mutedColor = appTheme.mutedText;
    final checkFg = gold.computeLuminance() > 0.45 ? const Color(0xFF0A0A0C) : Colors.white;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: 6.0,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.calendar_today_rounded, color: gold, size: 20.0),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  "Today's Schedule",
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 18.0,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
                if (isDemoData) ...[
                  const SizedBox(width: 8.0),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7.0, vertical: 2.0),
                    decoration: BoxDecoration(
                      color: appTheme.warning.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(6.0),
                    ),
                    child: Text(
                      'Demo',
                      style: GoogleFonts.inter(
                        fontSize: 10.0,
                        fontWeight: FontWeight.w700,
                        color: appTheme.warning,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            Text(
              '${agenda.where((a) => a.isCompleted).length}/${agenda.length} Completed',
              style: GoogleFonts.inter(
                fontSize: 12.0,
                fontWeight: FontWeight.w600,
                color: mutedColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),

        if (agenda.isEmpty)
          GlassCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Text(
              'No items scheduled for today.',
              style: GoogleFonts.inter(fontSize: 13.0, color: mutedColor),
            ),
          )
        else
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
                priorityColor = appTheme.error;
                break;
              case 'Strategic':
                priorityColor = gold;
                break;
              default:
                priorityColor = mutedColor;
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
                          checkColor: checkFg,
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
                          color: appTheme.surfaceHigh,
                          borderRadius: AppRadius.smBorderRadius,
                          border: Border.all(color: appTheme.border),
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
                                color: item.isCompleted ? mutedColor : textColor,
                                decoration: item.isCompleted ? TextDecoration.lineThrough : null,
                              ),
                            ),
                            const SizedBox(height: 3.0),
                            Row(
                              children: [
                                Icon(
                                  Icons.location_on_outlined,
                                  size: 13.0,
                                  color: mutedColor,
                                ),
                                const SizedBox(width: 4.0),
                                Expanded(
                                  child: Text(
                                    item.location,
                                    style: GoogleFonts.inter(
                                      fontSize: 12.0,
                                      color: mutedColor,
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
                                color: textColor.withValues(alpha: 0.85),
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
