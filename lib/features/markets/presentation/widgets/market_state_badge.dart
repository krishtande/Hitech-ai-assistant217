import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hitech/features/markets/models/market_quote.dart';

/// Displays normalized quote status badge: LIVE, DELAYED (X min), CLOSED, or STALE.
class MarketStateBadge extends StatelessWidget {
  final MarketQuoteState state;
  final int delayedMinutes;
  final bool compact;

  const MarketStateBadge({
    super.key,
    required this.state,
    this.delayedMinutes = 0,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    late final Color fg;
    late final Color bg;
    switch (state) {
      case MarketQuoteState.live:
        fg = const Color(0xFF10B981);
        bg = fg.withValues(alpha: 0.14);
        break;
      case MarketQuoteState.delayed:
        fg = const Color(0xFFF59E0B);
        bg = fg.withValues(alpha: 0.15);
        break;
      case MarketQuoteState.closed:
        fg = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
        bg = fg.withValues(alpha: 0.12);
        break;
      case MarketQuoteState.stale:
        fg = const Color(0xFFEF4444);
        bg = fg.withValues(alpha: 0.14);
        break;
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6.0 : 8.0,
        vertical: compact ? 2.0 : 3.0,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10.0),
        border: Border.all(color: fg.withValues(alpha: 0.38), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (state == MarketQuoteState.live) ...[
            Container(
              width: 5.5,
              height: 5.5,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 4.0),
          ],
          Text(
            state.badgeText(delayedMinutes),
            style: GoogleFonts.inter(
              fontSize: compact ? 9.5 : 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
