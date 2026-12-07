import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hitech/features/briefing/presentation/widgets/economic_calendar_helpers.dart';

/// Skeleton loading placeholder shown while initial live calendar/snapshot loads.
class CalendarSkeletonView extends StatelessWidget {
  final int rows;

  const CalendarSkeletonView({super.key, this.rows = 4});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final boxColor = isDark
        ? Colors.white.withValues(alpha: 0.06)
        : Colors.black.withValues(alpha: 0.05);
    final innerColor = isDark
        ? Colors.white.withValues(alpha: 0.09)
        : Colors.black.withValues(alpha: 0.08);

    Widget bar({double? width, double height = 12.0}) => Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: innerColor,
            borderRadius: BorderRadius.circular(6.0),
          ),
        );

    return Semantics(
      label: 'Loading economic calendar',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: List.generate(rows, (index) {
          return Container(
            margin: const EdgeInsets.only(bottom: 10.0),
            padding: const EdgeInsets.all(14.0),
            decoration: BoxDecoration(
              color: boxColor,
              borderRadius: BorderRadius.circular(12.0),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    bar(width: 56.0, height: 18.0),
                    const SizedBox(width: 10.0),
                    Expanded(child: bar(height: 14.0)),
                    const SizedBox(width: 16.0),
                    bar(width: 72.0, height: 18.0),
                  ],
                ),
                const SizedBox(height: 10.0),
                Row(
                  children: [
                    bar(width: 90.0),
                    const SizedBox(width: 14.0),
                    bar(width: 90.0),
                    const SizedBox(width: 14.0),
                    bar(width: 80.0),
                  ],
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}

/// Stale-data warning pill displaying age such as 'updated 12 min ago'.
class CalendarStaleBadge extends StatelessWidget {
  final String? fetchedAtIso;

  const CalendarStaleBadge({super.key, required this.fetchedAtIso});

  @override
  Widget build(BuildContext context) {
    final ageLabel = formatStaleAgeLabel(fetchedAtIso);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9.0, vertical: 4.0),
      decoration: BoxDecoration(
        color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999.0),
        border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.history_rounded, size: 13.0, color: Color(0xFFF59E0B)),
          const SizedBox(width: 5.0),
          Text(
            'Stale · $ageLabel',
            style: GoogleFonts.inter(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: const Color(0xFFF59E0B),
            ),
          ),
        ],
      ),
    );
  }
}

/// Clear unavailable/error card with Retry action and zero fabricated events.
class CalendarErrorCard extends StatelessWidget {
  final String? errorCode;
  final VoidCallback? onRetry;

  const CalendarErrorCard({
    super.key,
    this.errorCode,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final mutedColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24.0),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.03)
            : Colors.black.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(14.0),
        border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          const Icon(Icons.event_busy_rounded, size: 36.0, color: Color(0xFFEF4444)),
          const SizedBox(height: 10.0),
          Text(
            'Calendar unavailable',
            style: GoogleFonts.inter(
              fontSize: 15.0,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
          const SizedBox(height: 6.0),
          Text(
            errorCode != null && errorCode!.isNotEmpty
                ? 'Live economic calendar feed could not be reached ($errorCode).'
                : 'No live economic calendar events are available right now.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 12.5, color: mutedColor),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 12.0),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 16.0),
              label: const Text('Retry'),
            ),
          ],
        ],
      ),
    );
  }
}
