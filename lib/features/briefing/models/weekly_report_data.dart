/// Selectable period for Weekly Report view.
enum WeeklyPeriod {
  thisWeek,
  lastWeek,
}

/// Single weekday bucket (Mon through Sun) for Weekly Report chart & table.
class WeeklyDayStats {
  final String dayLabel; // 'Mon' .. 'Sun'
  final DateTime date;
  final int completedTasks;
  final int pendingTasks;
  final int signalsCount;

  const WeeklyDayStats({
    required this.dayLabel,
    required this.date,
    required this.completedTasks,
    required this.pendingTasks,
    required this.signalsCount,
  });

  int get totalTasks => completedTasks + pendingTasks;
}

/// Aggregated 7-day performance summary rendered in WeeklyReportScreen and PDF export.
class WeeklyReportSummary {
  final WeeklyPeriod period;
  final String rangeLabel;
  final List<WeeklyDayStats> days;
  final int totalCompleted;
  final int totalPending;
  final int totalSignals;
  final int meetingsCount;

  const WeeklyReportSummary({
    required this.period,
    required this.rangeLabel,
    required this.days,
    required this.totalCompleted,
    required this.totalPending,
    required this.totalSignals,
    this.meetingsCount = 0,
  });

  int get totalTasks => totalCompleted + totalPending;

  double get completionRatePercent =>
      totalTasks == 0 ? 0.0 : (totalCompleted / totalTasks) * 100.0;

  bool get isEmpty =>
      totalCompleted == 0 && totalPending == 0 && totalSignals == 0;
}

