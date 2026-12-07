import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/features/markets/models/market_quote.dart';
import 'package:hitech/features/markets/presentation/widgets/market_state_badge.dart';

/// Strip showing live prices and red/green changes for USDINR, DXY, EURUSD, Gold, Nifty, and VIX.
class MarketSnapshotStrip extends StatelessWidget {
  final MarketSnapshotData? snapshot;
  final Map<String, LiveMarketQuote>? liveQuotesBySymbol;
  final bool isLoading;
  final String? error;
  final VoidCallback? onRetry;
  final ValueChanged<LiveMarketQuote>? onTapQuote;

  const MarketSnapshotStrip({
    super.key,
    required this.snapshot,
    this.liveQuotesBySymbol,
    this.isLoading = false,
    this.error,
    this.onRetry,
    this.onTapQuote,
  });

  static const List<({String label, List<String> matchKeys})> _stripSpecs = [
    (label: 'USDINR', matchKeys: ['USDINR', 'USD/INR', 'INR=X']),
    (label: 'DXY', matchKeys: ['DXY', 'DX-Y.NYB']),
    (label: 'EURUSD', matchKeys: ['EURUSD', 'EUR/USD', 'EURUSD=X']),
    (label: 'Gold', matchKeys: ['XAUUSD', 'GOLD', 'GC=F']),
    (label: 'Nifty', matchKeys: ['NIFTY50', 'NIFTY 50', '^NSEI', 'NIFTY']),
    (label: 'VIX', matchKeys: ['VIX', '^VIX']),
  ];

  LiveMarketQuote? _findLiveQuote(List<String> keys) {
    final map = liveQuotesBySymbol;
    if (map == null || map.isEmpty) return null;
    for (final k in keys) {
      final exact = map[k.toUpperCase()];
      if (exact != null) return exact;
    }
    for (final entry in map.entries) {
      for (final k in keys) {
        final target = k.toUpperCase();
        if (entry.key.toUpperCase() == target ||
            entry.value.ticker.toUpperCase() == target ||
            entry.value.name.toUpperCase() == target) {
          return entry.value;
        }
      }
    }
    return null;
  }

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

    final hasLiveQuotes = _stripSpecs.any((s) => _findLiveQuote(s.matchKeys) != null);
    final hasSnapshotQuotes = snapshot != null && snapshot!.quotes.isNotEmpty;

    if (!hasLiveQuotes && !hasSnapshotQuotes && (error != null || snapshot == null)) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(12.0),
          border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 16.0,
              color: Color(0xFFEF4444),
            ),
            const SizedBox(width: 8.0),
            Expanded(
              child: Text(
                'Live prices unavailable',
                style: GoogleFonts.inter(
                  fontSize: 12.0,
                  fontWeight: FontWeight.w600,
                  color: mutedColor,
                ),
              ),
            ),
            if (onRetry != null)
              TextButton(
                key: const Key('snapshot_strip_retry_button'),
                onPressed: onRetry,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  'Retry',
                  style: GoogleFonts.inter(
                    fontSize: 12.0,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: _stripSpecs.map((spec) {
          final liveQ = _findLiveQuote(spec.matchKeys);
          final snapQ = liveQ == null ? _findQuote(spec.matchKeys) : null;
          final double? chgPct = liveQ?.changePercent ?? snapQ?.changePercent;
          final String displayPrice = liveQ?.displayPrice ?? snapQ?.displayPrice ?? '--';
          final bool hasQuote = liveQ != null || snapQ != null;
          final isUp = chgPct == null ? true : chgPct >= 0;
          final chgColor = !hasQuote
              ? mutedColor
              : (isUp ? const Color(0xFF10B981) : const Color(0xFFEF4444));
          final chgText = !hasQuote
              ? 'Unavailable'
              : '${chgPct! >= 0 ? '+' : ''}${chgPct.toStringAsFixed(2)}%';

          return GestureDetector(
            onTap: (liveQ != null && onTapQuote != null) ? () => onTapQuote!(liveQ) : null,
            child: Container(
              width: 168.0,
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
                      Expanded(
                        child: Text(
                          spec.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: mutedColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6.0),
                      if (liveQ != null)
                        MarketStateBadge(
                          state: liveQ.effectiveState(),
                          delayedMinutes: liveQ.delayedMinutes,
                          compact: true,
                        )
                      else if (snapQ != null && snapQ.isClosed)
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
                    displayPrice,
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
            ),
          );
        }).toList(),
      ),
    );
  }
}
