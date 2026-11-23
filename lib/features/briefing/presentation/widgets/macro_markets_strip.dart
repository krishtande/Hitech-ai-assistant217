import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/shared/widgets/glass_card.dart';

class MacroMarketsStrip extends StatefulWidget {
  final List<MacroMarketItem> markets;
  final VoidCallback? onRefresh;
  final bool isRefreshing;

  const MacroMarketsStrip({
    super.key,
    required this.markets,
    this.onRefresh,
    this.isRefreshing = false,
  });

  @override
  State<MacroMarketsStrip> createState() => _MacroMarketsStripState();
}

class _MacroMarketsStripState extends State<MacroMarketsStrip>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  String _getCategory(String symbol) {
    if (symbol.contains('BITCOIN') || symbol.contains('ETHEREUM') || symbol.contains('SOL')) {
      return 'CRYPTO';
    }
    if (symbol.contains('S&P') || symbol.contains('NASDAQ') || symbol.contains('DOW')) {
      return 'EQUITY';
    }
    if (symbol.contains('GOLD') || symbol.contains('SILVER')) {
      return 'METALS';
    }
    if (symbol.contains('OIL') || symbol.contains('GAS')) {
      return 'ENERGY';
    }
    if (symbol.contains('YIELD') || symbol.contains('TREASURY')) {
      return 'RATES';
    }
    return 'BENCHMARK';
  }

  IconData _getIcon(String symbol) {
    if (symbol.contains('BITCOIN') || symbol.contains('ETHEREUM')) {
      return Icons.currency_bitcoin_rounded;
    }
    if (symbol.contains('GOLD')) {
      return Icons.workspace_premium_rounded;
    }
    if (symbol.contains('OIL')) {
      return Icons.water_drop_rounded;
    }
    if (symbol.contains('YIELD')) {
      return Icons.account_balance_rounded;
    }
    return Icons.trending_up_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.trending_up_rounded, color: gold, size: 20.0),
            const SizedBox(width: AppSpacing.sm),
            Text(
              'Global Macro & Market Sentinel',
              style: GoogleFonts.playfairDisplay(
                fontSize: 18.0,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const Spacer(),

            // Pulsing Live Indicator
            AnimatedBuilder(
              animation: _pulseCtrl,
              builder: (context, child) {
                final glow = _pulseCtrl.value;
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.12),
                    borderRadius: AppRadius.pillBorderRadius,
                    border: Border.all(
                      color: const Color(0xFF10B981).withValues(alpha: 0.3 + glow * 0.4),
                      width: 1.0,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7.0,
                        height: 7.0,
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF10B981).withValues(alpha: 0.4 + glow * 0.5),
                              blurRadius: 6.0,
                              spreadRadius: 1.5,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6.0),
                      Text(
                        'LIVE STREAM',
                        style: GoogleFonts.inter(
                          fontSize: 10.0,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                          color: const Color(0xFF10B981),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),

            if (widget.onRefresh != null) ...[
              const SizedBox(width: AppSpacing.sm),
              Material(
                color: Colors.transparent,
                child: IconButton(
                  onPressed: widget.isRefreshing ? null : widget.onRefresh,
                  icon: widget.isRefreshing
                      ? SizedBox(
                          width: 16.0,
                          height: 16.0,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.0,
                            valueColor: AlwaysStoppedAnimation(gold),
                          ),
                        )
                      : Icon(Icons.refresh_rounded, color: gold, size: 18.0),
                  tooltip: 'Fetch Latest Real-time Quotes',
                  splashRadius: 18.0,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32.0, minHeight: 32.0),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.md),

        // Horizontal scrolling on mobile / desktop
        SizedBox(
          height: 128.0,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: widget.markets.length,
            separatorBuilder: (context, index) => const SizedBox(width: AppSpacing.md),
            itemBuilder: (context, index) {
              final item = widget.markets[index];
              final deltaColor = item.isPositive
                  ? const Color(0xFF10B981) // Emerald green
                  : const Color(0xFFF43F5E); // Crimson rose
              final category = _getCategory(item.symbol);
              final icon = _getIcon(item.symbol);

              return SizedBox(
                width: 236.0,
                child: GlassCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Header: Icon + Symbol + Category + Change%
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(icon, size: 14.0, color: gold),
                                const SizedBox(width: 4.0),
                                Flexible(
                                  child: Text(
                                    item.symbol,
                                    style: GoogleFonts.inter(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: textColor,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 4.0),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7.0, vertical: 2.0),
                            decoration: BoxDecoration(
                              color: deltaColor.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6.0),
                              border: Border.all(
                                color: deltaColor.withValues(alpha: 0.3),
                                width: 0.8,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  item.isPositive ? Icons.arrow_drop_up_rounded : Icons.arrow_drop_down_rounded,
                                  size: 14.0,
                                  color: deltaColor,
                                ),
                                Text(
                                  item.changePercent,
                                  style: GoogleFonts.inter(
                                    fontSize: 11.0,
                                    fontWeight: FontWeight.w700,
                                    color: deltaColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      // Main Price
                      Text(
                        item.price,
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 21.0,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                          color: textColor,
                        ),
                      ),

                      // Footer: Category Pill + Note
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5.0, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.06)
                                  : Colors.black.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(4.0),
                            ),
                            child: Text(
                              category,
                              style: GoogleFonts.inter(
                                fontSize: 9.0,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.4,
                                color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6.0),
                          Expanded(
                            child: Text(
                              item.note,
                              style: GoogleFonts.inter(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w400,
                                color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
