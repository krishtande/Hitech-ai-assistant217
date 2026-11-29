import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/motion_helper.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/briefing/presentation/widgets/forex_market_calendar_card.dart';
import 'package:hitech/features/briefing/state/briefing_controller.dart';
import 'package:hitech/features/briefing/state/briefing_state.dart';
import 'package:hitech/shared/widgets/floating_stats_capsule.dart';
import 'package:hitech/shared/widgets/geometric_clover_logo.dart';
import 'package:hitech/shared/widgets/spline_chart_widget.dart';
import 'package:hitech/shared/widgets/wave_sparkline.dart';

/// Flagship Luxury Bento Forex & Economic Calendar Screen
/// Matches the dark frosted glassmorphism, ambient backlights, and continuous 28px curvature.
class ForexCalendarScreen extends ConsumerWidget {
  const ForexCalendarScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(briefingControllerProvider);
    final notifier = ref.read(briefingControllerProvider.notifier);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;

    if (state.status == BriefingStatus.loading && state.digest == null) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: Center(
          child: CircularProgressIndicator(color: gold),
        ),
      );
    }

    final digest = state.digest;
    final reduced = MotionHelper.isReduced(context, ref);
    final events = digest?.economicEvents ?? const [];
    final highImpactCount = events.where((e) => e.impact == 'High' || e.category == 'FOMC').length;
    final centralBankCount = events.where((e) => e.category == 'CENTRAL BANK' || e.category == 'FOMC').length;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RefreshIndicator(
        onRefresh: () => notifier.refreshBriefing(),
        color: gold,
        backgroundColor: isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurfaceElevated,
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
                  _buildTopHeader(context, notifier, isDark),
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
                              child: _buildForexHeroCard(context, events.length, highImpactCount, centralBankCount),
                            ),
                            const SizedBox(width: 20.0),
                            // Right Bento Cards (38% width)
                            Expanded(
                              flex: 38,
                              child: Column(
                                children: [
                                  _buildCurrencyStrengthCard(isDark),
                                  const SizedBox(height: 20.0),
                                  _buildNextReleaseAlertCard(isDark),
                                ],
                              ),
                            ),
                          ],
                        );
                      } else {
                        // Stacked layout for tablet / mobile
                        return Column(
                          children: [
                            _buildForexHeroCard(context, events.length, highImpactCount, centralBankCount),
                            const SizedBox(height: 20.0),
                            _buildCurrencyStrengthCard(isDark),
                            const SizedBox(height: 20.0),
                            _buildNextReleaseAlertCard(isDark),
                          ],
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 28.0),

                  // Interactive Economic Calendar Bento Section
                  ClipRRect(
                    borderRadius: BorderRadius.circular(28.0),
                    child: reduced
                        ? Container(
                            padding: const EdgeInsets.all(24.0),
                            decoration: BoxDecoration(
                              color: const Color(0xFF16171E).withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(28.0),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.08),
                                width: 1.0,
                              ),
                            ),
                            child: ForexMarketCalendarCard(
                              events: events,
                            ),
                          )
                        : BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 18.0, sigmaY: 18.0),
                            child: Container(
                              padding: const EdgeInsets.all(24.0),
                              decoration: BoxDecoration(
                                color: const Color(0xFF16171E).withValues(alpha: 0.75),
                                borderRadius: BorderRadius.circular(28.0),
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
                              ),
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
  Widget _buildTopHeader(BuildContext context, BriefingController notifier, bool isDark) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            InkWell(
              onTap: () => context.go('/briefing'),
              borderRadius: BorderRadius.circular(16.0),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 8.0),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1B24).withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(16.0),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.09),
                    width: 1.0,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.arrow_back_rounded, size: 16.0, color: Color(0xFFF97316)),
                    const SizedBox(width: 8.0),
                    Text(
                      'Executive Briefing',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 16.0),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Forex Market Sentinel',
                  style: GoogleFonts.inter(
                    fontSize: 24.0,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                    color: Colors.white,
                  ),
                ),
                Text(
                  'Institutional Economic Releases & Rate Decisions',
                  style: GoogleFonts.inter(
                    fontSize: 12.0,
                    fontWeight: FontWeight.w400,
                    color: const Color(0xFF94A3B8),
                  ),
                ),
              ],
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Live Status Pill
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16.0),
                border: Border.all(
                  color: const Color(0xFF10B981).withValues(alpha: 0.25),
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
                      color: Color(0xFF10B981),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6.0),
                  Text(
                    'LIVE FEED • T+0',
                    style: GoogleFonts.inter(
                      fontSize: 11.0,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF10B981),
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
                borderRadius: BorderRadius.circular(14.0),
                child: Container(
                  width: 38.0,
                  height: 38.0,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1B1A22).withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(14.0),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                      width: 1.0,
                    ),
                  ),
                  child: const Icon(
                    Icons.refresh_rounded,
                    color: Color(0xFF94A3B8),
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

  // Hero Bento Card: Deep frosted glass + warm ambient glow + floating stats capsule
  Widget _buildForexHeroCard(
    BuildContext context,
    int totalEvents,
    int highImpactCount,
    int centralBankCount,
  ) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28.0),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20.0, sigmaY: 20.0),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF16171E).withValues(alpha: 0.75),
            borderRadius: BorderRadius.circular(28.0),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.09),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.40),
                blurRadius: 30.0,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Stack(
            children: [
              // Subtle Warm Amber Ambient Glow in the background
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
                padding: const EdgeInsets.all(32.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top Pill
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 5.0),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(20.0),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.12),
                          width: 1.0,
                        ),
                      ),
                      child: Text(
                        'GLOBAL MACRO SENTINEL • G10 & ASIA-PACIFIC',
                        style: GoogleFonts.inter(
                          fontSize: 11.0,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.8,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    ),
                    const SizedBox(height: 22.0),

                    // Big Bold Headline
                    Text(
                      'Global Currency &\nMacro Volatility',
                      style: GoogleFonts.inter(
                        fontSize: 38.0,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                        letterSpacing: -1.0,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 14.0),

                    // Description text
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440.0),
                      child: Text(
                        'Live tracking of institutional releases, central bank interest rate decisions (FOMC, ECB, BOJ, RBI), inflation metrics, and liquidity shifts.',
                        style: GoogleFonts.inter(
                          fontSize: 14.0,
                          height: 1.5,
                          fontWeight: FontWeight.w400,
                          color: Colors.white.withValues(alpha: 0.65),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24.0),

                    // Solid Crisp White Pill CTA Button
                    MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: () => context.go('/chat'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 13.0),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(999.0),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.white.withValues(alpha: 0.20),
                                blurRadius: 16.0,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Text(
                            'Analyze Currency Shifts with AI',
                            style: GoogleFonts.inter(
                              fontSize: 14.0,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.2,
                              color: const Color(0xFF0F0E13),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 36.0),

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
                            dotColor: Color(0xFFFBBF24), // Yellow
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
        ),
      ),
    );
  }

  // Bento Card 1: Currency Strength & Volatility Pulse (Spline Dual-Curve Chart)
  Widget _buildCurrencyStrengthCard(bool isDark) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28.0),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18.0, sigmaY: 18.0),
        child: Container(
          height: 220.0,
          padding: const EdgeInsets.all(22.0),
          decoration: BoxDecoration(
            color: const Color(0xFF16171E).withValues(alpha: 0.75),
            borderRadius: BorderRadius.circular(28.0),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.30),
                blurRadius: 20.0,
                offset: const Offset(0, 8),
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
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6.0),
                        const Icon(
                          Icons.show_chart_rounded,
                          color: Color(0xFFFBBF24),
                          size: 16.0,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8.0),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFBBF24).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12.0),
                    ),
                    child: Text(
                      'DXY 104.2 ▲',
                      style: GoogleFonts.inter(
                        fontSize: 11.0,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFFFBBF24),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12.0),
              const Expanded(
                child: SplineChartWidget(
                  height: 140.0,
                  primaryColor: Color(0xFFFBBF24), // USD Gold curve
                  secondaryColor: Color(0xFF06B6D4), // Counter Cyan curve
                  peakValue: '104.2',
                  yLabels: ['106', '104', '102', '100'],
                  xLabels: ['08:00', '12:00', '16:00', '20:00', 'Now'],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Bento Card 2: Upcoming High-Impact Release Alert
  Widget _buildNextReleaseAlertCard(bool isDark) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28.0),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18.0, sigmaY: 18.0),
        child: Container(
          height: 190.0,
          padding: const EdgeInsets.all(22.0),
          decoration: BoxDecoration(
            color: const Color(0xFF16171E).withValues(alpha: 0.75),
            borderRadius: BorderRadius.circular(28.0),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.30),
                blurRadius: 20.0,
                offset: const Offset(0, 8),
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
                        color: const Color(0xFF94A3B8),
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
                            color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10.0),
                          ),
                          child: Text(
                            '🔴 3★ VOLATILE',
                            style: GoogleFonts.inter(
                              fontSize: 10.0,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFFEF4444),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'FOMC Rate Decision',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 18.0,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      '14:00 EST • 11:30 PM IST (Fcst: 4.75%)',
                      style: GoogleFonts.inter(
                        fontSize: 11.0,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF94A3B8),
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
                      color: const Color(0xFF111218),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.10),
                        width: 1.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                          blurRadius: 18.0,
                        ),
                      ],
                    ),
                    child: const Center(
                      child: GeometricCloverLogo(size: 38.0, color: Color(0xFFEF4444)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
