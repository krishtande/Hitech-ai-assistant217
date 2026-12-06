import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/motion_helper.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/briefing/presentation/widgets/forex_market_calendar_card.dart';
import 'package:hitech/features/briefing/state/briefing_controller.dart';
import 'package:hitech/features/briefing/state/briefing_state.dart';
import 'package:hitech/shared/widgets/floating_stats_capsule.dart';
import 'package:hitech/shared/widgets/geometric_clover_logo.dart';
import 'package:hitech/shared/widgets/spline_chart_widget.dart';
import 'package:hitech/shared/widgets/wave_sparkline.dart';

/// Flagship Bento Forex & Economic Calendar Screen
/// Adapts seamlessly between Daylight Minimal light mode and Obsidian dark glass.
class ForexCalendarScreen extends ConsumerWidget {
  const ForexCalendarScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(briefingControllerProvider);
    final notifier = ref.read(briefingControllerProvider.notifier);
    final appTheme = context.appTheme;
    final isDark = appTheme.isDark;

    if (state.status == BriefingStatus.loading && state.digest == null) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: Center(
          child: CircularProgressIndicator(color: appTheme.primary),
        ),
      );
    }

    final digest = state.digest;
    final reduced = MotionHelper.isReduced(context, ref);
    final events = digest?.economicEvents ?? const [];
    final calendarError = state.calendarError ?? digest?.calendarError;
    final calendarStale = state.calendarStale || (digest?.calendarStale ?? false);
    final calendarFetchedAt = state.calendarFetchedAt ?? digest?.calendarFetchedAt;
    final highImpactCount = events.where((e) => e.impact == 'High' || e.category == 'FOMC').length;
    final centralBankCount = events.where((e) => e.category == 'CENTRAL BANK' || e.category == 'FOMC').length;
    final cardRadius = isDark ? 28.0 : 18.0;
    final useBlur = isDark && !reduced;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RefreshIndicator(
        onRefresh: () => notifier.refreshBriefing(),
        color: appTheme.primary,
        backgroundColor: appTheme.surfaceHigh,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(28.0, 20.0, 28.0, 48.0),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1380.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top Header: Breadcrumb Pill & Live Sentinel Status
                  _buildTopHeader(context, notifier, appTheme),
                  const SizedBox(height: 24.0),

                  // Flagship Forex Bento Grid
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth >= 960.0;
                      if (isWide) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Left Hero Bento Card (62% width)
                            Expanded(
                              flex: 62,
                              child: _buildForexHeroCard(
                                context,
                                appTheme,
                                reduced,
                                events.length,
                                highImpactCount,
                                centralBankCount,
                              ),
                            ),
                            const SizedBox(width: 20.0),
                            // Right Bento Cards (38% width)
                            Expanded(
                              flex: 38,
                              child: Column(
                                children: [
                                  _buildCurrencyStrengthCard(appTheme, reduced),
                                  const SizedBox(height: 20.0),
                                  _buildNextReleaseAlertCard(
                                    appTheme,
                                    reduced,
                                    events: events,
                                    calendarError: calendarError,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      } else {
                        // Stacked layout for tablet / mobile
                        return Column(
                          children: [
                            _buildForexHeroCard(
                              context,
                              appTheme,
                              reduced,
                              events.length,
                              highImpactCount,
                              centralBankCount,
                            ),
                            const SizedBox(height: 20.0),
                            _buildCurrencyStrengthCard(appTheme, reduced),
                            const SizedBox(height: 20.0),
                            _buildNextReleaseAlertCard(
                              appTheme,
                              reduced,
                              events: events,
                              calendarError: calendarError,
                            ),
                          ],
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 24.0),

                  // Interactive Economic Calendar Bento Section
                  ClipRRect(
                    borderRadius: BorderRadius.circular(cardRadius),
                    child: useBlur
                        ? BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 18.0, sigmaY: 18.0),
                            child: Container(
                              padding: const EdgeInsets.all(24.0),
                              decoration: BoxDecoration(
                                color: const Color(0xFF16171E).withValues(alpha: 0.75),
                                borderRadius: BorderRadius.circular(cardRadius),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.08),
                                  width: 1.0,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.30),
                                    blurRadius: 24.0,
                                    offset: const Offset(0, 10),
                                  ),
                                ],
                              ),
                              child: ForexMarketCalendarCard(
                                events: events,
                                calendarError: calendarError,
                                calendarStale: calendarStale,
                                calendarFetchedAt: calendarFetchedAt,
                                onRetry: () => notifier.refreshBriefing(userInitiated: true),
                              ),
                            ),
                          )
                        : Container(
                            padding: const EdgeInsets.all(24.0),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF16171E).withValues(alpha: 0.94)
                                  : appTheme.surface,
                              borderRadius: BorderRadius.circular(cardRadius),
                              border: Border.all(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.08)
                                    : appTheme.border,
                                width: 1.0,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: isDark ? 0.24 : 0.04),
                                  blurRadius: isDark ? 20.0 : 14.0,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: ForexMarketCalendarCard(
                              events: events,
                              calendarError: calendarError,
                              calendarStale: calendarStale,
                              calendarFetchedAt: calendarFetchedAt,
                              onRetry: () => notifier.refreshBriefing(userInitiated: true),
                            ),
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

  // Top Screen Header
  Widget _buildTopHeader(
    BuildContext context,
    BriefingController notifier,
    AppThemeExtension appTheme,
  ) {
    final isDark = appTheme.isDark;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Row(
            children: [
              InkWell(
                onTap: () => context.go('/briefing'),
                borderRadius: BorderRadius.circular(14.0),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 8.0),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF1A1B24).withValues(alpha: 0.85)
                        : appTheme.surface,
                    borderRadius: BorderRadius.circular(14.0),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.09)
                          : appTheme.border,
                      width: 1.0,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.arrow_back_rounded,
                        size: 16.0,
                        color: appTheme.primary,
                      ),
                      const SizedBox(width: 8.0),
                      Text(
                        'Executive Briefing',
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
              const SizedBox(width: 16.0),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Forex Market Sentinel',
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 22.0,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                        color: appTheme.text,
                      ),
                    ),
                    Text(
                      'Institutional Economic Releases & Rate Decisions',
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 12.0,
                        fontWeight: FontWeight.w400,
                        color: appTheme.mutedText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12.0),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Live Status Pill
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
              decoration: BoxDecoration(
                color: const Color(0xFF059669).withValues(alpha: isDark ? 0.14 : 0.10),
                borderRadius: BorderRadius.circular(14.0),
                border: Border.all(
                  color: const Color(0xFF059669).withValues(alpha: 0.25),
                  width: 1.0,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6.0,
                    height: 6.0,
                    decoration: const BoxDecoration(
                      color: Color(0xFF059669),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6.0),
                  Text(
                    'LIVE FEED • T+0',
                    style: GoogleFonts.inter(
                      fontSize: 11.0,
                      fontWeight: FontWeight.w700,
                      color: isDark ? const Color(0xFF10B981) : const Color(0xFF059669),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10.0),
            // Refresh Button
            Tooltip(
              message: 'Refresh Economic Calendar',
              child: InkWell(
                onTap: () => notifier.refreshBriefing(),
                borderRadius: BorderRadius.circular(12.0),
                child: Container(
                  width: 38.0,
                  height: 38.0,
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF1B1A22).withValues(alpha: 0.8)
                        : appTheme.surface,
                    borderRadius: BorderRadius.circular(12.0),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : appTheme.border,
                      width: 1.0,
                    ),
                  ),
                  child: Icon(
                    Icons.refresh_rounded,
                    color: appTheme.mutedText,
                    size: 19.0,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // Hero Bento Card: Clean daylight surface in light mode, frosted glass in dark mode
  Widget _buildForexHeroCard(
    BuildContext context,
    AppThemeExtension appTheme,
    bool reduced,
    int totalEvents,
    int highImpactCount,
    int centralBankCount,
  ) {
    final isDark = appTheme.isDark;
    final cardRadius = isDark ? 28.0 : 18.0;
    final ctaBg = isDark ? Colors.white : appTheme.primary;
    final ctaFg = ThemeData.estimateBrightnessForColor(ctaBg) == Brightness.dark
        ? Colors.white
        : const Color(0xFF0F172A);

    final content = Container(
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF16171E).withValues(alpha: 0.75)
            : appTheme.surface,
        borderRadius: BorderRadius.circular(cardRadius),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.09) : appTheme.border,
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.40 : 0.04),
            blurRadius: isDark ? 30.0 : 16.0,
            offset: Offset(0, isDark ? 12 : 6),
          ),
        ],
      ),
      child: Stack(
        children: [
          if (isDark)
            Positioned(
              top: -30.0,
              right: 30.0,
              child: Container(
                width: 260.0,
                height: 260.0,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFFE26D34).withValues(alpha: 0.22),
                      const Color(0xFFF97316).withValues(alpha: 0.08),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.45, 1.0],
                  ),
                ),
              ),
            ),

          // Content Layout
          Padding(
            padding: const EdgeInsets.all(28.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Pill
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 5.0),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : appTheme.surfaceHigh,
                    borderRadius: BorderRadius.circular(20.0),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.12)
                          : appTheme.border,
                      width: 1.0,
                    ),
                  ),
                  child: Text(
                    'GLOBAL MACRO SENTINEL • G10 & ASIA-PACIFIC',
                    style: GoogleFonts.inter(
                      fontSize: 11.0,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.8,
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.85)
                          : appTheme.mutedText,
                    ),
                  ),
                ),
                const SizedBox(height: 18.0),

                // Headline
                Text(
                  'Global Currency &\nMacro Volatility',
                  style: GoogleFonts.inter(
                    fontSize: 32.0,
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                    letterSpacing: -0.8,
                    color: appTheme.text,
                  ),
                ),
                const SizedBox(height: 12.0),

                // Description text
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460.0),
                  child: Text(
                    'Live tracking of institutional releases, central bank interest rate decisions (FOMC, ECB, BOJ, RBI), inflation metrics, and liquidity shifts.',
                    style: GoogleFonts.inter(
                      fontSize: 14.0,
                      height: 1.5,
                      fontWeight: FontWeight.w400,
                      color: appTheme.mutedText,
                    ),
                  ),
                ),
                const SizedBox(height: 22.0),

                // Primary CTA Button
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => context.go('/chat'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
                      decoration: BoxDecoration(
                        color: ctaBg,
                        borderRadius: BorderRadius.circular(isDark ? 999.0 : 12.0),
                        boxShadow: [
                          BoxShadow(
                            color: ctaBg.withValues(alpha: isDark ? 0.20 : 0.18),
                            blurRadius: isDark ? 16.0 : 10.0,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Text(
                        'Analyze Currency Shifts with AI',
                        style: GoogleFonts.inter(
                          fontSize: 14.0,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.1,
                          color: ctaFg,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 28.0),

                // Signature Floating Stats Capsule Bar
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: FloatingStatsCapsule(
                    metrics: [
                      CapsuleMetric(
                        value: '$highImpactCount 3★',
                        label: 'High Impact',
                        dotColor: const Color(0xFFEF4444), // Red
                      ),
                      CapsuleMetric(
                        value: '$centralBankCount Fed/CB',
                        label: 'Rate Decisions',
                        dotColor: const Color(0xFF10B981), // Emerald
                      ),
                      const CapsuleMetric(
                        value: '104.2',
                        label: 'DXY Index',
                        dotColor: Color(0xFFD97706), // Amber
                      ),
                      CapsuleMetric(
                        value: '$totalEvents Live',
                        label: 'Total Feeds',
                        dotColor: const Color(0xFF06B6D4), // Cyan
                      ),
                    ],
                    tooltip: 'Consult Forex Intelligence',
                    onActionTap: () => context.go('/chat'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(cardRadius),
      child: isDark && !reduced
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20.0, sigmaY: 20.0),
              child: content,
            )
          : content,
    );
  }

  // Bento Card 1: Currency Strength & Volatility Pulse (Spline Dual-Curve Chart)
  Widget _buildCurrencyStrengthCard(AppThemeExtension appTheme, bool reduced) {
    final isDark = appTheme.isDark;
    final cardRadius = isDark ? 28.0 : 18.0;
    final dxyAccent = isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
    final counterAccent = isDark ? const Color(0xFF06B6D4) : appTheme.primary;

    final card = Container(
      height: 220.0,
      padding: const EdgeInsets.all(22.0),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF16171E).withValues(alpha: 0.75)
            : appTheme.surface,
        borderRadius: BorderRadius.circular(cardRadius),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.08) : appTheme.border,
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.04),
            blurRadius: isDark ? 20.0 : 14.0,
            offset: Offset(0, isDark ? 8 : 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        'Currency Strength Pulse',
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: appTheme.text,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6.0),
                    Icon(
                      Icons.show_chart_rounded,
                      color: dxyAccent,
                      size: 16.0,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8.0),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                decoration: BoxDecoration(
                  color: dxyAccent.withValues(alpha: isDark ? 0.15 : 0.12),
                  borderRadius: BorderRadius.circular(12.0),
                ),
                child: Text(
                  'DXY 104.2 ▲',
                  style: GoogleFonts.inter(
                    fontSize: 11.0,
                    fontWeight: FontWeight.w700,
                    color: dxyAccent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12.0),
          Expanded(
            child: SplineChartWidget(
              height: 140.0,
              primaryColor: dxyAccent,
              secondaryColor: counterAccent,
              peakValue: '104.2',
              yLabels: const ['106', '104', '102', '100'],
              xLabels: const ['08:00', '12:00', '16:00', '20:00', 'Now'],
            ),
          ),
        ],
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(cardRadius),
      child: isDark && !reduced
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18.0, sigmaY: 18.0),
              child: card,
            )
          : card,
    );
  }

  // Bento Card 2: Upcoming High-Impact Release Alert
  Widget _buildNextReleaseAlertCard(
    AppThemeExtension appTheme,
    bool reduced, {
    required List<dynamic> events,
    String? calendarError,
  }) {
    final isDark = appTheme.isDark;
    final cardRadius = isDark ? 28.0 : 18.0;
    dynamic nextEvent;
    for (final ev in events) {
      if (ev.impact == 'High' || ev.category == 'FOMC') {
        nextEvent = ev;
        break;
      }
    }
    nextEvent ??= events.isNotEmpty ? events.first : null;
    final hasEvent = nextEvent != null;
    final badgeText = !hasEvent
        ? (calendarError != null ? 'FEED OFFLINE' : 'NO RELEASES')
        : '🔴 3★ VOLATILE';
    final headlineText = hasEvent
        ? nextEvent.title as String
        : (calendarError != null ? 'Calendar unavailable' : 'No upcoming releases');
    final subText = hasEvent
        ? '${nextEvent.date} • ${nextEvent.time}${nextEvent.forecast != '--' ? ' (Fcst: ${nextEvent.forecast})' : ''}'
        : 'Live economic calendar feed will appear here once connected.';

    final card = Container(
      height: 190.0,
      padding: const EdgeInsets.all(22.0),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF16171E).withValues(alpha: 0.75)
            : appTheme.surface,
        borderRadius: BorderRadius.circular(cardRadius),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.08) : appTheme.border,
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.04),
            blurRadius: isDark ? 20.0 : 14.0,
            offset: Offset(0, isDark ? 8 : 4),
          ),
        ],
      ),
      child: Row(
        children: [
          // Left Column: Next Event Alert Details
          Expanded(
            flex: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Next Critical Release',
                  style: GoogleFonts.inter(
                    fontSize: 13.0,
                    fontWeight: FontWeight.w600,
                    color: appTheme.mutedText,
                  ),
                ),
                Row(
                  children: [
                    const WaveSparkline(
                      width: 58.0,
                      height: 20.0,
                      color: Color(0xFFEF4444),
                      strokeWidth: 2.0,
                    ),
                    const SizedBox(width: 8.0),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444).withValues(alpha: isDark ? 0.15 : 0.10),
                        borderRadius: BorderRadius.circular(10.0),
                      ),
                      child: Text(
                        badgeText,
                        style: GoogleFonts.inter(
                          fontSize: 10.0,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFFDC2626),
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  headlineText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 18.0,
                    fontWeight: FontWeight.w800,
                    color: appTheme.text,
                  ),
                ),
                Text(
                  subText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 11.0,
                    fontWeight: FontWeight.w500,
                    color: appTheme.mutedText,
                  ),
                ),
              ],
            ),
          ),

          // Right Column: Geometric Emblem Anchor
          Expanded(
            flex: 4,
            child: Center(
              child: Container(
                width: 82.0,
                height: 82.0,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22.0),
                  color: isDark ? const Color(0xFF111218) : const Color(0xFFFEF2F2),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.10)
                        : const Color(0xFFFECACA),
                    width: 1.0,
                  ),
                  boxShadow: isDark
                      ? [
                          BoxShadow(
                            color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                            blurRadius: 18.0,
                          ),
                        ]
                      : null,
                ),
                child: const Center(
                  child: GeometricCloverLogo(size: 38.0, color: Color(0xFFEF4444)),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(cardRadius),
      child: isDark && !reduced
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18.0, sigmaY: 18.0),
              child: card,
            )
          : card,
    );
  }
}
