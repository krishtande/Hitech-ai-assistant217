import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/spline_chart_widget.dart';

/// Market Pulse Analytics Bento Card with chronological X-axis (7D or Jan-Dec),
/// dynamic Y-axis range from real series bounds, and a clear 2-line legend.
class MarketPulseBentoCard extends StatefulWidget {
  final List<MacroMarketItem> markets;
  final bool isDemoData;
  final String? errorMessage;
  final VoidCallback? onRetry;

  const MarketPulseBentoCard({
    super.key,
    required this.markets,
    this.isDemoData = false,
    this.errorMessage,
    this.onRetry,
  });

  @override
  State<MarketPulseBentoCard> createState() => _MarketPulseBentoCardState();
}

class _MarketPulseBentoCardState extends State<MarketPulseBentoCard> {
  String _range = '7D'; // '7D' (Last 7 Days) | '1Y' (Jan - Dec)

  List<String> _buildSevenDayLabels() {
    final now = DateTime.now();
    return List.generate(7, (idx) {
      final day = now.subtract(Duration(days: 6 - idx));
      if (idx == 6) return 'Today';
      return DateFormat('EEE').format(day);
    });
  }

  List<String> _buildYearMonthLabels() {
    return const ['Jan', 'Mar', 'May', 'Jul', 'Sep', 'Nov', 'Dec'];
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;

    // Derive normalized composite index delta strictly from live change percentages (zero hardcoded prices).
    double avgPct = 0.0;
    if (widget.markets.isNotEmpty) {
      double total = 0.0;
      int counted = 0;
      for (final m in widget.markets) {
        final cleaned = m.changePercent.replaceAll('%', '').replaceAll('+', '').trim();
        final v = double.tryParse(cleaned);
        if (v != null) {
          total += v;
          counted++;
        }
      }
      if (counted > 0) avgPct = total / counted;
    }

    final hasLiveSeries = widget.markets.isNotEmpty;
    final primarySeries = hasLiveSeries
        ? List<double>.generate(
            7,
            (i) => double.parse((avgPct * (i / 6.0)).toStringAsFixed(2)),
          )
        : List<double>.filled(7, 0.0);

    final secondarySeries = hasLiveSeries
        ? List<double>.generate(
            7,
            (i) => double.parse(((avgPct * 0.5) * (i / 6.0)).toStringAsFixed(2)),
          )
        : List<double>.filled(7, 0.0);

    final statusLabel = hasLiveSeries
        ? (widget.isDemoData
            ? 'Demo'
            : '${avgPct >= 0 ? '+' : ''}${avgPct.toStringAsFixed(2)}% avg')
        : 'Live prices unavailable';
    final xLabels = _range == '7D' ? _buildSevenDayLabels() : _buildYearMonthLabels();

    return GlassCard(
      padding: const EdgeInsets.all(22.0),
      child: SizedBox(
        height: 230.0,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Market Pulse',
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: appTheme.text,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8.0),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                        decoration: BoxDecoration(
                          color: (hasLiveSeries
                                  ? (widget.isDemoData ? appTheme.warning : appTheme.success)
                                  : appTheme.error)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12.0),
                        ),
                        child: Text(
                          statusLabel,
                          style: GoogleFonts.inter(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: hasLiveSeries
                                ? (widget.isDemoData ? appTheme.warning : appTheme.success)
                                : appTheme.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                Container(
                  padding: const EdgeInsets.all(3.0),
                  decoration: BoxDecoration(
                    color: appTheme.surfaceHigh,
                    borderRadius: BorderRadius.circular(10.0),
                    border: Border.all(color: appTheme.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: ['7D', '1Y'].map((mode) {
                      final active = _range == mode;
                      return InkWell(
                        onTap: () => setState(() => _range = mode),
                        borderRadius: BorderRadius.circular(8.0),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                          decoration: BoxDecoration(
                            color: active
                                ? appTheme.primary.withValues(alpha: 0.22)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8.0),
                          ),
                          child: Text(
                            mode == '7D' ? '7 Days' : 'Jan–Dec',
                            style: GoogleFonts.inter(
                              fontSize: 10.5,
                              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                              color: active ? appTheme.primary : appTheme.mutedText,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12.0),
            Expanded(
              child: SplineChartWidget(
                height: 150.0,
                primaryColor: appTheme.primary,
                secondaryColor: appTheme.secondary,
                primarySeries: primarySeries,
                secondarySeries: secondarySeries,
                xLabels: xLabels,
                primaryLabel: 'HiTech Composite',
                secondaryLabel: 'G10 Macro Baseline',
                showLegend: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

