import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/features/briefing/presentation/widgets/calendar_status_widgets.dart';
import 'package:hitech/features/briefing/presentation/widgets/economic_calendar_filters.dart';
import 'package:hitech/features/briefing/presentation/widgets/economic_calendar_helpers.dart';
import 'package:hitech/features/briefing/presentation/widgets/economic_event_row.dart';

/// Modular Forex & Macro Economic Calendar Card.
/// Supports Impact/Currency/Day filters (default: High + Medium, next 7 days),
/// day grouping, IST/UTC/Local toggle, better/worse actuals, expandable explanations,
/// stale-cache age badges, loading skeletons, and 'Ask HiTech' actions.
class ForexMarketCalendarCard extends StatefulWidget {
  final List<EconomicEventItem> events;
  final void Function(String eventTitle)? onEventTap;
  final void Function(EconomicEventItem event)? onAskHiTech;
  final VoidCallback? onExpandFullscreen;
  final String? calendarError;
  final bool calendarStale;
  final String? calendarFetchedAt;
  final bool isLoading;
  final VoidCallback? onRetry;
  final String? timezoneMode;
  final ValueChanged<String>? onTimezoneChanged;

  const ForexMarketCalendarCard({
    super.key,
    required this.events,
    this.onEventTap,
    this.onAskHiTech,
    this.onExpandFullscreen,
    this.calendarError,
    this.calendarStale = false,
    this.calendarFetchedAt,
    this.isLoading = false,
    this.onRetry,
    this.timezoneMode,
    this.onTimezoneChanged,
  });

  @override
  State<ForexMarketCalendarCard> createState() => _ForexMarketCalendarCardState();
}

class _ForexMarketCalendarCardState extends State<ForexMarketCalendarCard> {
  Set<String> _selectedImpacts = {'High', 'Medium'};
  Set<String> _selectedCurrencies = <String>{};
  int _daysHorizon = 7; // Default: next 7 days
  String _localTimezoneMode = 'IST';

  String get _effectiveTz => widget.timezoneMode ?? _localTimezoneMode;

  void _setTimezone(String tz) {
    if (widget.onTimezoneChanged != null) {
      widget.onTimezoneChanged!(tz);
    } else {
      setState(() => _localTimezoneMode = tz);
    }
  }

  void _toggleImpact(String impact) {
    setState(() {
      final next = Set<String>.from(_selectedImpacts);
      if (next.contains(impact)) {
        if (next.length > 1) {
          next.remove(impact);
        }
      } else {
        next.add(impact);
      }
      _selectedImpacts = next;
    });
  }

  void _toggleCurrency(String? currency) {
    setState(() {
      if (currency == null) {
        _selectedCurrencies = <String>{};
      } else {
        final next = Set<String>.from(_selectedCurrencies);
        if (next.contains(currency)) {
          next.remove(currency);
        } else {
          next.add(currency);
        }
        _selectedCurrencies = next;
      }
    });
  }

  void _resetFilters() {
    setState(() {
      _selectedImpacts = {'High', 'Medium'};
      _selectedCurrencies = <String>{};
      _daysHorizon = 7;
    });
  }

  List<EconomicEventItem> get _filteredEvents {
    final nowUtc = DateTime.now().toUtc();
    final Duration tzOffset = _effectiveTz.toUpperCase() == 'IST'
        ? const Duration(hours: 5, minutes: 30)
        : (_effectiveTz.toUpperCase() == 'LOCAL'
            ? nowUtc.toLocal().timeZoneOffset
            : Duration.zero);
    final refZone = nowUtc.add(tzOffset);
    final startOfTodayUtc =
        DateTime.utc(refZone.year, refZone.month, refZone.day).subtract(tzOffset);
    final endCutoffUtc = _daysHorizon < 0
        ? null
        : (_daysHorizon == 0
            ? startOfTodayUtc.add(const Duration(days: 1))
            : nowUtc.add(Duration(days: _daysHorizon)));

    final items = widget.events.where((e) {
      if (_selectedImpacts.isNotEmpty &&
          !_selectedImpacts.any((imp) => imp.toLowerCase() == e.impact.toLowerCase())) {
        return false;
      }
      if (_selectedCurrencies.isNotEmpty &&
          !_selectedCurrencies.contains(e.currency.toUpperCase())) {
        return false;
      }
      if (endCutoffUtc != null) {
        final evUtc = parseEventUtc(e);
        if (evUtc != null &&
            (evUtc.isBefore(startOfTodayUtc) || evUtc.isAfter(endCutoffUtc))) {
          return false;
        }
      }
      return true;
    }).toList();

    items.sort((a, b) {
      final da = parseEventUtc(a);
      final db = parseEventUtc(b);
      if (da == null && db == null) return 0;
      if (da == null) return 1;
      if (db == null) return -1;
      return da.compareTo(db);
    });
    return items;
  }

  Map<String, List<EconomicEventItem>> _groupByDay(List<EconomicEventItem> events) {
    final grouped = <String, List<EconomicEventItem>>{};
    for (final ev in events) {
      final header = formatEventDayHeader(ev, timezoneMode: _effectiveTz);
      grouped.putIfAbsent(header, () => <EconomicEventItem>[]).add(ev);
    }
    return grouped;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;
    final mutedColor = isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText;
    final filtered = _filteredEvents;
    final grouped = _groupByDay(filtered);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Card Title + Status / Stale / Expand Controls
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7.0),
              decoration: BoxDecoration(
                color: gold.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10.0),
                border: Border.all(color: gold.withValues(alpha: 0.3)),
              ),
              child: Icon(Icons.candlestick_chart_rounded, color: gold, size: 20.0),
            ),
            const SizedBox(width: 10.0),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Forex Market Calendar',
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 19.0,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8.0),
                      if (widget.calendarStale)
                        CalendarStaleBadge(fetchedAtIso: widget.calendarFetchedAt),
                    ],
                  ),
                  Text(
                    'ForexFactory Live Feed • ${filtered.length} releases shown',
                    style: GoogleFonts.inter(fontSize: 11.5, color: mutedColor),
                  ),
                ],
              ),
            ),
            if (widget.onExpandFullscreen != null)
              IconButton(
                tooltip: 'Open Fullscreen Forex Calendar',
                icon: Icon(Icons.open_in_new_rounded, size: 18.0, color: gold),
                onPressed: widget.onExpandFullscreen,
              ),
          ],
        ),
        const SizedBox(height: 14.0),

        // Interactive Filter Bar (Impact, Currency, Day, IST/UTC/Local)
        EconomicCalendarFilters(
          selectedImpacts: _selectedImpacts,
          selectedCurrencies: _selectedCurrencies,
          daysHorizon: _daysHorizon,
          timezoneMode: _effectiveTz,
          onToggleImpact: _toggleImpact,
          onToggleCurrency: _toggleCurrency,
          onDaysChanged: (d) => setState(() => _daysHorizon = d),
          onTimezoneChanged: _setTimezone,
          onReset: _resetFilters,
        ),
        const SizedBox(height: 14.0),

        // Body State: Skeleton Loading | Unavailable Error | Filter Empty | Day-Grouped List
        if (widget.isLoading && widget.events.isEmpty)
          const CalendarSkeletonView(rows: 4)
        else if (widget.calendarError != null || widget.events.isEmpty)
          CalendarErrorCard(
            errorCode: widget.calendarError,
            onRetry: widget.onRetry,
          )
        else if (filtered.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24.0),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.03)
                  : Colors.black.withValues(alpha: 0.02),
              borderRadius: BorderRadius.circular(12.0),
              border: Border.all(color: gold.withValues(alpha: 0.18)),
            ),
            child: Column(
              children: [
                Icon(Icons.filter_alt_off_rounded, size: 32.0, color: mutedColor),
                const SizedBox(height: 8.0),
                Text(
                  'No economic events match current filters',
                  style: GoogleFonts.inter(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 6.0),
                TextButton(
                  onPressed: _resetFilters,
                  child: Text('Reset Filters', style: GoogleFonts.inter(color: gold)),
                ),
              ],
            ),
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: grouped.entries.map((entry) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8.0),
                      child: Text(
                        entry.key,
                        style: GoogleFonts.inter(
                          fontSize: 12.0,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                          color: gold,
                        ),
                      ),
                    ),
                    ...entry.value.map(
                      (ev) => Padding(
                        padding: const EdgeInsets.only(bottom: 8.0),
                        child: EconomicEventRow(
                          event: ev,
                          timezoneMode: _effectiveTz,
                          onAskHiTech: widget.onAskHiTech,
                          onEventTap: widget.onEventTap,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
      ],
    );
  }
}
