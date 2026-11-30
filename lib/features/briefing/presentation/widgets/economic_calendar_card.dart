import 'package:material_ui/material_ui.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/features/briefing/presentation/widgets/forex_market_calendar_card.dart';
export 'package:hitech/features/briefing/presentation/widgets/forex_market_calendar_card.dart';

/// Backwards-compatible alias for [ForexMarketCalendarCard].
class EconomicCalendarCard extends StatelessWidget {
  final List<EconomicEventItem> events;
  final void Function(String eventTitle)? onEventTap;
  final VoidCallback? onExpandFullscreen;

  const EconomicCalendarCard({
    super.key,
    required this.events,
    this.onEventTap,
    this.onExpandFullscreen,
  });

  @override
  Widget build(BuildContext context) {
    return ForexMarketCalendarCard(
      events: events,
      onEventTap: onEventTap,
      onExpandFullscreen: onExpandFullscreen,
    );
  }
}
