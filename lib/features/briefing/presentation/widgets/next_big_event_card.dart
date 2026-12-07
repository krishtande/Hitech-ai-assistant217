import 'dart:async';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/features/briefing/presentation/widgets/economic_calendar_helpers.dart';

/// Top hero card highlighting the soonest upcoming/live High-impact release with a live 1s countdown.
class NextBigEventCard extends StatefulWidget {
  final List<EconomicEventItem> events;
  final String timezoneMode;
  final String? calendarError;
  final bool isLoading;
  final void Function(EconomicEventItem event)? onAskHiTech;

  const NextBigEventCard({
    super.key,
    required this.events,
    this.timezoneMode = 'IST',
    this.calendarError,
    this.isLoading = false,
    this.onAskHiTech,
  });

  @override
  State<NextBigEventCard> createState() => _NextBigEventCardState();
}

class _NextBigEventCardState extends State<NextBigEventCard> {
  Timer? _tickTimer;

  @override
  void initState() {
    super.initState();
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    super.dispose();
  }

  EconomicEventItem? _pickNextBigEvent() {
    final nowUtc = DateTime.now().toUtc();
    final highImpact = widget.events
        .where((e) => e.impact.toLowerCase() == 'high')
        .toList();
    if (highImpact.isEmpty) return null;

    EconomicEventItem? bestUpcoming;
    DateTime? bestTime;
    for (final ev in highImpact) {
      final dt = parseEventUtc(ev);
      if (dt == null) {
        bestUpcoming ??= ev;
        continue;
      }
      final isLiveOrUpcoming = ev.status == 'live' ||
          ev.status == 'upcoming' ||
          dt.isAfter(nowUtc.subtract(const Duration(minutes: 15)));
      if (isLiveOrUpcoming && (bestTime == null || dt.isBefore(bestTime))) {
        bestTime = dt;
        bestUpcoming = ev;
      }
    }
    return bestUpcoming;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;
    final mutedColor = isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText;
    final nextEvent = _pickNextBigEvent();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18.0),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF16171E).withValues(alpha: 0.92)
            : Colors.white,
        borderRadius: BorderRadius.circular(18.0),
        border: Border.all(color: gold.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.05),
            blurRadius: 16.0,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.bolt_rounded, size: 17.0, color: gold),
              const SizedBox(width: 6.0),
              Text(
                'Next big event',
                style: GoogleFonts.inter(
                  fontSize: 12.0,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                  color: gold,
                ),
              ),
              const Spacer(),
              if (nextEvent != null)
                _buildCountdownPill(nextEvent),
            ],
          ),
          const SizedBox(height: 10.0),
          if (widget.isLoading && widget.events.isEmpty)
            Container(
              height: 44.0,
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : Colors.black.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(8.0),
              ),
            )
          else if (widget.calendarError != null && widget.events.isEmpty)
            Text(
              'Calendar unavailable',
              style: GoogleFonts.inter(
                fontSize: 15.0,
                fontWeight: FontWeight.w700,
                color: mutedColor,
              ),
            )
          else if (nextEvent == null)
            Text(
              'No upcoming high-impact events scheduled right now.',
              style: GoogleFonts.inter(
                fontSize: 14.0,
                fontWeight: FontWeight.w600,
                color: mutedColor,
              ),
            )
          else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(nextEvent.flag, style: const TextStyle(fontSize: 20.0)),
                const SizedBox(width: 8.0),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nextEvent.title,
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 19.0,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 4.0),
                      Text(
                        '${nextEvent.currency} • ${nextEvent.date} · ${formatEventClock(nextEvent, timezoneMode: widget.timezoneMode)}'
                        ' • Forecast: ${nextEvent.forecast} • Previous: ${nextEvent.previous}',
                        style: GoogleFonts.inter(
                          fontSize: 12.0,
                          fontWeight: FontWeight.w500,
                          color: mutedColor,
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.onAskHiTech != null) ...[
                  const SizedBox(width: 10.0),
                  FilledButton.icon(
                    onPressed: () => widget.onAskHiTech!(nextEvent),
                    style: FilledButton.styleFrom(
                      backgroundColor: gold.withValues(alpha: 0.18),
                      foregroundColor: gold,
                      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
                    ),
                    icon: const Icon(Icons.auto_awesome_rounded, size: 15.0),
                    label: Text(
                      'Ask HiTech',
                      style: GoogleFonts.inter(fontSize: 12.0, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCountdownPill(EconomicEventItem ev) {
    final targetUtc = parseEventUtc(ev);
    final label = targetUtc != null
        ? formatCountdownLabel(targetUtc, status: ev.status)
        : (ev.minutesToEvent != null ? 'In ${ev.minutesToEvent}m' : 'UPCOMING');
    final isLive = label == 'LIVE NOW';
    final badgeColor = isLive ? const Color(0xFFEF4444) : const Color(0xFF10B981);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
      decoration: BoxDecoration(
        color: badgeColor.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999.0),
        border: Border.all(color: badgeColor.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: GoogleFonts.jetBrainsMono(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: badgeColor,
        ),
      ),
    );
  }
}
