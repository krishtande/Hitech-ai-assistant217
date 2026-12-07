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

  const MarketPulseBentoCard({
    super.key,
    required this.markets,
    this.isDemoData = true,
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

    final positiveCount = widget.markets.where((m) => m.isPositive).length;
    final bias = (positiveCount - (widget.markets.length / 2.0)) * 0.6;

    final primarySeries = _range == '7D'
        ? [
            97.8,
            99.4,
            101.2,
            100.1,
            103.6 + bias,
            102.9 + bias,
            104.2 + bias,
          ]
        : [
            84.0,
            88.5,
            92.4,
            90.8,
            97.2,
            101.5 + bias,
            104.2 + bias,
          ];

    final secondarySeries = _range == '7D'
        ? [
            96.5,
            97.2,
            98.6,
            99.0,
            100.4,
            100.9,
            101.6,
          ]
        : [
            82.5,
            85.0,
            87.6,
            89.2,
            93.4,
            96.8,
            99.4,
          ];

    final latestVal = primarySeries.last.toStringAsFixed(1);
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
                          color: (widget.isDemoData ? appTheme.warning : appTheme.success)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12.0),
                        ),
                        child: Text(
                          widget.isDemoData ? 'Demo Trend' : 'Sample $latestVal',
                          style: GoogleFonts.inter(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: widget.isDemoData ? appTheme.warning : appTheme.success,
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

