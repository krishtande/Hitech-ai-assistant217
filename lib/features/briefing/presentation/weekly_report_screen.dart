import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:hitech/core/constants/motion_helper.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/briefing/models/weekly_report_data.dart';
import 'package:hitech/features/briefing/presentation/widgets/briefing_export_sheet.dart';
import 'package:hitech/features/briefing/state/weekly_report_controller.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/staggered_entrance.dart';

/// Dedicated Weekly Intelligence Report view showing last 7 days (Mon-Sun):
/// Completed vs Pending tasks, live signals count, interactive `fl_chart` bar trend,
/// This Week / Last Week toggle, and branded PDF export.
class WeeklyReportScreen extends ConsumerWidget {
  const WeeklyReportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appTheme = context.appTheme;
    final state = ref.watch(weeklyReportControllerProvider);
    final notifier = ref.read(weeklyReportControllerProvider.notifier);
    final summary = state.summary;
    final reduced = MotionHelper.isReduced(context, ref);

    final primaryBtnText = appTheme.primary.computeLuminance() > 0.45
        ? const Color(0xFF0A0A0C)
        : Colors.white;
    final compact = MediaQuery.of(context).size.width < 680;
    final horizontalPad = compact ? 14.0 : 28.0;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(horizontalPad, 20.0, horizontalPad, 40.0),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1240.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(
                    context,
                    appTheme,
                    state,
                    notifier,
                    summary,
                    primaryBtnText,
                  ),
                  const SizedBox(height: 18.0),
                  if (state.errorMessage != null) ...[
                    _buildErrorBanner(appTheme, state.errorMessage!, notifier),
                    const SizedBox(height: 16.0),
                  ],
                  if (state.isLoading || summary == null)
                    _buildLoadingCard(appTheme)
                  else if (summary.isEmpty)
                    _buildEmptyStateCard(appTheme, state.selectedPeriod, notifier)
                  else ...[
                    StaggeredEntrance(
                      index: 0,
                      child: _buildKpiRow(appTheme, summary),
                    ),
                    const SizedBox(height: 16.0),
                    StaggeredEntrance(
                      index: 1,
                      child: _buildChartCard(appTheme, summary, reduced),
                    ),
                    const SizedBox(height: 16.0),
                    StaggeredEntrance(
                      index: 2,
                      child: _buildDailyBreakdownCard(appTheme, summary),
                    ),
                  ],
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
    AppThemeExtension appTheme,
    WeeklyReportState state,
    WeeklyReportController notifier,
    WeeklyReportSummary? summary,
    Color primaryBtnText,
  ) {
    return Wrap(
      spacing: 12.0,
      runSpacing: 12.0,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Back to Executive Briefing',
              onPressed: () {
                if (GoRouter.maybeOf(context) != null) {
                  context.go('/briefing');
                } else {
                  Navigator.of(context).maybePop();
                }
              },
              style: IconButton.styleFrom(
                backgroundColor: appTheme.surfaceHigh,
                side: BorderSide(color: appTheme.border),
              ),
              icon: Icon(Icons.arrow_back_rounded, color: appTheme.text, size: 20.0),
            ),
            const SizedBox(width: 12.0),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Weekly Report',
                  style: GoogleFonts.playfairDisplay(
                    color: appTheme.text,
                    fontSize: 24.0,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  summary?.rangeLabel ?? 'Last 7 Days Telemetry',
                  style: GoogleFonts.inter(
                    color: appTheme.mutedText,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ],
        ),
        Wrap(
          spacing: 10.0,
          runSpacing: 8.0,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _buildWeekSelector(appTheme, state.selectedPeriod, notifier, primaryBtnText),
            IconButton(
              tooltip: 'Refresh Report',
              onPressed: state.isLoading ? null : () => notifier.refreshReport(),
              style: IconButton.styleFrom(
                backgroundColor: appTheme.surfaceHigh,
                side: BorderSide(color: appTheme.border),
              ),
              icon: Icon(Icons.refresh_rounded, color: appTheme.mutedText, size: 19.0),
            ),
            ElevatedButton.icon(
              onPressed: summary == null
                  ? null
                  : () => BriefingExportSheet.showWeekly(context, summary: summary),
              icon: const Icon(Icons.picture_as_pdf_rounded, size: 17.0),
              label: const Text('Export PDF'),
              style: ElevatedButton.styleFrom(
                backgroundColor: appTheme.primary,
                foregroundColor: primaryBtnText,
                padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 11.0),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11.0)),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildWeekSelector(
    AppThemeExtension appTheme,
    WeeklyPeriod selected,
    WeeklyReportController notifier,
    Color primaryBtnText,
  ) {
    return Container(
      padding: const EdgeInsets.all(4.0),
      decoration: BoxDecoration(
        color: appTheme.surfaceHigh,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: appTheme.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _periodTab(
            label: 'Is Hafta (This Week)',
            isActive: selected == WeeklyPeriod.thisWeek,
            appTheme: appTheme,
            activeFg: primaryBtnText,
            onTap: () => notifier.selectPeriod(WeeklyPeriod.thisWeek),
          ),
          const SizedBox(width: 4.0),
          _periodTab(
            label: 'Pichla Hafta (Last Week)',
            isActive: selected == WeeklyPeriod.lastWeek,
            appTheme: appTheme,
            activeFg: primaryBtnText,
            onTap: () => notifier.selectPeriod(WeeklyPeriod.lastWeek),
          ),
        ],
      ),
    );
  }

  Widget _periodTab({
    required String label,
    required bool isActive,
    required AppThemeExtension appTheme,
    required Color activeFg,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9.0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 7.0),
        decoration: BoxDecoration(
          color: isActive ? appTheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(9.0),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            color: isActive ? activeFg : appTheme.mutedText,
            fontSize: 12.0,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildKpiRow(AppThemeExtension appTheme, WeeklyReportSummary summary) {
    final cards = [
      _KpiData(
        label: 'Completed Tasks',
        value: '${summary.totalCompleted}',
        icon: Icons.task_alt_rounded,
        accent: appTheme.success,
      ),
      _KpiData(
        label: 'Pending Tasks',
        value: '${summary.totalPending}',
        icon: Icons.pending_actions_rounded,
        accent: appTheme.warning,
      ),
      _KpiData(
        label: 'Completion Rate',
        value: '${summary.completionRatePercent.round()}%',
        icon: Icons.trending_up_rounded,
        accent: appTheme.primary,
      ),
      _KpiData(
        label: 'Total Signals',
        value: '${summary.totalSignals}',
        icon: Icons.radar_rounded,
        accent: appTheme.secondary,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 820 ? 4 : (constraints.maxWidth >= 460 ? 2 : 1);
        final itemWidth = (constraints.maxWidth - (12.0 * (columns - 1))) / columns;
        return Wrap(
          spacing: 12.0,
          runSpacing: 12.0,
          children: cards.map((card) {
            return SizedBox(
              width: itemWidth,
              child: GlassCard(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    Container(
                      width: 40.0,
                      height: 40.0,
                      decoration: BoxDecoration(
                        color: card.accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(11.0),
                        border: Border.all(color: card.accent.withValues(alpha: 0.32)),
                      ),
                      child: Icon(card.icon, color: card.accent, size: 20.0),
                    ),
                    const SizedBox(width: 12.0),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            card.label,
                            style: GoogleFonts.inter(
                              color: appTheme.mutedText,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 3.0),
                          Text(
                            card.value,
                            style: GoogleFonts.inter(
                              color: appTheme.text,
                              fontSize: 22.0,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildChartCard(
    AppThemeExtension appTheme,
    WeeklyReportSummary summary,
    bool reduced,
  ) {
    final maxRaw = summary.days.fold<int>(
      1,
      (prev, d) => math.max(
        prev,
        math.max(d.completedTasks, math.max(d.pendingTasks, d.signalsCount)),
      ),
    );
    final maxY = ((maxRaw + 2) / 2).ceil() * 2.0;

    return GlassCard(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 16.0,
            runSpacing: 10.0,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Weekly Productivity & Signal Trend',
                    style: GoogleFonts.playfairDisplay(
                      color: appTheme.text,
                      fontSize: 18.0,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2.0),
                  Text(
                    'Mon-Sun comparison across Completed, Pending, and Intelligence Signals',
                    style: GoogleFonts.inter(
                      color: appTheme.mutedText,
                      fontSize: 12.0,
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 14.0,
                runSpacing: 6.0,
                children: [
                  _legendDot(appTheme, 'Completed', appTheme.success),
                  _legendDot(appTheme, 'Pending', appTheme.warning),
                  _legendDot(appTheme, 'Signals', appTheme.primary),
                ],
              ),
            ],
          ),
          const SizedBox(height: 22.0),
          SizedBox(
            height: 260.0,
            child: RepaintBoundary(
              child: TweenAnimationBuilder<double>(
                key: ValueKey('weekly-chart-${summary.period.name}-$reduced'),
                tween: Tween<double>(begin: reduced ? 1.0 : 0.0, end: 1.0),
                duration: MotionHelper.duration(reduced, const Duration(milliseconds: 580)),
                curve: MotionHelper.curve(reduced, Curves.easeOutCubic),
                builder: (context, animVal, _) {
                  return BarChart(
                    duration: MotionHelper.duration(reduced, const Duration(milliseconds: 420)),
                    curve: MotionHelper.curve(reduced),
                    BarChartData(
                maxY: maxY,
                minY: 0,
                alignment: BarChartAlignment.spaceAround,
                groupsSpace: 16.0,
                barTouchData: BarTouchData(
                  enabled: true,
                  handleBuiltInTouches: true,
                  touchTooltipData: BarTouchTooltipData(
                    tooltipBorderRadius: BorderRadius.circular(10.0),
                    tooltipPadding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 8.0),
                    maxContentWidth: 180.0,
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    getTooltipColor: (_) => appTheme.surfaceHigh,
                    tooltipBorder: BorderSide(color: appTheme.border),
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      if (groupIndex < 0 || groupIndex >= summary.days.length) {
                        return null;
                      }
                      final d = summary.days[groupIndex];
                      final dateLabel = DateFormat('d MMM').format(d.date);
                      return BarTooltipItem(
                        '${d.dayLabel} ($dateLabel)\n'
                        'Completed: ${d.completedTasks} | Pending: ${d.pendingTasks}\n'
                        'Signals: ${d.signalsCount}',
                        GoogleFonts.inter(
                          color: appTheme.text,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                        ),
                      );
                    },
                  ),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: math.max(1.0, (maxY / 4).ceilToDouble()),
                  getDrawingHorizontalLine: (value) => FlLine(
                    color: appTheme.border.withValues(alpha: 0.45),
                    strokeWidth: 1.0,
                  ),
                ),
                borderData: FlBorderData(
                  show: true,
                  border: Border(
                    bottom: BorderSide(color: appTheme.border),
                    left: BorderSide(color: appTheme.border),
                    top: BorderSide.none,
                    right: BorderSide.none,
                  ),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 32.0,
                      interval: math.max(1.0, (maxY / 4).ceilToDouble()),
                      getTitlesWidget: (value, meta) {
                        if (value % 1 != 0) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(right: 6.0),
                          child: Text(
                            '${value.toInt()}',
                            style: GoogleFonts.inter(
                              color: appTheme.mutedText,
                              fontSize: 11.0,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28.0,
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt();
                        if (idx < 0 || idx >= summary.days.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 8.0),
                          child: Text(
                            summary.days[idx].dayLabel,
                            style: GoogleFonts.inter(
                              color: appTheme.text,
                              fontSize: 12.0,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: List.generate(summary.days.length, (idx) {
                  final d = summary.days[idx];
                  return BarChartGroupData(
                    x: idx,
                    barsSpace: 4.0,
                    barRods: [
                      BarChartRodData(
                        toY: d.completedTasks.toDouble() * animVal,
                        width: 8.0,
                        color: appTheme.success,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(4.0)),
                      ),
                      BarChartRodData(
                        toY: d.pendingTasks.toDouble() * animVal,
                        width: 8.0,
                        color: appTheme.warning,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(4.0)),
                      ),
                      BarChartRodData(
                        toY: d.signalsCount.toDouble() * animVal,
                        width: 8.0,
                        color: appTheme.primary,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(4.0)),
                      ),
                    ],
                  );
                }),
              ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _legendDot(AppThemeExtension appTheme, String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10.0,
          height: 10.0,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3.0),
          ),
        ),
        const SizedBox(width: 6.0),
        Text(
          label,
          style: GoogleFonts.inter(
            color: appTheme.mutedText,
            fontSize: 12.0,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildDailyBreakdownCard(AppThemeExtension appTheme, WeeklyReportSummary summary) {
    return GlassCard(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Daily Breakdown',
            style: GoogleFonts.playfairDisplay(
              color: appTheme.text,
              fontSize: 17.0,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12.0),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: summary.days.length,
            separatorBuilder: (_, __) => Divider(height: 14.0, color: appTheme.border.withValues(alpha: 0.45)),
            itemBuilder: (context, idx) {
              final d = summary.days[idx];
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 96.0,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          d.dayLabel,
                          style: GoogleFonts.inter(
                            color: appTheme.text,
                            fontSize: 13.0,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          DateFormat('d MMM').format(d.date),
                          style: GoogleFonts.inter(
                            color: appTheme.mutedText,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8.0),
                  Expanded(
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 6.0,
                      runSpacing: 6.0,
                      children: [
                        _statPill('${d.completedTasks} Done', appTheme.success),
                        _statPill('${d.pendingTasks} Pending', appTheme.warning),
                        _statPill('${d.signalsCount} Signals', appTheme.primary),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _statPill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(8.0),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        text,
        style: GoogleFonts.inter(
          color: color,
          fontSize: 11.0,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildLoadingCard(AppThemeExtension appTheme) {
    return GlassCard(
      padding: const EdgeInsets.all(36.0),
      child: Center(
        child: Column(
          children: [
            CircularProgressIndicator(strokeWidth: 2.5, color: appTheme.primary),
            const SizedBox(height: 14.0),
            Text(
              'Compiling 7-day Weekly Report...',
              style: GoogleFonts.inter(color: appTheme.text, fontSize: 14.0, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyStateCard(
    AppThemeExtension appTheme,
    WeeklyPeriod period,
    WeeklyReportController notifier,
  ) {
    return GlassCard(
      padding: const EdgeInsets.all(32.0),
      child: Center(
        child: Column(
          children: [
            Icon(Icons.bar_chart_rounded, color: appTheme.mutedText, size: 38.0),
            const SizedBox(height: 12.0),
            Text(
              period == WeeklyPeriod.thisWeek
                  ? 'Is hafte koi activity record nahi hui'
                  : 'Pichle hafte koi activity record nahi hui',
              style: GoogleFonts.inter(
                color: appTheme.text,
                fontSize: 15.0,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6.0),
            Text(
              'Briefing tasks complete karne ya signals load hone par yahan weekly chart dikhega.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(color: appTheme.mutedText, fontSize: 12.5),
            ),
            const SizedBox(height: 16.0),
            OutlinedButton.icon(
              onPressed: () => notifier.refreshReport(),
              icon: const Icon(Icons.refresh_rounded, size: 16.0),
              label: const Text('Refresh Telemetry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorBanner(
    AppThemeExtension appTheme,
    String error,
    WeeklyReportController notifier,
  ) {
    return Container(
      padding: const EdgeInsets.all(14.0),
      decoration: BoxDecoration(
        color: appTheme.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14.0),
        border: Border.all(color: appTheme.error.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: appTheme.error),
          const SizedBox(width: 10.0),
          Expanded(
            child: Text(
              error,
              style: GoogleFonts.inter(color: appTheme.text, fontSize: 12.5),
            ),
          ),
          TextButton(
            onPressed: () => notifier.refreshReport(),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class _KpiData {
  final String label;
  final String value;
  final IconData icon;
  final Color accent;

  const _KpiData({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
  });
}
