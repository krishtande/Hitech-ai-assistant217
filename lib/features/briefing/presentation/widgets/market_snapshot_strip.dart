import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';

/// Strip showing live prices and red/green changes for USDINR, DXY, EURUSD, Gold, Nifty, and VIX.
class MarketSnapshotStrip extends StatelessWidget {
  final MarketSnapshotData? snapshot;
  final bool isLoading;
  final String? error;

  const MarketSnapshotStrip({
    super.key,
    required this.snapshot,
    this.isLoading = false,
    this.error,
  });

  static const List<({String label, List<String> matchKeys})> _stripSpecs = [
    (label: 'USDINR', matchKeys: ['USD/INR', 'INR=X', 'USDINR']),
    (label: 'DXY', matchKeys: ['DXY', 'DX-Y.NYB']),
    (label: 'EURUSD', matchKeys: ['EUR/USD', 'EURUSD=X', 'EURUSD']),
    (label: 'Gold', matchKeys: ['GOLD', 'GC=F']),
    (label: 'Nifty', matchKeys: ['NIFTY 50', '^NSEI', 'NIFTY']),
    (label: 'VIX', matchKeys: ['VIX', '^VIX']),
  ];

  MarketSnapshotQuote? _findQuote(List<String> keys) {
    final quotes = snapshot?.quotes ?? const <MarketSnapshotQuote>[];
    for (final q in quotes) {
      final symUpper = q.symbol.toUpperCase();
      final tkrUpper = q.ticker.toUpperCase();
      for (final k in keys) {
        if (symUpper == k.toUpperCase() || tkrUpper == k.toUpperCase()) {
          return q;
        }
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark
        ? const Color(0xFF16171E).withValues(alpha: 0.88)
        : Colors.white;
    final border = isDark
        ? Colors.white.withValues(alpha: 0.09)
        : Colors.black.withValues(alpha: 0.08);
    final textColor = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final mutedColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    if (isLoading && snapshot == null) {
      return SizedBox(
        height: 76.0,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: _stripSpecs.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10.0),
          itemBuilder: (_, __) => Container(
            width: 144.0,
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : Colors.black.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(14.0),
            ),
          ),
        ),
      );
    }

    if (snapshot == null && error != null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(12.0),
          border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.3)),
        ),
        child: Text(
          'Market snapshot unavailable right now.',
          style: GoogleFonts.inter(fontSize: 12.0, color: mutedColor),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: _stripSpecs.map((spec) {
          final q = _findQuote(spec.matchKeys);
          final isUp = q == null ? true : q.changePercent >= 0;
          final chgColor = q == null
              ? mutedColor
              : (isUp ? const Color(0xFF10B981) : const Color(0xFFEF4444));
          final chgText = q == null
              ? 'Unavailable'
              : '${q.changePercent >= 0 ? '+' : ''}${q.changePercent.toStringAsFixed(2)}%';

          return Container(
            width: 150.0,
            margin: const EdgeInsets.only(right: 10.0),
            padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 10.0),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(14.0),
              border: Border.all(color: border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      spec.label,
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: mutedColor,
                      ),
                    ),
                    const Spacer(),
                    if (q != null && q.isClosed)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5.0, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: mutedColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(4.0),
                        ),
                        child: Text(
                          'CLOSED',
                          style: GoogleFonts.inter(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w800,
                            color: mutedColor,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6.0),
                Text(
                  q?.displayPrice ?? '--',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.jetBrainsMono(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 3.0),
                Text(
                  chgText,
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: chgColor,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}
