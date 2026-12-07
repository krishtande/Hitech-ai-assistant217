import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/features/briefing/presentation/widgets/economic_calendar_helpers.dart';
import 'package:hitech/shared/widgets/glass_card.dart';

/// Event row showing IST/UTC/Local clock, Forecast/Previous/Actual (with better/worse colors),
/// tap-to-expand 'What this means' explanation, and 'Ask HiTech' action button.
class EconomicEventRow extends StatefulWidget {
  final EconomicEventItem event;
  final String timezoneMode;
  final ValueChanged<EconomicEventItem>? onAskHiTech;
  final ValueChanged<String>? onEventTap;

  const EconomicEventRow({
    super.key,
    required this.event,
    this.timezoneMode = 'IST',
    this.onAskHiTech,
    this.onEventTap,
  });

  @override
  State<EconomicEventRow> createState() => _EconomicEventRowState();
}

class _EconomicEventRowState extends State<EconomicEventRow> {
  bool _expanded = false;

  Color _impactColor(String impact) {
    switch (impact.toLowerCase()) {
      case 'high':
        return const Color(0xFFEF4444);
      case 'medium':
        return const Color(0xFFF59E0B);
      case 'holiday':
        return const Color(0xFF38BDF8);
      default:
        return const Color(0xFF6B7280);
    }
  }

  Color _actualColor(ActualOutcome outcome, Color fallback) {
    switch (outcome) {
      case ActualOutcome.better:
        return const Color(0xFF10B981);
      case ActualOutcome.worse:
        return const Color(0xFFEF4444);
      case ActualOutcome.neutral:
      case ActualOutcome.pending:
        return fallback;
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.event;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;
    final mutedColor = isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText;
    final impactColor = _impactColor(e.impact);
    final outcome = evaluateActualOutcome(e);
    final actualColor = _actualColor(outcome, textColor);
    final hasActual = e.actual != '--' && e.actual.trim().isNotEmpty;

    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
      child: InkWell(
        onTap: () {
          setState(() => _expanded = !_expanded);
          widget.onEventTap?.call(e.title);
        },
        borderRadius: BorderRadius.circular(10.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Time + Currency column
                SizedBox(
                  width: 92.0,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        formatEventClock(e, timezoneMode: widget.timezoneMode),
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: gold,
                        ),
                      ),
                      const SizedBox(height: 5.0),
                      Row(
                        children: [
                          Text(e.flag, style: const TextStyle(fontSize: 13.0)),
                          const SizedBox(width: 4.0),
                          Text(
                            e.currency,
                            style: GoogleFonts.inter(
                              fontSize: 11.0,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4.0),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
                        decoration: BoxDecoration(
                          color: impactColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(4.0),
                        ),
                        child: Text(
                          e.impact.toUpperCase(),
                          style: GoogleFonts.inter(
                            fontSize: 9.0,
                            fontWeight: FontWeight.w800,
                            color: impactColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10.0),

                // Main event info + Forecast / Previous / Actual
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              e.title,
                              style: GoogleFonts.inter(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: textColor,
                              ),
                            ),
                          ),
                          if (e.status == 'live')
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEF4444).withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(4.0),
                              ),
                              child: Text(
                                'LIVE',
                                style: GoogleFonts.inter(
                                  fontSize: 9.0,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFFEF4444),
                                ),
                              ),
                            ),
                          const SizedBox(width: 4.0),
                          Icon(
                            _expanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            size: 18.0,
                            color: mutedColor,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6.0),
                      Wrap(
                        spacing: 14.0,
                        runSpacing: 4.0,
                        children: [
                          _metricLabel('Forecast', e.forecast, textColor, mutedColor),
                          _metricLabel('Previous', e.previous, textColor, mutedColor),
                          if (hasActual)
                            _metricLabel(
                              'Actual',
                              e.actual,
                              actualColor,
                              mutedColor,
                              boldValue: true,
                              badgeOutcome: outcome,
                            ),
                        ],
                      ),
                      if (e.latestReleasedValue != null &&
                          e.latestReleasedValue!.isNotEmpty) ...[
                        const SizedBox(height: 4.0),
                        Text(
                          'FRED Latest${e.latestReleasedPeriod != null ? ' (${e.latestReleasedPeriod})' : ''}: ${e.latestReleasedValue}',
                          style: GoogleFonts.inter(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF10B981),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // Direct 'Ask HiTech' button on each event row
                const SizedBox(width: 8.0),
                TextButton.icon(
                  onPressed: widget.onAskHiTech == null
                      ? null
                      : () => widget.onAskHiTech!(e),
                  style: TextButton.styleFrom(
                    foregroundColor: gold,
                    backgroundColor: gold.withValues(alpha: 0.10),
                    padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 6.0),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.auto_awesome_rounded, size: 14.0),
                  label: Text(
                    'Ask HiTech',
                    style: GoogleFonts.inter(
                      fontSize: 11.0,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),

            // Expandable 'What this means' detail drawer
            if (_expanded) ...[
              const SizedBox(height: 10.0),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12.0),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.04)
                      : Colors.black.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(10.0),
                  border: Border.all(color: gold.withValues(alpha: 0.18)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'What this means',
                      style: GoogleFonts.inter(
                        fontSize: 11.0,
                        fontWeight: FontWeight.w800,
                        color: gold,
                      ),
                    ),
                    const SizedBox(height: 4.0),
                    Text(
                      buildWhatThisMeansText(e),
                      style: GoogleFonts.inter(
                        fontSize: 12.0,
                        height: 1.45,
                        color: textColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _metricLabel(
    String label,
    String value,
    Color valueColor,
    Color mutedColor, {
    bool boldValue = false,
    ActualOutcome? badgeOutcome,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label: ',
          style: GoogleFonts.inter(fontSize: 11.0, color: mutedColor),
        ),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 11.5,
            fontWeight: boldValue ? FontWeight.w800 : FontWeight.w600,
            color: valueColor,
          ),
        ),
        if (badgeOutcome == ActualOutcome.better)
          const Padding(
            padding: EdgeInsets.only(left: 3.0),
            child: Icon(Icons.arrow_upward_rounded, size: 12.0, color: Color(0xFF10B981)),
          )
        else if (badgeOutcome == ActualOutcome.worse)
          const Padding(
            padding: EdgeInsets.only(left: 3.0),
            child: Icon(Icons.arrow_downward_rounded, size: 12.0, color: Color(0xFFEF4444)),
          ),
      ],
    );
  }
}
