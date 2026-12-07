import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';

/// Displays deterministic Market Mood chip (risk-on / risk-off / mixed) and the 5-line Hinglish AI brief.
class MarketMoodBriefCard extends StatelessWidget {
  final MarketSnapshotData? snapshot;
  final MarketBriefData? brief;
  final bool isLoading;
  final String? error;

  const MarketMoodBriefCard({
    super.key,
    required this.snapshot,
    required this.brief,
    this.isLoading = false,
    this.error,
  });

  (String label, Color color) _moodVisuals(String mood) {
    switch (mood.toLowerCase()) {
      case 'risk-on':
        return ('RISK-ON', const Color(0xFF10B981));
      case 'risk-off':
        return ('RISK-OFF', const Color(0xFFEF4444));
      default:
        return ('MIXED', const Color(0xFFF59E0B));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;
    final mutedColor = isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText;
    final activeMood = brief?.mood.isNotEmpty == true
        ? brief!.mood
        : (snapshot?.mood ?? 'mixed');
    final (moodLabel, moodColor) = _moodVisuals(activeMood);
    final reasons = snapshot?.reasons ?? const <String>[];
    final lines = brief?.lines ?? const <String>[];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18.0),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF16171E).withValues(alpha: 0.90)
            : Colors.white,
        borderRadius: BorderRadius.circular(18.0),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.09)
              : Colors.black.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
                decoration: BoxDecoration(
                  color: moodColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999.0),
                  border: Border.all(color: moodColor.withValues(alpha: 0.45)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7.0,
                      height: 7.0,
                      decoration: BoxDecoration(color: moodColor, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 6.0),
                    Text(
                      'Mood: $moodLabel',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: moodColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10.0),
              Text(
                'AI Macro Brief',
                style: GoogleFonts.inter(
                  fontSize: 13.0,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
              const Spacer(),
              if (brief?.cached == true)
                Text(
                  'Cached 10m',
                  style: GoogleFonts.inter(fontSize: 10.5, color: mutedColor),
                ),
            ],
          ),
          if (reasons.isNotEmpty) ...[
            const SizedBox(height: 10.0),
            Wrap(
              spacing: 6.0,
              runSpacing: 6.0,
              children: reasons.map((r) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.05)
                        : Colors.black.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(8.0),
                  ),
                  child: Text(
                    r,
                    style: GoogleFonts.inter(fontSize: 11.0, color: mutedColor),
                  ),
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 12.0),
          if (isLoading && lines.isEmpty)
            Column(
              children: List.generate(
                3,
                (_) => Container(
                  height: 12.0,
                  margin: const EdgeInsets.only(bottom: 8.0),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.06)
                        : Colors.black.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(6.0),
                  ),
                ),
              ),
            )
          else if (lines.isEmpty)
            Text(
              error != null && error!.isNotEmpty
                  ? 'AI market brief unavailable right now ($error).'
                  : 'AI market brief unavailable right now.',
              style: GoogleFonts.inter(fontSize: 12.5, color: mutedColor),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ...List.generate(lines.length, (i) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6.0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${i + 1}. ',
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: gold,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            lines[i],
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              height: 1.45,
                              color: textColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 6.0),
                Text(
                  brief?.footer ?? 'AI summary from live data, not financial advice',
                  style: GoogleFonts.inter(
                    fontSize: 10.5,
                    fontStyle: FontStyle.italic,
                    color: mutedColor,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
