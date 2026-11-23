import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/briefing/presentation/widgets/agenda_timeline.dart';
import 'package:hitech/features/briefing/presentation/widgets/executive_summary_card.dart';
import 'package:hitech/features/briefing/presentation/widgets/intelligence_signals_section.dart';
import 'package:hitech/features/briefing/presentation/widgets/macro_markets_strip.dart';
import 'package:hitech/features/briefing/presentation/widgets/quick_actions_card.dart';
import 'package:hitech/features/briefing/state/briefing_controller.dart';
import 'package:hitech/features/briefing/state/briefing_state.dart';
import 'package:hitech/features/chat/presentation/widgets/quick_ask_dialog.dart';
import 'package:hitech/shared/widgets/floating_stats_capsule.dart';
import 'package:hitech/shared/widgets/geometric_clover_logo.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/gold_button.dart';
import 'package:hitech/shared/widgets/spline_chart_widget.dart';
import 'package:hitech/shared/widgets/wave_sparkline.dart';

/// Flagship Executive Intelligence Bento Dashboard
/// Designed with dark frosted glassmorphism, ambient backlights, and continuous curvature.
class BriefingScreen extends ConsumerWidget {
  const BriefingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(briefingControllerProvider);
    final notifier = ref.read(briefingControllerProvider.notifier);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;

    if (state.status == BriefingStatus.loading && state.digest == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 36.0,
              height: 36.0,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                valueColor: AlwaysStoppedAnimation<Color>(gold),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Synthesizing Executive Intelligence...',
              style: GoogleFonts.inter(
                fontSize: 16.0,
                fontWeight: FontWeight.w500,
                color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
              ),
            ),
          ],
        ),
      );
    }

    if (state.status == BriefingStatus.error && state.digest == null) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480.0),
          child: GlassCard(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline_rounded, color: Color(0xFFF43F5E), size: 36.0),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Synthesis Disrupted',
                  style: GoogleFonts.inter(
                    fontSize: 18.0,
                    fontWeight: FontWeight.w700,
                    color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  state.errorMessage ?? 'Unable to connect to intelligence engine.',
                  style: GoogleFonts.inter(
                    fontSize: 13.0,
                    color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.lg),
                GoldButton(
                  text: 'Retry Synthesis',
                  icon: Icons.refresh_rounded,
                  onPressed: () => notifier.refreshBriefing(),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final digest = state.digest!;

    return RefreshIndicator(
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
                // Top Header: Title & Quick Action Pills
                _buildTopHeader(context, ref, isDark),
                const SizedBox(height: 24.0),

                // Flagship Bento Grid
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 960.0;
                    if (isWide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Left Hero Card (takes 62% width)
                          Expanded(
                            flex: 62,
                            child: _buildBentoHeroCard(context, digest.dateString),
                          ),
                          const SizedBox(width: 20.0),
                          // Right Bento Cards (takes 38% width)
                          Expanded(
                            flex: 38,
                            child: Column(
                              children: [
                                _buildMarketPulseCard(isDark),
                                const SizedBox(height: 20.0),
                                _buildSovereignVaultCard(isDark),
                              ],
                            ),
                          ),
                        ],
                      );
                    } else {
                      // Stacked layout for tablet/mobile
                      return Column(
                        children: [
                          _buildBentoHeroCard(context, digest.dateString),
                          const SizedBox(height: 20.0),
                          _buildMarketPulseCard(isDark),
                          const SizedBox(height: 20.0),
                          _buildSovereignVaultCard(isDark),
                        ],
                      );
                    }
                  },
                ),
                const SizedBox(height: 24.0),

                // Bottom Spanning Bento Card: Priority Intelligence & Signals
                _buildPrioritySignalsBentoCard(context, ref, digest.signals, isDark),
                const SizedBox(height: 32.0),

                // AI Executive Synthesis Card
                ExecutiveSummaryCard(
                  summary: digest.executiveSummary,
                  takeaways: digest.keyTakeaways,
                ),
                const SizedBox(height: 28.0),

                // Macro Markets Strip
                MacroMarketsStrip(
                  markets: digest.markets,
                  onRefresh: () => notifier.refreshBriefing(),
                  isRefreshing: state.status == BriefingStatus.refreshing,
                ),
                const SizedBox(height: 28.0),

                // Strategic Agenda Timeline
                AgendaTimeline(
                  agenda: digest.agenda,
                  onToggleItem: (id) => notifier.toggleAgendaItem(id),
                ),
                const SizedBox(height: 28.0),

                // Full Intelligence Signals Filter Section
                IntelligenceSignalsSection(
                  signals: digest.signals,
                  selectedCategory: state.selectedCategory,
                  onSelectCategory: (cat) => notifier.selectCategory(cat),
                ),
                const SizedBox(height: 28.0),

                // Recommended Strategic Actions
                QuickActionsCard(actions: digest.recommendedActions),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Top Screen Header: "Executive Briefing" + Action Pills
  Widget _buildTopHeader(BuildContext context, WidgetRef ref, bool isDark) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Executive Briefing',
              style: GoogleFonts.inter(
                fontSize: 26.0,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.6,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 2.0),
            Text(
              'Autonomous Intelligence & Macro Synthesis',
              style: GoogleFonts.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w400,
                color: const Color(0xFF94A3B8),
              ),
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Search Quick Ask Button
            _headerIconButton(
              icon: Icons.search_rounded,
              tooltip: 'Quick Ask AI (Ctrl+Space)',
              onTap: () => QuickAskDialog.show(context),
            ),
            const SizedBox(width: 10.0),
            // Notification Bell with Amber Dot
            _headerIconButton(
              icon: Icons.notifications_none_rounded,
              tooltip: 'Live Signals & Alerts',
              hasBadge: true,
              onTap: () => context.go('/chat'),
            ),
            const SizedBox(width: 14.0),
            // User Avatar / Sovereign Emblem
            Container(
              width: 38.0,
              height: 38.0,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [Color(0xFFE26D34), Color(0xFFF97316)],
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.25),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFF97316).withValues(alpha: 0.35),
                    blurRadius: 10.0,
                  ),
                ],
              ),
              child: const Center(
                child: Icon(Icons.shield_outlined, color: Colors.white, size: 20.0),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _headerIconButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    bool hasBadge = false,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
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
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(icon, color: const Color(0xFF94A3B8), size: 19.0),
              if (hasBadge)
                Positioned(
                  top: 9.0,
                  right: 9.0,
                  child: Container(
                    width: 6.0,
                    height: 6.0,
                    decoration: const BoxDecoration(
                      color: Color(0xFFF97316),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // Hero Bento Card: Deep frosted glass + warm ambient glow + floating stats capsule
  Widget _buildBentoHeroCard(BuildContext context, String dateString) {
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
              // Subtle Warm Amber Ambient Glow in the background (Signature from reference image)
              Positioned(
                top: -30.0,
                right: 40.0,
                child: Container(
                  width: 280.0,
                  height: 280.0,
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
                    // Top Pill: Sovereign Intelligence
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
                        'SOVEREIGN INTELLIGENCE • $dateString',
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
                      'Command Your\nIntelligence',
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
                      constraints: const BoxConstraints(maxWidth: 420.0),
                      child: Text(
                        'Real-time autonomous intelligence synthesizing macro markets, private biometric vault, and executive agenda.',
                        style: GoogleFonts.inter(
                          fontSize: 14.0,
                          height: 1.5,
                          fontWeight: FontWeight.w400,
                          color: Colors.white.withValues(alpha: 0.65),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24.0),

                    // Crisp Solid White Pill CTA Button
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
                            'Consult Assistant',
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
                        metrics: const [
                          CapsuleMetric(
                            value: '99.8%',
                            label: 'System Pulse',
                            dotColor: Color(0xFF06B6D4), // Cyan
                          ),
                          CapsuleMetric(
                            value: '18 Live',
                            label: 'Signals',
                            dotColor: Color(0xFFEC4899), // Pink
                          ),
                          CapsuleMetric(
                            value: '\$58.4k',
                            label: 'Vault Value',
                            dotColor: Color(0xFF10B981), // Emerald
                          ),
                          CapsuleMetric(
                            value: '6',
                            label: 'Pending Tasks',
                            dotColor: Color(0xFFF97316), // Orange
                          ),
                        ],
                        tooltip: 'Open Terminal',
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

  // Bento Card 1: Real-time Market Pulse (Spline Dual-Curve Chart)
  Widget _buildMarketPulseCard(bool isDark) {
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
                            'Market Pulse right now',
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
                          Icons.lightbulb_outline_rounded,
                          color: Color(0xFFFBBF24),
                          size: 15.0,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8.0),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12.0),
                    ),
                    child: Text(
                      'Live 104.2',
                      style: GoogleFonts.inter(
                        fontSize: 11.0,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF10B981),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12.0),
              const Expanded(
                child: SplineChartWidget(
                  height: 140.0,
                  primaryColor: Color(0xFFFBBF24),
                  secondaryColor: Color(0xFF94A3B8),
                  peakValue: '59',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Bento Card 2: Sovereign Vault & Financial Velocity
  Widget _buildSovereignVaultCard(bool isDark) {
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
              // Left Column: Stats & Sparkline
              Expanded(
                flex: 6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Sovereign Vault',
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
                          color: Color(0xFF10B981),
                          strokeWidth: 2.0,
                        ),
                        const SizedBox(width: 8.0),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10.0),
                          ),
                          child: Text(
                            '▲ 6.4%',
                            style: GoogleFonts.inter(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF10B981),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '\$ ',
                          style: GoogleFonts.inter(
                            fontSize: 17.0,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF10B981),
                          ),
                        ),
                        Text(
                          '58,420',
                          style: GoogleFonts.inter(
                            fontSize: 27.0,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'Encrypted Asset Valuation',
                      style: GoogleFonts.inter(
                        fontSize: 11.0,
                        fontWeight: FontWeight.w400,
                        color: const Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ),
              ),

              // Right Column: High-tech Geometric Emblem Anchor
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
                          color: const Color(0xFF10B981).withValues(alpha: 0.15),
                          blurRadius: 18.0,
                        ),
                      ],
                    ),
                    child: const Center(
                      child: GeometricCloverLogo(size: 38.0, color: Color(0xFF10B981)),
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

  // Bento Bottom Spanning Card: Priority Signals List
  Widget _buildPrioritySignalsBentoCard(
    BuildContext context,
    WidgetRef ref,
    List<dynamic> signals,
    bool isDark,
  ) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28.0),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18.0, sigmaY: 18.0),
        child: Container(
          padding: const EdgeInsets.all(26.0),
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
              // Header Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Strategic Intelligence Signals & Priority Feed',
                    style: GoogleFonts.inter(
                      fontSize: 16.0,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 6.0),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1F202A),
                      borderRadius: BorderRadius.circular(16.0),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                        width: 1.0,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'High Impact',
                          style: GoogleFonts.inter(
                            fontSize: 12.0,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 4.0),
                        const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white, size: 16.0),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18.0),

              // Signal Rows (Styling matches bottom list in reference UI)
              _signalRowItem(
                title: 'Federal Reserve Monetary Policy & Global Liquidity',
                category: 'Macroeconomics',
                confidence: '98% Confidence',
                impact: '9.4 Impact',
                icon: Icons.account_balance_rounded,
                iconColor: const Color(0xFF06B6D4),
                sparkColor: const Color(0xFF06B6D4),
                sparkPoints: const [0.3, 0.5, 0.4, 0.7, 0.6, 0.9, 0.8],
                onTap: () => context.go('/chat'),
              ),
              const SizedBox(height: 10.0),
              _signalRowItem(
                title: 'Sovereign Biometric Vault Isolation & Key Rotation',
                category: 'Cyber Defense',
                confidence: 'Zero-Knowledge',
                impact: 'Critical Verified',
                icon: Icons.security_rounded,
                iconColor: const Color(0xFF10B981),
                sparkColor: const Color(0xFF10B981),
                sparkPoints: const [0.6, 0.65, 0.7, 0.72, 0.8, 0.85, 0.9],
                onTap: () => context.go('/vault'),
              ),
              const SizedBox(height: 10.0),
              _signalRowItem(
                title: 'Cross-Border FX Arbitrage & Institutional Flow Alert',
                category: 'Currencies',
                confidence: '94% Confidence',
                impact: '8.8 Rating',
                icon: Icons.currency_exchange_rounded,
                iconColor: const Color(0xFFFBBF24),
                sparkColor: const Color(0xFFFBBF24),
                sparkPoints: const [0.4, 0.3, 0.6, 0.5, 0.8, 0.7, 0.85],
                onTap: () => context.go('/forex-calendar'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _signalRowItem({
    required String title,
    required String category,
    required String confidence,
    required String impact,
    required IconData icon,
    required Color iconColor,
    required Color sparkColor,
    required List<double> sparkPoints,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18.0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
        decoration: BoxDecoration(
          color: const Color(0xFF1E1F29).withValues(alpha: 0.60),
          borderRadius: BorderRadius.circular(18.0),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.05),
            width: 1.0,
          ),
        ),
        child: Row(
          children: [
            // Icon Pill
            Container(
              width: 44.0,
              height: 44.0,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14.0),
                border: Border.all(
                  color: iconColor.withValues(alpha: 0.30),
                  width: 1.0,
                ),
              ),
              child: Icon(icon, color: iconColor, size: 20.0),
            ),
            const SizedBox(width: 14.0),

            // Title & Category Subtitle
            Expanded(
              flex: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 3.0),
                  Text(
                    category,
                    style: GoogleFonts.inter(
                      fontSize: 11.0,
                      fontWeight: FontWeight.w400,
                      color: const Color(0xFF94A3B8),
                    ),
                  ),
                ],
              ),
            ),

            // Impact Pill
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(12.0),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6.0,
                    height: 6.0,
                    decoration: BoxDecoration(
                      color: sparkColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6.0),
                  Text(
                    impact,
                    style: GoogleFonts.inter(
                      fontSize: 11.0,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16.0),

            // Confidence / Time
            Text(
              confidence,
              style: GoogleFonts.inter(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF94A3B8),
              ),
            ),
            const SizedBox(width: 20.0),

            // Mini Sparkline
            WaveSparkline(
              width: 54.0,
              height: 18.0,
              color: sparkColor,
              strokeWidth: 1.8,
              customPoints: sparkPoints,
            ),
            const SizedBox(width: 14.0),

            // Options Action Menu Icon
            Icon(
              Icons.more_horiz_rounded,
              color: Colors.white.withValues(alpha: 0.40),
              size: 20.0,
            ),
          ],
        ),
      ),
    );
  }
}
