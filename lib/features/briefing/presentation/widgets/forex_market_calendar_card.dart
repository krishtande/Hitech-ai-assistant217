import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/shared/widgets/glass_card.dart';

/// Full-featured Investing.com style Forex Market Calendar Card
/// with expandable "Show Filters" panel, dual timezones (US & IST),
/// country/currency multi-select, volatility ratings, search, and detail modal.
class ForexMarketCalendarCard extends StatefulWidget {
  final List<EconomicEventItem> events;
  final void Function(String eventTitle)? onEventTap;
  final VoidCallback? onExpandFullscreen;
  final String? calendarError;
  final bool calendarStale;
  final String? calendarFetchedAt;
  final VoidCallback? onRetry;

  const ForexMarketCalendarCard({
    super.key,
    required this.events,
    this.onEventTap,
    this.onExpandFullscreen,
    this.calendarError,
    this.calendarStale = false,
    this.calendarFetchedAt,
    this.onRetry,
  });

  @override
  State<ForexMarketCalendarCard> createState() => _ForexMarketCalendarCardState();
}

class _ForexMarketCalendarCardState extends State<ForexMarketCalendarCard>
    with TickerProviderStateMixin {
  bool _showFilters = false;
  String _selectedCategory = 'ALL';
  String _selectedHorizon = 'ALL';
  final Set<String> _selectedCurrencies = {'USD', 'EUR', 'GBP', 'JPY', 'INR', 'AUD', 'CAD'};
  bool _onlyHighImpact = false;
  bool _onlyStarred = false;
  final Set<String> _starredIds = {};
  String _timezoneMode = 'DUAL'; // 'DUAL' | 'IST' | 'EST' | 'UTC'
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';

  late AnimationController _pulseCtrl;
  late AnimationController _filterExpandCtrl;
  late Animation<double> _filterExpandAnimation;

  final List<Map<String, String>> _availableCurrencies = const [
    {'code': 'USD', 'flag': '🇺🇸', 'name': 'US Dollar'},
    {'code': 'EUR', 'flag': '🇪🇺', 'name': 'Euro'},
    {'code': 'GBP', 'flag': '🇬🇧', 'name': 'British Pound'},
    {'code': 'JPY', 'flag': '🇯🇵', 'name': 'Japanese Yen'},
    {'code': 'INR', 'flag': '🇮🇳', 'name': 'Indian Rupee'},
    {'code': 'AUD', 'flag': '🇦🇺', 'name': 'Australian Dollar'},
    {'code': 'CAD', 'flag': '🇨🇦', 'name': 'Canadian Dollar'},
  ];

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _filterExpandCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _filterExpandAnimation = CurvedAnimation(
      parent: _filterExpandCtrl,
      curve: Curves.easeInOutCubic,
    );

    _searchCtrl.addListener(() {
      setState(() => _searchQuery = _searchCtrl.text.trim().toLowerCase());
    });
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _filterExpandCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _toggleFilters() {
    setState(() {
      _showFilters = !_showFilters;
      if (_showFilters) {
        _filterExpandCtrl.forward();
      } else {
        _filterExpandCtrl.reverse();
      }
    });
  }

  void _resetFilters() {
    setState(() {
      _selectedCategory = 'ALL';
      _selectedHorizon = 'ALL';
      _selectedCurrencies
        ..clear()
        ..addAll(['USD', 'EUR', 'GBP', 'JPY', 'INR', 'AUD', 'CAD']);
      _onlyHighImpact = false;
      _onlyStarred = false;
      _searchCtrl.clear();
      _searchQuery = '';
    });
  }

  int get _activeFiltersCount {
    int count = 0;
    if (_selectedCategory != 'ALL') count++;
    if (_selectedHorizon != 'ALL') count++;
    if (_selectedCurrencies.length < _availableCurrencies.length) count++;
    if (_onlyHighImpact) count++;
    if (_onlyStarred) count++;
    if (_searchQuery.isNotEmpty) count++;
    return count;
  }

  List<EconomicEventItem> get _filteredEvents {
    return widget.events.where((e) {
      // Keyword search
      if (_searchQuery.isNotEmpty) {
        final matchesTitle = e.title.toLowerCase().contains(_searchQuery);
        final matchesCategory = e.category.toLowerCase().contains(_searchQuery);
        final matchesCurrency = e.currency.toLowerCase().contains(_searchQuery);
        final matchesCountry = e.country.toLowerCase().contains(_searchQuery);
        final matchesNote = e.note.toLowerCase().contains(_searchQuery);
        if (!matchesTitle && !matchesCategory && !matchesCurrency && !matchesCountry && !matchesNote) {
          return false;
        }
      }

      // Time horizon
      if (_selectedHorizon != 'ALL') {
        if (e.horizon != _selectedHorizon) return false;
      }

      // Currency
      if (!_selectedCurrencies.contains(e.currency) && !_selectedCurrencies.contains(e.country)) {
        return false;
      }

      // High Impact only (3 bulls)
      if (_onlyHighImpact && e.impact != 'High' && e.category != 'FOMC') {
        return false;
      }

      // Starred only
      if (_onlyStarred && !_starredIds.contains(e.id)) {
        return false;
      }

      // Category
      if (_selectedCategory != 'ALL') {
        if (_selectedCategory == 'FOMC' && e.category != 'FOMC' && !e.title.contains('FOMC') && !e.title.contains('Fed')) {
          return false;
        }
        if (_selectedCategory == 'CPI' && e.category != 'CPI' && !e.title.contains('CPI') && !e.title.contains('PCE') && !e.title.contains('Inflation')) {
          return false;
        }
        if (_selectedCategory == 'NFP' && e.category != 'NFP' && e.category != 'EMPLOYMENT' && !e.title.contains('NFP') && !e.title.contains('Job')) {
          return false;
        }
        if (_selectedCategory == 'CENTRAL BANK' && e.category != 'CENTRAL BANK' && e.category != 'FOMC') {
          return false;
        }
        if (_selectedCategory == 'GDP' && e.category != 'GDP' && !e.title.contains('GDP')) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  EconomicEventItem? get _nextMajorEvent {
    if (widget.events.isEmpty) return null;
    return widget.events.firstWhere(
      (e) => e.impact == 'High' || e.category == 'FOMC' || e.category == 'CPI',
      orElse: () => widget.events.first,
    );
  }

  String _formatCountdown(String isoDateStr) {
    try {
      final eventDt = DateTime.parse(isoDateStr);
      final now = DateTime.now();
      final diff = eventDt.difference(now);

      if (diff.isNegative) {
        final passedDays = diff.inDays.abs();
        if (passedDays == 0) return 'Passed Today';
        return '$passedDays days ago';
      }

      final days = diff.inDays;
      final hours = diff.inHours % 24;
      if (days == 0) {
        if (hours == 0) return 'In ${diff.inMinutes} minutes';
        return 'In $hours hrs';
      }
      return 'In $days days, $hours hrs';
    } catch (_) {
      return 'Upcoming';
    }
  }

  String _formatDisplayTime(EconomicEventItem e) {
    if (_timezoneMode == 'DUAL') return e.time;
    if (_timezoneMode == 'IST') {
      final match = RegExp(r'\(([^)]+IST)\)').firstMatch(e.time);
      return match != null ? match.group(1)! : e.time;
    }
    if (_timezoneMode == 'EST') {
      final parts = e.time.split('(');
      return parts.first.trim();
    }
    return '${e.time} (UTC)';
  }

  void _showEventDetailModal(BuildContext context, EconomicEventItem event) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;
    final mutedColor = isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText;
    final isStarred = _starredIds.contains(event.id);

    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.7),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620.0),
                child: Dialog(
                  backgroundColor: isDark ? const Color(0xFF14131D) : Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16.0),
                    side: BorderSide(color: gold.withValues(alpha: 0.35), width: 1.2),
                  ),
                  insetPadding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 24.0),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Top Header: Flag, Currency, Impact & Close
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 5.0),
                              decoration: BoxDecoration(
                                color: gold.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(8.0),
                                border: Border.all(color: gold.withValues(alpha: 0.3)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(event.flag, style: const TextStyle(fontSize: 16.0)),
                                  const SizedBox(width: 6.0),
                                  Text(
                                    event.currency,
                                    style: GoogleFonts.inter(
                                      fontSize: 13.0,
                                      fontWeight: FontWeight.w800,
                                      color: gold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6.0),
                              ),
                              child: Text(
                                event.category,
                                style: GoogleFonts.inter(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFFEF4444),
                                ),
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              icon: Icon(
                                isStarred ? Icons.star_rounded : Icons.star_border_rounded,
                                color: isStarred ? const Color(0xFFF59E0B) : mutedColor,
                                size: 22.0,
                              ),
                              tooltip: isStarred ? 'Remove from Watchlist' : 'Add to Watchlist',
                              onPressed: () {
                                setState(() {
                                  if (_starredIds.contains(event.id)) {
                                    _starredIds.remove(event.id);
                                  } else {
                                    _starredIds.add(event.id);
                                  }
                                });
                                setDialogState(() {});
                              },
                            ),
                            IconButton(
                              icon: Icon(Icons.close_rounded, color: mutedColor, size: 20.0),
                              onPressed: () => Navigator.of(ctx).pop(),
                            ),
                          ],
                        ),

                        const SizedBox(height: AppSpacing.md),

                        // Title
                        Text(
                          event.title,
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 20.0,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),

                        const SizedBox(height: 8.0),

                        // Timing and Countdown row
                        Container(
                          padding: const EdgeInsets.all(12.0),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.black.withValues(alpha: 0.03),
                            borderRadius: BorderRadius.circular(10.0),
                            border: Border.all(color: gold.withValues(alpha: 0.15)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.access_time_filled_rounded, size: 16.0, color: Color(0xFF10B981)),
                              const SizedBox(width: 8.0),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Date: ${event.date} • Time: ${event.time}',
                                      style: GoogleFonts.inter(fontSize: 12.0, fontWeight: FontWeight.w700, color: textColor),
                                    ),
                                    Text(
                                      'Timezone: US EDT/EST & Indian Standard Time (IST)',
                                      style: GoogleFonts.inter(fontSize: 10.5, color: mutedColor),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF10B981).withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(6.0),
                                ),
                                child: Text(
                                  _formatCountdown(event.isoDatetime),
                                  style: GoogleFonts.inter(fontSize: 11.0, fontWeight: FontWeight.w800, color: const Color(0xFF10B981)),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: AppSpacing.md),

                        // Actual, Forecast, Previous Metrics Box
                        Container(
                          padding: const EdgeInsets.all(14.0),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1B1A28) : const Color(0xFFF8F7F2),
                            borderRadius: BorderRadius.circular(12.0),
                            border: Border.all(color: gold.withValues(alpha: 0.2)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _buildMetricColumn('ACTUAL', event.actual, const Color(0xFF10B981), isDark),
                              Container(height: 36.0, width: 1.0, color: gold.withValues(alpha: 0.2)),
                              _buildMetricColumn('FORECAST', event.forecast, gold, isDark),
                              Container(height: 36.0, width: 1.0, color: gold.withValues(alpha: 0.2)),
                              _buildMetricColumn('PREVIOUS', event.previous, mutedColor, isDark),
                            ],
                          ),
                        ),

                        const SizedBox(height: AppSpacing.md),

                        // Why It Matters section
                        Text(
                          '📖 WHY THIS RELEASE MOVES MARKETS',
                          style: GoogleFonts.inter(
                            fontSize: 11.0,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                            color: gold,
                          ),
                        ),
                        const SizedBox(height: 4.0),
                        Text(
                          event.whyItMatters ?? event.note,
                          style: GoogleFonts.inter(fontSize: 12.5, height: 1.45, color: textColor),
                        ),

                        const SizedBox(height: AppSpacing.md),

                        // Market Scenario Matrix (Bullish vs Bearish)
                        if (event.bullishScenario != null || event.bearishScenario != null) ...[
                          Text(
                            '⚡ MARKET IMPACT SCENARIOS',
                            style: GoogleFonts.inter(
                              fontSize: 11.0,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                              color: gold,
                            ),
                          ),
                          const SizedBox(height: 8.0),
                          if (event.bullishScenario != null)
                            Container(
                              margin: const EdgeInsets.only(bottom: 6.0),
                              padding: const EdgeInsets.all(10.0),
                              decoration: BoxDecoration(
                                color: const Color(0xFF10B981).withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(8.0),
                                border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.25)),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(Icons.arrow_upward_rounded, size: 15.0, color: Color(0xFF10B981)),
                                  const SizedBox(width: 8.0),
                                  Expanded(
                                    child: Text(
                                      event.bullishScenario!,
                                      style: GoogleFonts.inter(fontSize: 11.5, color: textColor),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (event.bearishScenario != null)
                            Container(
                              padding: const EdgeInsets.all(10.0),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEF4444).withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(8.0),
                                border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.25)),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(Icons.arrow_downward_rounded, size: 15.0, color: Color(0xFFEF4444)),
                                  const SizedBox(width: 8.0),
                                  Expanded(
                                    child: Text(
                                      event.bearishScenario!,
                                      style: GoogleFonts.inter(fontSize: 11.5, color: textColor),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: AppSpacing.md),
                        ],

                        // Affected Forex Pairs Tags
                        Text(
                          '💱 AFFECTED ASSETS & FOREX PAIRS',
                          style: GoogleFonts.inter(
                            fontSize: 11.0,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                            color: gold,
                          ),
                        ),
                        const SizedBox(height: 6.0),
                        Wrap(
                          spacing: 6.0,
                          runSpacing: 6.0,
                          children: event.affectedPairs.map((pair) {
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                              decoration: BoxDecoration(
                                color: isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.05),
                                borderRadius: BorderRadius.circular(6.0),
                                border: Border.all(color: gold.withValues(alpha: 0.25)),
                              ),
                              child: Text(
                                pair,
                                style: GoogleFonts.inter(fontSize: 11.0, fontWeight: FontWeight.w700, color: textColor),
                              ),
                            );
                          }).toList(),
                        ),

                        const SizedBox(height: AppSpacing.lg),

                        // Footer Buttons: Copy to Clipboard & Close
                        Row(
                          children: [
                            OutlinedButton.icon(
                              icon: const Icon(Icons.content_copy_rounded, size: 14.0),
                              label: const Text('Copy Alert'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: gold,
                                side: BorderSide(color: gold),
                                padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
                              ),
                              onPressed: () {
                                final text = '''${event.flag} ${event.title}
Date: ${event.date} | Time: ${event.time}
Forecast: ${event.forecast} | Prev: ${event.previous}
Impact: ${event.impact} | Source: ${event.source}
Why It Matters: ${event.whyItMatters ?? event.note}''';
                                Clipboard.setData(ClipboardData(text: text));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Forex event details copied to clipboard'),
                                    duration: Duration(seconds: 2),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              },
                            ),
                            const Spacer(),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: gold,
                                foregroundColor: isDark ? Colors.black : Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 10.0),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
                              ),
                              onPressed: () => Navigator.of(ctx).pop(),
                              child: const Text('Close'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildMetricColumn(String label, String value, Color valueColor, bool isDark) {
    return Column(
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
            color: isDark ? Colors.white54 : Colors.black54,
          ),
        ),
        const SizedBox(height: 3.0),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 14.5,
            fontWeight: FontWeight.w800,
            color: valueColor,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;
    final mutedColor = isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText;
    final nextEvent = _nextMajorEvent;
    final displayEvents = _filteredEvents;
    final activeFilters = _activeFiltersCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // SECTION HEADER with "Forex Market Calendar" & "Show Filters" Button
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(7.0),
              decoration: BoxDecoration(
                color: gold.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10.0),
                border: Border.all(color: gold.withValues(alpha: 0.3)),
              ),
              child: Icon(Icons.candlestick_chart_rounded, color: gold, size: 22.0),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Forex Market Calendar',
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 19.0,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8.0),
                      // Live / Stale / Unavailable Status Badge
                      if (widget.calendarError != null && widget.events.isEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7.0, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEF4444).withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(4.0),
                            border: Border.all(
                              color: const Color(0xFFEF4444).withValues(alpha: 0.4),
                            ),
                          ),
                          child: Text(
                            'UNAVAILABLE',
                            style: GoogleFonts.inter(
                              fontSize: 9.0,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                              color: const Color(0xFFEF4444),
                            ),
                          ),
                        )
                      else
                        AnimatedBuilder(
                          animation: _pulseCtrl,
                          builder: (context, child) {
                            final glow = _pulseCtrl.value;
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7.0, vertical: 2.5),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(4.0),
                                border: Border.all(
                                  color: const Color(0xFFEF4444).withValues(alpha: 0.3 + glow * 0.4),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6.0,
                                    height: 6.0,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFEF4444),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 4.0),
                                  Text(
                                    widget.calendarStale ? 'CACHED' : 'LIVE',
                                    style: GoogleFonts.inter(
                                      fontSize: 9.0,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.8,
                                      color: const Color(0xFFEF4444),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      if (widget.calendarStale) ...[
                        const SizedBox(width: 6.0),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4.0),
                            border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.4)),
                          ),
                          child: Text(
                            'STALE CACHE',
                            style: GoogleFonts.inter(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: const Color(0xFFF59E0B),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    widget.calendarStale && widget.calendarFetchedAt != null
                        ? 'ForexFactory Macro Feed • Stale Cache (${widget.calendarFetchedAt})'
                        : 'ForexFactory Live Macro Feed • Central Bank & Currency Sentinel',
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w400,
                      color: mutedColor,
                    ),
                  ),
                ],
              ),
            ),

            // Timezone Selector Pill
            PopupMenuButton<String>(
              tooltip: 'Change Timezone Display',
              onSelected: (mode) => setState(() => _timezoneMode = mode),
              color: isDark ? const Color(0xFF1B1A28) : Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8.0),
                side: BorderSide(color: gold.withValues(alpha: 0.3)),
              ),
              itemBuilder: (ctx) => [
                const PopupMenuItem(value: 'DUAL', child: Text('Dual EST / IST (Recommended)')),
                const PopupMenuItem(value: 'IST', child: Text('Indian Standard Time (IST)')),
                const PopupMenuItem(value: 'EST', child: Text('US Eastern Time (EST/EDT)')),
                const PopupMenuItem(value: 'UTC', child: Text('UTC / GMT Standard')),
              ],
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9.0, vertical: 6.0),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(8.0),
                  border: Border.all(color: gold.withValues(alpha: 0.2)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.public_rounded, size: 14.0, color: gold),
                    const SizedBox(width: 5.0),
                    Text(
                      _timezoneMode == 'DUAL' ? 'EST / IST' : _timezoneMode,
                      style: GoogleFonts.inter(fontSize: 11.0, fontWeight: FontWeight.w700, color: gold),
                    ),
                    const Icon(Icons.arrow_drop_down, size: 16.0, color: Colors.grey),
                  ],
                ),
              ),
            ),

            const SizedBox(width: 8.0),

            // "SHOW FILTERS" / "HIDE FILTERS" BUTTON (User Request)
            InkWell(
              key: const ValueKey('forex_filter_toggle_btn'),
              onTap: _toggleFilters,
              borderRadius: BorderRadius.circular(8.0),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 6.0),
                decoration: BoxDecoration(
                  color: _showFilters
                      ? gold.withValues(alpha: 0.2)
                      : (isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.05)),
                  borderRadius: BorderRadius.circular(8.0),
                  border: Border.all(
                    color: _showFilters ? gold : gold.withValues(alpha: 0.3),
                    width: 1.2,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _showFilters ? Icons.filter_alt_off_rounded : Icons.filter_alt_rounded,
                      size: 15.0,
                      color: gold,
                    ),
                    const SizedBox(width: 5.0),
                    Text(
                      _showFilters ? 'Hide Filters' : 'Show Filters',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: gold,
                      ),
                    ),
                    if (activeFilters > 0) ...[
                      const SizedBox(width: 5.0),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5.0, vertical: 1.0),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444),
                          borderRadius: BorderRadius.circular(10.0),
                        ),
                        child: Text(
                          '$activeFilters',
                          style: GoogleFonts.inter(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            if (widget.onExpandFullscreen != null) ...[
              const SizedBox(width: 6.0),
              IconButton(
                tooltip: 'Open Fullscreen Forex Calendar',
                icon: Icon(Icons.open_in_new_rounded, size: 18.0, color: gold),
                onPressed: widget.onExpandFullscreen,
              ),
            ],
          ],
        ),

        const SizedBox(height: AppSpacing.md),

        // EXPANDABLE INVESTING.COM FILTERS PANEL
        SizeTransition(
          sizeFactor: _filterExpandAnimation,
          alignment: Alignment.topCenter,
          child: Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.md),
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF171622) : const Color(0xFFFBF9F2),
              borderRadius: BorderRadius.circular(12.0),
              border: Border.all(color: gold.withValues(alpha: 0.35), width: 1.0),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.15),
                  blurRadius: 12.0,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Filter Header & Reset
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'INVESTING.COM FOREX & MACRO FILTERS',
                      style: GoogleFonts.inter(
                        fontSize: 11.0,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                        color: gold,
                      ),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 2.0),
                        foregroundColor: mutedColor,
                      ),
                      icon: const Icon(Icons.refresh_rounded, size: 13.0),
                      label: Text('Reset All', style: GoogleFonts.inter(fontSize: 11.0)),
                      onPressed: _resetFilters,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),

                // 1. Live Keyword Search Bar
                TextField(
                  controller: _searchCtrl,
                  style: GoogleFonts.inter(fontSize: 12.5, color: textColor),
                  decoration: InputDecoration(
                    hintText: 'Search by event name, currency or country (e.g. FOMC, Powell, CPI, Lagarde)...',
                    hintStyle: GoogleFonts.inter(fontSize: 12.0, color: mutedColor),
                    prefixIcon: Icon(Icons.search_rounded, size: 18.0, color: gold),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 16.0),
                            onPressed: () => _searchCtrl.clear(),
                          )
                        : null,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 10.0),
                    filled: true,
                    fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8.0),
                      borderSide: BorderSide(color: gold.withValues(alpha: 0.2)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8.0),
                      borderSide: BorderSide(color: gold, width: 1.2),
                    ),
                  ),
                ),

                const SizedBox(height: AppSpacing.md),

                // 2. Time Horizon Quick Tabs (Yesterday, Today, Tomorrow, This Week, Next Week, All)
                Text(
                  'Time Horizon:',
                  style: GoogleFonts.inter(fontSize: 11.0, fontWeight: FontWeight.w700, color: textColor),
                ),
                const SizedBox(height: 6.0),
                Wrap(
                  spacing: 6.0,
                  runSpacing: 6.0,
                  children: [
                    _buildHorizonChip('ALL', 'All Releases'),
                    _buildHorizonChip('TODAY', 'Today'),
                    _buildHorizonChip('TOMORROW', 'Tomorrow'),
                    _buildHorizonChip('THIS_WEEK', 'This Week'),
                    _buildHorizonChip('NEXT_WEEK', 'Next Week'),
                  ],
                ),

                const SizedBox(height: AppSpacing.md),

                // 3. Country / Currency Selector with Flags
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Currencies & Central Banks:',
                      style: GoogleFonts.inter(fontSize: 11.0, fontWeight: FontWeight.w700, color: textColor),
                    ),
                    Row(
                      children: [
                        InkWell(
                          onTap: () => setState(() {
                            _selectedCurrencies.addAll(_availableCurrencies.map((c) => c['code']!));
                          }),
                          child: Text('Select All', style: GoogleFonts.inter(fontSize: 10.5, color: gold)),
                        ),
                        const SizedBox(width: 8.0),
                        InkWell(
                          onTap: () => setState(() => _selectedCurrencies.clear()),
                          child: Text('Clear', style: GoogleFonts.inter(fontSize: 10.5, color: mutedColor)),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 6.0),
                Wrap(
                  spacing: 6.0,
                  runSpacing: 6.0,
                  children: _availableCurrencies.map((item) {
                    final code = item['code']!;
                    final flag = item['flag']!;
                    final isSelected = _selectedCurrencies.contains(code);
                    return FilterChip(
                      selected: isSelected,
                      label: Text('$flag $code'),
                      labelStyle: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                        color: isSelected ? gold : textColor,
                      ),
                      selectedColor: gold.withValues(alpha: 0.2),
                      backgroundColor: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.black.withValues(alpha: 0.03),
                      checkmarkColor: gold,
                      side: BorderSide(color: isSelected ? gold : Colors.transparent),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6.0)),
                      onSelected: (val) {
                        setState(() {
                          if (val) {
                            _selectedCurrencies.add(code);
                          } else {
                            _selectedCurrencies.remove(code);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),

                const SizedBox(height: AppSpacing.md),

                // 4. Volatility & Watchlist Toggles
                Row(
                  children: [
                    // Only High-Impact (3-Star) Toggle
                    Expanded(
                      child: InkWell(
                        onTap: () => setState(() => _onlyHighImpact = !_onlyHighImpact),
                        borderRadius: BorderRadius.circular(8.0),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 8.0),
                          decoration: BoxDecoration(
                            color: _onlyHighImpact
                                ? const Color(0xFFEF4444).withValues(alpha: 0.15)
                                : (isDark ? Colors.white.withValues(alpha: 0.04) : Colors.black.withValues(alpha: 0.03)),
                            borderRadius: BorderRadius.circular(8.0),
                            border: Border.all(
                              color: _onlyHighImpact ? const Color(0xFFEF4444) : Colors.transparent,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _onlyHighImpact ? Icons.local_fire_department_rounded : Icons.local_fire_department_outlined,
                                size: 18.0,
                                color: const Color(0xFFEF4444),
                              ),
                              const SizedBox(width: 6.0),
                              Expanded(
                                child: Text(
                                  '3-Star High Impact Only',
                                  style: GoogleFonts.inter(
                                    fontSize: 11.0,
                                    fontWeight: _onlyHighImpact ? FontWeight.w800 : FontWeight.w600,
                                    color: _onlyHighImpact ? const Color(0xFFEF4444) : textColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(width: 8.0),

                    // Starred / Watchlist Toggle
                    Expanded(
                      child: InkWell(
                        onTap: () => setState(() => _onlyStarred = !_onlyStarred),
                        borderRadius: BorderRadius.circular(8.0),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 8.0),
                          decoration: BoxDecoration(
                            color: _onlyStarred
                                ? const Color(0xFFF59E0B).withValues(alpha: 0.15)
                                : (isDark ? Colors.white.withValues(alpha: 0.04) : Colors.black.withValues(alpha: 0.03)),
                            borderRadius: BorderRadius.circular(8.0),
                            border: Border.all(
                              color: _onlyStarred ? const Color(0xFFF59E0B) : Colors.transparent,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _onlyStarred ? Icons.star_rounded : Icons.star_border_rounded,
                                size: 18.0,
                                color: const Color(0xFFF59E0B),
                              ),
                              const SizedBox(width: 6.0),
                              Expanded(
                                child: Text(
                                  'Watchlist (${_starredIds.length})',
                                  style: GoogleFonts.inter(
                                    fontSize: 11.0,
                                    fontWeight: _onlyStarred ? FontWeight.w800 : FontWeight.w600,
                                    color: _onlyStarred ? const Color(0xFFF59E0B) : textColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        // Featured Next Major Meeting Hero Card
        if (nextEvent != null) ...[
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? [const Color(0xFF1F1D2B), const Color(0xFF14131C)]
                    : [const Color(0xFFFFFDF5), const Color(0xFFF9F6ED)],
              ),
              borderRadius: AppRadius.mdBorderRadius,
              border: Border.all(
                color: gold.withValues(alpha: 0.4),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: gold.withValues(alpha: 0.08),
                  blurRadius: 16.0,
                  spreadRadius: 0,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                          decoration: BoxDecoration(
                            color: gold.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6.0),
                          ),
                          child: Text(
                            'NEXT CRITICAL RELEASE',
                            style: GoogleFonts.inter(
                              fontSize: 10.0,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.0,
                              color: gold,
                            ),
                          ),
                        ),
                        if (nextEvent.hasLiveStream) ...[
                          const SizedBox(width: 8.0),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7.0, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6.0),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.videocam_rounded, size: 12.0, color: Color(0xFFEF4444)),
                                const SizedBox(width: 4.0),
                                Text(
                                  'LIVE WEBCAST',
                                  style: GoogleFonts.inter(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFFEF4444),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6.0),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.timer_outlined, size: 12.0, color: Color(0xFF10B981)),
                          const SizedBox(width: 4.0),
                          Text(
                            _formatCountdown(nextEvent.isoDatetime),
                            style: GoogleFonts.inter(
                              fontSize: 11.0,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF10B981),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Text(nextEvent.flag, style: const TextStyle(fontSize: 18.0)),
                    const SizedBox(width: 6.0),
                    Expanded(
                      child: Text(
                        nextEvent.title,
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 17.5,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6.0),
                Row(
                  children: [
                    const Icon(Icons.calendar_month_rounded, size: 14.0, color: Color(0xFFEF4444)),
                    const SizedBox(width: 4.0),
                    Text(
                      'Date: ${nextEvent.date}',
                      style: GoogleFonts.inter(fontSize: 12.0, fontWeight: FontWeight.w700, color: textColor),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    const Icon(Icons.access_time_rounded, size: 14.0, color: Color(0xFFEF4444)),
                    const SizedBox(width: 4.0),
                    Expanded(
                      child: Text(
                        'Time: ${_formatDisplayTime(nextEvent)}',
                        style: GoogleFonts.inter(fontSize: 12.0, fontWeight: FontWeight.w700, color: gold),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8.0),
                Text(
                  nextEvent.note,
                  style: GoogleFonts.inter(fontSize: 12.0, fontWeight: FontWeight.w400, color: mutedColor),
                ),
                const SizedBox(height: 10.0),
                Row(
                  children: [
                    Text(
                      'Forecast: ',
                      style: GoogleFonts.inter(fontSize: 11.5, color: mutedColor),
                    ),
                    Text(
                      nextEvent.forecast,
                      style: GoogleFonts.inter(fontSize: 12.0, fontWeight: FontWeight.w700, color: textColor),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Text(
                      'Previous: ',
                      style: GoogleFonts.inter(fontSize: 11.5, color: mutedColor),
                    ),
                    Text(
                      nextEvent.previous,
                      style: GoogleFonts.inter(fontSize: 12.0, fontWeight: FontWeight.w700, color: textColor),
                    ),
                    const Spacer(),
                    InkWell(
                      onTap: () => _showEventDetailModal(context, nextEvent),
                      child: Text(
                        'View Full Analysis →',
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: gold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],

        // CATEGORY FILTER CHIPS ROW (ALL, FOMC, CPI, NFP, CENTRAL BANK, GDP)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: [
              _buildCategoryChip('ALL', 'All Releases (${widget.events.length})', textColor, gold, isDark),
              const SizedBox(width: AppSpacing.xs),
              _buildCategoryChip('FOMC', '🏛️ FOMC & Fed', textColor, gold, isDark),
              const SizedBox(width: AppSpacing.xs),
              _buildCategoryChip('CPI', '📊 CPI & PCE Inflation', textColor, gold, isDark),
              const SizedBox(width: AppSpacing.xs),
              _buildCategoryChip('CENTRAL BANK', '🏦 Central Banks (ECB/BoE/BoJ/RBI)', textColor, gold, isDark),
              const SizedBox(width: AppSpacing.xs),
              _buildCategoryChip('NFP', '💼 NFP & Jobs', textColor, gold, isDark),
              const SizedBox(width: AppSpacing.xs),
              _buildCategoryChip('GDP', '📈 GDP Growth', textColor, gold, isDark),
            ],
          ),
        ),

        const SizedBox(height: AppSpacing.md),

        // EVENT LIST CARDS (CALENDAR FEED)
        if (widget.calendarError != null || widget.events.isEmpty)
          Container(
            padding: const EdgeInsets.all(AppSpacing.xl),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.black.withValues(alpha: 0.02),
              borderRadius: BorderRadius.circular(12.0),
              border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.25)),
            ),
            child: Column(
              children: [
                Icon(Icons.event_busy_rounded, size: 36.0, color: mutedColor),
                const SizedBox(height: 8.0),
                Text(
                  'Calendar unavailable',
                  style: GoogleFonts.inter(fontSize: 14.0, fontWeight: FontWeight.w700, color: textColor),
                ),
                const SizedBox(height: 4.0),
                Text(
                  widget.calendarError != null
                      ? 'Unable to load live economic calendar feed right now (${widget.calendarError}).'
                      : 'No live economic calendar events are available right now.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(fontSize: 12.0, color: mutedColor),
                ),
                if (widget.onRetry != null) ...[
                  const SizedBox(height: 8.0),
                  TextButton.icon(
                    onPressed: widget.onRetry,
                    icon: Icon(Icons.refresh_rounded, size: 16.0, color: gold),
                    label: Text('Retry', style: GoogleFonts.inter(color: gold, fontWeight: FontWeight.w600)),
                  ),
                ],
              ],
            ),
          )
        else if (displayEvents.isEmpty)
          Container(
            padding: const EdgeInsets.all(AppSpacing.xl),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.black.withValues(alpha: 0.02),
              borderRadius: BorderRadius.circular(12.0),
              border: Border.all(color: gold.withValues(alpha: 0.15)),
            ),
            child: Column(
              children: [
                Icon(Icons.search_off_rounded, size: 36.0, color: mutedColor),
                const SizedBox(height: 8.0),
                Text(
                  'No economic events match current filters',
                  style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w600, color: textColor),
                ),
                const SizedBox(height: 4.0),
                TextButton(
                  onPressed: _resetFilters,
                  child: Text('Reset Filters', style: GoogleFonts.inter(color: gold)),
                ),
              ],
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: displayEvents.length,
            separatorBuilder: (context, index) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (context, index) {
              final e = displayEvents[index];
              final isCritical = e.impact == 'High' || e.category == 'FOMC';
              final isStarred = _starredIds.contains(e.id);

              return GlassCard(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 12.0),
                child: InkWell(
                  onTap: () {
                    widget.onEventTap?.call(e.title);
                    _showEventDetailModal(context, e);
                  },
                  borderRadius: BorderRadius.circular(8.0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Country Flag & 3 Flame Volatility Dots
                      Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 3.0),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : Colors.black.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(4.0),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(e.flag, style: const TextStyle(fontSize: 12.0)),
                                const SizedBox(width: 4.0),
                                Text(
                                  e.currency,
                                  style: GoogleFonts.inter(
                                    fontSize: 10.0,
                                    fontWeight: FontWeight.w800,
                                    color: textColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6.0),
                          // 3 Volatility flame dots
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: List.generate(3, (dotIndex) {
                              final isActive = isCritical
                                  ? true
                                  : (e.impact == 'Medium' ? dotIndex < 2 : dotIndex == 0);
                              final dotColor = isCritical
                                  ? const Color(0xFFEF4444)
                                  : (e.impact == 'Medium' ? const Color(0xFFF59E0B) : const Color(0xFF6B7280));
                              return Container(
                                margin: const EdgeInsets.symmetric(horizontal: 1.0),
                                width: 5.0,
                                height: 5.0,
                                decoration: BoxDecoration(
                                  color: isActive ? dotColor : dotColor.withValues(alpha: 0.2),
                                  shape: BoxShape.circle,
                                ),
                              );
                            }),
                          ),
                        ],
                      ),
                      const SizedBox(width: AppSpacing.md),

                      // Event Details: Title, Date, Time, Forecast, Previous, Actual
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
                                if (e.hasLiveStream) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5.0, vertical: 2.0),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(4.0),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.videocam_rounded, size: 10.0, color: Color(0xFFEF4444)),
                                        const SizedBox(width: 3.0),
                                        Text(
                                          'LIVE',
                                          style: GoogleFonts.inter(
                                            fontSize: 9.0,
                                            fontWeight: FontWeight.w800,
                                            color: const Color(0xFFEF4444),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 5.0),
                                ],
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
                                  decoration: BoxDecoration(
                                    color: gold.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(4.0),
                                  ),
                                  child: Text(
                                    e.category,
                                    style: GoogleFonts.inter(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: gold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4.0),

                            // Date & Time highlighted
                            Row(
                              children: [
                                Icon(Icons.calendar_today_rounded, size: 12.0, color: gold),
                                const SizedBox(width: 4.0),
                                Text(
                                  e.date,
                                  style: GoogleFonts.inter(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: textColor,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.md),
                                Icon(Icons.schedule_rounded, size: 12.0, color: gold),
                                const SizedBox(width: 4.0),
                                Expanded(
                                  child: Text(
                                    _formatDisplayTime(e),
                                    style: GoogleFonts.inter(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: gold,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 4.0),
                            // Metrics: Actual, Forecast, Previous
                            Row(
                              children: [
                                if (e.actual != '--') ...[
                                  Text(
                                    'Actual: ',
                                    style: GoogleFonts.inter(fontSize: 11.0, color: mutedColor),
                                  ),
                                  Text(
                                    e.actual,
                                    style: GoogleFonts.inter(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF10B981),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.md),
                                ],
                                Text(
                                  'Forecast: ${e.forecast}',
                                  style: GoogleFonts.inter(fontSize: 11.0, color: mutedColor),
                                ),
                                const SizedBox(width: AppSpacing.md),
                                Text(
                                  'Previous: ${e.previous}',
                                  style: GoogleFonts.inter(fontSize: 11.0, color: mutedColor),
                                ),
                              ],
                            ),
                            if (e.latestReleasedValue != null &&
                                e.latestReleasedValue!.isNotEmpty) ...[
                              const SizedBox(height: 3.0),
                              Text(
                                'FRED Latest${e.latestReleasedPeriod != null ? ' (${e.latestReleasedPeriod})' : ''}: ${e.latestReleasedValue}',
                                style: GoogleFonts.inter(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF10B981),
                                ),
                              ),
                            ],

                            if (e.affectedPairs.isNotEmpty) ...[
                              const SizedBox(height: 4.0),
                              Row(
                                children: [
                                  Text(
                                    'Pairs: ',
                                    style: GoogleFonts.inter(fontSize: 10.0, color: mutedColor),
                                  ),
                                  Text(
                                    e.affectedPairs.join(' • '),
                                    style: GoogleFonts.inter(
                                      fontSize: 10.0,
                                      fontWeight: FontWeight.w600,
                                      color: gold,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),

                      // Watchlist Star Icon Button
                      IconButton(
                        icon: Icon(
                          isStarred ? Icons.star_rounded : Icons.star_border_rounded,
                          size: 18.0,
                          color: isStarred ? const Color(0xFFF59E0B) : mutedColor.withValues(alpha: 0.5),
                        ),
                        onPressed: () {
                          setState(() {
                            if (_starredIds.contains(e.id)) {
                              _starredIds.remove(e.id);
                            } else {
                              _starredIds.add(e.id);
                            }
                          });
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildHorizonChip(String key, String label) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;
    final isSelected = _selectedHorizon == key;

    return InkWell(
      onTap: () => setState(() => _selectedHorizon = key),
      borderRadius: BorderRadius.circular(6.0),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 5.0),
        decoration: BoxDecoration(
          color: isSelected
              ? gold.withValues(alpha: 0.2)
              : (isDark ? Colors.white.withValues(alpha: 0.04) : Colors.black.withValues(alpha: 0.03)),
          borderRadius: BorderRadius.circular(6.0),
          border: Border.all(color: isSelected ? gold : Colors.transparent),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 11.0,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? gold : textColor,
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryChip(String key, String label, Color textColor, Color gold, bool isDark) {
    final isSelected = _selectedCategory == key;
    return InkWell(
      onTap: () => setState(() => _selectedCategory = key),
      borderRadius: AppRadius.pillBorderRadius,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
        decoration: BoxDecoration(
          color: isSelected
              ? gold.withValues(alpha: 0.2)
              : (isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.04)),
          borderRadius: AppRadius.pillBorderRadius,
          border: Border.all(
            color: isSelected ? gold : Colors.transparent,
            width: 1.0,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? gold : textColor,
          ),
        ),
      ),
    );
  }
}
