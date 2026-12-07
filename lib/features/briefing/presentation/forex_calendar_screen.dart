import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/features/briefing/presentation/widgets/calendar_status_widgets.dart';
import 'package:hitech/features/briefing/presentation/widgets/economic_calendar_helpers.dart';
import 'package:hitech/features/briefing/presentation/widgets/forex_market_calendar_card.dart';
import 'package:hitech/features/briefing/presentation/widgets/market_mood_brief_card.dart';
import 'package:hitech/features/briefing/presentation/widgets/market_snapshot_strip.dart';
import 'package:hitech/features/briefing/presentation/widgets/next_big_event_card.dart';
import 'package:hitech/features/briefing/state/briefing_controller.dart';
import 'package:hitech/features/briefing/state/briefing_state.dart';
import 'package:hitech/features/markets/presentation/widgets/market_detail_sheet.dart';
import 'package:hitech/features/markets/state/markets_controller.dart';

/// Forex & Macro Economic Calendar screen composed from focused live widgets:
/// Next Big Event countdown, Market Snapshot strip, Mood + AI Brief,
/// Filters + Day-grouped Calendar, Stale badges, Skeletons, and 15m alerts.
class ForexCalendarScreen extends ConsumerStatefulWidget {
  const ForexCalendarScreen({super.key});

  @override
  ConsumerState<ForexCalendarScreen> createState() => _ForexCalendarScreenState();
}

class _ForexCalendarScreenState extends ConsumerState<ForexCalendarScreen> {
  String _timezoneMode = 'IST';

  void _handleAskHiTech(EconomicEventItem event, MarketSnapshotData? snapshot) {
    askHiTechAboutEvent(
      context: context,
      ref: ref,
      event: event,
      timezoneMode: _timezoneMode,
      snapshot: snapshot,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(briefingControllerProvider);
    final notifier = ref.read(briefingControllerProvider.notifier);
    final marketsState = ref.watch(marketsControllerProvider);
    final marketsNotifier = ref.read(marketsControllerProvider.notifier);
    final appTheme = context.appTheme;
    final isDark = appTheme.isDark;
    final digest = state.digest;
    final events = digest?.economicEvents ?? const <EconomicEventItem>[];
    final calendarError = state.calendarError ?? digest?.calendarError;
    final calendarStale = state.calendarStale || (digest?.calendarStale ?? false);
    final calendarFetchedAt = state.calendarFetchedAt ?? digest?.calendarFetchedAt;
    final isLoading =
        (state.status == BriefingStatus.loading || state.isCalendarLoading) &&
            events.isEmpty;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RefreshIndicator(
        onRefresh: () => notifier.refreshBriefing(userInitiated: true),
        color: appTheme.primary,
        backgroundColor: appTheme.surfaceHigh,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(24.0, 20.0, 24.0, 48.0),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1280.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(
                    context,
                    state,
                    notifier,
                    appTheme,
                    isDark,
                    calendarStale,
                    calendarFetchedAt,
                  ),
                  const SizedBox(height: 18.0),

                  // 1. Top: 'Next big event' live countdown card
                  NextBigEventCard(
                    events: events,
                    timezoneMode: _timezoneMode,
                    calendarError: calendarError,
                    isLoading: isLoading,
                    onAskHiTech: (ev) => _handleAskHiTech(ev, state.marketSnapshot),
                  ),
                  const SizedBox(height: 16.0),

                  // 2. Market snapshot strip (USDINR, DXY, EURUSD, Gold, Nifty, VIX)
                  MarketSnapshotStrip(
                    snapshot: state.marketSnapshot,
                    liveQuotesBySymbol: marketsState.quotesBySymbol,
                    isLoading:
                        (state.isSnapshotLoading || marketsState.isLoading) &&
                            state.marketSnapshot == null &&
                            marketsState.quotesBySymbol.isEmpty,
                    error: marketsState.error ?? state.snapshotError,
                    onRetry: () {
                      marketsNotifier.retry();
                      notifier.refreshBriefing(userInitiated: true);
                    },
                    onTapQuote: (quote) =>
                        showMarketDetailSheet(context: context, quote: quote),
                  ),
                  const SizedBox(height: 16.0),

                  // 3. Mood chip + 5-line Hinglish AI brief
                  MarketMoodBriefCard(
                    snapshot: state.marketSnapshot,
                    brief: state.marketBrief,
                    isLoading: state.isSnapshotLoading && state.marketBrief == null,
                    error: state.briefError,
                  ),
                  const SizedBox(height: 18.0),

                  // 4-8. Filters, Day-grouped IST/UTC/Local calendar, Error/Skeleton states
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20.0),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF16171E).withValues(alpha: 0.92)
                          : appTheme.surface,
                      borderRadius: BorderRadius.circular(20.0),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : appTheme.border,
                      ),
                    ),
                    child: ForexMarketCalendarCard(
                      events: events,
                      calendarError: calendarError,
                      calendarStale: calendarStale,
                      calendarFetchedAt: calendarFetchedAt,
                      isLoading: isLoading,
                      timezoneMode: _timezoneMode,
                      onTimezoneChanged: (tz) => setState(() => _timezoneMode = tz),
                      onAskHiTech: (ev) => _handleAskHiTech(ev, state.marketSnapshot),
                      onRetry: () => notifier.refreshBriefing(userInitiated: true),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    BriefingState state,
    BriefingController notifier,
    AppThemeExtension appTheme,
    bool isDark,
    bool calendarStale,
    String? calendarFetchedAt,
  ) {
    return Wrap(
      spacing: 12.0,
      runSpacing: 10.0,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: () => context.go('/briefing'),
              borderRadius: BorderRadius.circular(12.0),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF1A1B24).withValues(alpha: 0.85)
                      : appTheme.surface,
                  borderRadius: BorderRadius.circular(12.0),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.09)
                        : appTheme.border,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.arrow_back_rounded, size: 16.0, color: appTheme.primary),
                    const SizedBox(width: 6.0),
                    Text(
                      'Briefing',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: appTheme.text,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 14.0),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Forex & Macro Calendar',
                  style: GoogleFonts.inter(
                    fontSize: 20.0,
                    fontWeight: FontWeight.w700,
                    color: appTheme.text,
                  ),
                ),
                Text(
                  'Live Multi-Timezone Schedule & AI Macro Pulse',
                  style: GoogleFonts.inter(fontSize: 11.5, color: appTheme.mutedText),
                ),
              ],
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (calendarStale) ...[
              CalendarStaleBadge(fetchedAtIso: calendarFetchedAt),
              const SizedBox(width: 8.0),
            ],
            FilterChip(
              avatar: Icon(
                state.highImpactAlertsEnabled
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_none_rounded,
                size: 16.0,
                color: state.highImpactAlertsEnabled
                    ? const Color(0xFF10B981)
                    : appTheme.mutedText,
              ),
              label: Text(
                state.highImpactAlertsEnabled
                    ? '15m Alerts (${state.scheduledAlertsCount})'
                    : '15m High-Impact Alerts',
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: appTheme.text,
                ),
              ),
              selected: state.highImpactAlertsEnabled,
              onSelected: (val) => notifier.toggleHighImpactAlerts(val),
            ),
            const SizedBox(width: 8.0),
            IconButton(
              tooltip: 'Refresh Live Feed',
              onPressed: state.isManualRefreshing
                  ? null
                  : () => notifier.refreshBriefing(userInitiated: true),
              icon: Icon(Icons.refresh_rounded, color: appTheme.primary),
            ),
          ],
        ),
      ],
    );
  }
}
