import 'package:material_ui/material_ui.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/features/briefing/presentation/widgets/forex_market_calendar_card.dart';
export 'package:hitech/features/briefing/presentation/widgets/forex_market_calendar_card.dart';

/// Backwards-compatible wrapper around [ForexMarketCalendarCard].
class EconomicCalendarCard extends StatelessWidget {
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

  const EconomicCalendarCard({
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
  Widget build(BuildContext context) {
    return ForexMarketCalendarCard(
      events: events,
      onEventTap: onEventTap,
      onAskHiTech: onAskHiTech,
      onExpandFullscreen: onExpandFullscreen,
      calendarError: calendarError,
      calendarStale: calendarStale,
      calendarFetchedAt: calendarFetchedAt,
      isLoading: isLoading,
      onRetry: onRetry,
      timezoneMode: timezoneMode,
      onTimezoneChanged: onTimezoneChanged,
    );
  }
}
