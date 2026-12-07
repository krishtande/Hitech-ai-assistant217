import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/features/chat/state/briefing_chat_context.dart';
import 'package:hitech/features/chat/state/chat_controller.dart';

enum ActualOutcome { better, worse, neutral, pending }

/// Parses [e.utcDatetime] or [e.isoDatetime] into a UTC [DateTime].
DateTime? parseEventUtc(EconomicEventItem e) {
  final raw = (e.utcDatetime ?? e.isoDatetime).trim();
  if (raw.isEmpty) return null;
  return DateTime.tryParse(raw)?.toUtc();
}

/// Converts a UTC [DateTime] into the selected zone ('IST', 'UTC', or 'LOCAL').
DateTime convertToZone(DateTime utcDt, String timezoneMode) {
  switch (timezoneMode.toUpperCase()) {
    case 'UTC':
      return utcDt.toUtc();
    case 'LOCAL':
      return utcDt.toLocal();
    case 'IST':
    default:
      return utcDt.toUtc().add(const Duration(hours: 5, minutes: 30));
  }
}

/// Returns formatted clock string in IST (default), UTC, or Local time.
String formatEventClock(EconomicEventItem e, {String timezoneMode = 'IST'}) {
  final utcDt = parseEventUtc(e);
  if (utcDt == null) return e.time;
  final zoned = convertToZone(utcDt, timezoneMode);
  final suffix = switch (timezoneMode.toUpperCase()) {
    'UTC' => 'UTC',
    'LOCAL' => 'Local',
    _ => 'IST',
  };
  final clock = timezoneMode.toUpperCase() == 'UTC'
      ? DateFormat('HH:mm').format(zoned)
      : DateFormat('hh:mm a').format(zoned);
  return '$clock $suffix';
}

/// Returns human-readable day section header key (e.g. 'Today · Mon, 7 Dec') in active zone.
String formatEventDayHeader(
  EconomicEventItem e, {
  String timezoneMode = 'IST',
  DateTime? nowOverride,
}) {
  final utcDt = parseEventUtc(e);
  if (utcDt == null) {
    return e.date.isNotEmpty ? e.date : 'Scheduled Releases';
  }
  final zoned = convertToZone(utcDt, timezoneMode);
  final refZoned = convertToZone((nowOverride ?? DateTime.now()).toUtc(), timezoneMode);

  final eventDate = DateTime.utc(zoned.year, zoned.month, zoned.day);
  final todayDate = DateTime.utc(refZoned.year, refZoned.month, refZoned.day);
  final diff = eventDate.difference(todayDate).inDays;
  final formatted = DateFormat('EEE, d MMM').format(eventDate);

  if (diff == 0) return 'Today · $formatted';
  if (diff == 1) return 'Tomorrow · $formatted';
  if (diff == -1) return 'Yesterday · $formatted';
  return formatted;
}

/// Formats remaining countdown to [targetUtc] into crisp live clock text.
String formatCountdownLabel(
  DateTime targetUtc, {
  DateTime? nowOverride,
  String status = 'upcoming',
}) {
  if (status.toLowerCase() == 'live') return 'LIVE NOW';
  final nowUtc = (nowOverride ?? DateTime.now()).toUtc();
  final diff = targetUtc.difference(nowUtc);
  if (diff <= Duration.zero) {
    if (diff.abs() <= const Duration(minutes: 15)) return 'LIVE NOW';
    return 'RELEASED';
  }
  final days = diff.inDays;
  final hours = diff.inHours % 24;
  final mins = diff.inMinutes % 60;
  final secs = diff.inSeconds % 60;
  String two(int n) => n.toString().padLeft(2, '0');
  if (days > 0) {
    return '${days}d ${two(hours)}h ${two(mins)}m ${two(secs)}s';
  }
  return '${two(hours)}:${two(mins)}:${two(secs)}';
}

/// Formats stale cache age into e.g. 'updated 12 min ago'.
String formatStaleAgeLabel(String? fetchedAtIso, {DateTime? nowOverride}) {
  if (fetchedAtIso == null || fetchedAtIso.trim().isEmpty) {
    return 'stale data';
  }
  final fetchedUtc = DateTime.tryParse(fetchedAtIso.trim())?.toUtc();
  if (fetchedUtc == null) return 'stale data';
  final nowUtc = (nowOverride ?? DateTime.now()).toUtc();
  final mins = nowUtc.difference(fetchedUtc).inMinutes;
  if (mins <= 1) return 'updated just now';
  if (mins < 60) return 'updated $mins min ago';
  final hrs = (mins / 60).round();
  return hrs == 1 ? 'updated 1 hr ago' : 'updated $hrs hr ago';
}

/// Parses numeric macro value strings like '2.7%', '+185K', '-0.3M', '1.4B'.
double? parseMacroNumber(String? raw) {
  if (raw == null) return null;
  final clean = raw.trim();
  if (clean.isEmpty || clean == '--') return null;
  final match = RegExp(r'([+-]?\d+(?:,\d+)*(?:\.\d+)?)\s*([KMBkmb]?)').firstMatch(clean);
  if (match == null) return null;
  final numStr = match.group(1)!.replaceAll(',', '');
  final base = double.tryParse(numStr);
  if (base == null) return null;
  return switch (match.group(2)?.toUpperCase()) {
    'K' => base * 1e3,
    'M' => base * 1e6,
    'B' => base * 1e9,
    _ => base,
  };
}

/// Evaluates whether released actual outperformed or underperformed forecast/previous.
ActualOutcome evaluateActualOutcome(EconomicEventItem e) {
  final actualVal = parseMacroNumber(e.actual);
  if (actualVal == null) return ActualOutcome.pending;

  final baselineVal = parseMacroNumber(e.forecast) ?? parseMacroNumber(e.previous);
  if (baselineVal == null) return ActualOutcome.neutral;

  const eps = 1e-9;
  if ((actualVal - baselineVal).abs() <= eps) {
    return ActualOutcome.neutral;
  }

  final lowerTitle = e.title.toLowerCase();
  final lowerIsBetter = lowerTitle.contains('unemployment') ||
      lowerTitle.contains('jobless') ||
      lowerTitle.contains('claims');

  final isActualHigher = actualVal > baselineVal;
  final isBetter = lowerIsBetter ? !isActualHigher : isActualHigher;
  return isBetter ? ActualOutcome.better : ActualOutcome.worse;
}

/// Builds an honest inline 'What this means' explanation using only real event fields.
String buildWhatThisMeansText(EconomicEventItem e) {
  final custom = e.whyItMatters?.trim();
  if (custom != null && custom.isNotEmpty) return custom;

  final baseParts = <String>[
    '${e.title} (${e.currency}) is a ${e.impact}-impact macro release that typically drives volatility in ${e.affectedPairs.join(", ")}.',
  ];

  final outcome = evaluateActualOutcome(e);
  if (e.actual != '--' && outcome != ActualOutcome.pending) {
    final verdict = switch (outcome) {
      ActualOutcome.better => 'beat consensus expectations',
      ActualOutcome.worse => 'missed consensus expectations',
      ActualOutcome.neutral => 'printed inline with consensus',
      ActualOutcome.pending => '',
    };
    baseParts.add(
      'Released Actual (${e.actual}) $verdict against Forecast (${e.forecast}) and Previous (${e.previous}).',
    );
  } else {
    baseParts.add(
      'Consensus Forecast stands at ${e.forecast} vs Previous ${e.previous}. A surprise deviation upon release typically reprices ${e.currency} rate expectations.',
    );
  }

  if (e.latestReleasedValue != null && e.latestReleasedValue!.isNotEmpty) {
    baseParts.add(
      'Official FRED baseline: ${e.latestReleasedValue}${e.latestReleasedPeriod != null ? ' (${e.latestReleasedPeriod})' : ''}.',
    );
  }
  return baseParts.join(' ');
}

/// Pre-fills Chat with event context and navigates to '/chat' ("Ask HiTech").
void askHiTechAboutEvent({
  required BuildContext context,
  required WidgetRef ref,
  required EconomicEventItem event,
  String timezoneMode = 'IST',
  MarketSnapshotData? snapshot,
}) {
  final formattedTime = formatEventClock(event, timezoneMode: timezoneMode);
  final snapshotLine = (snapshot != null && snapshot.quotes.isNotEmpty)
      ? '${snapshot.mood.toUpperCase()} · ${snapshot.quotes.take(4).map((q) => '${q.symbol}: ${q.displayPrice}').join(', ')}'
      : 'Macro event consultation';

  final details = StringBuffer()
    ..write('${event.currency} · ${event.impact} Impact · ${event.date} $formattedTime')
    ..write(' | Forecast: ${event.forecast} | Previous: ${event.previous}');
  if (event.actual != '--') {
    details.write(' | Actual: ${event.actual}');
  }
  if (event.latestReleasedValue != null && event.latestReleasedValue!.isNotEmpty) {
    details.write(' | FRED Latest (${event.latestReleasedPeriod ?? ''}): ${event.latestReleasedValue}');
  }

  ref.read(activeBriefingContextProvider.notifier).state = BriefingChatContext(
    headline: event.title,
    executiveSummary: buildWhatThisMeansText(event),
    pendingTasksCount: 0,
    topPendingTasks: const [],
    activeSignals: ['${event.title} (${event.currency} ${event.impact})'],
    pinnedSignals: const [],
    marketSnapshot: snapshotLine,
    vaultStatus: 'Not attached',
    focusedSignalHeadline: event.title,
    focusedSignalSummary: details.toString(),
    attachedAt: DateTime.now(),
  );

  final prefill =
      'Explain "${event.title}" (${event.currency}, ${event.impact} impact on ${event.date} at $formattedTime — Forecast: ${event.forecast}, Previous: ${event.previous}${event.actual != '--' ? ', Actual: ${event.actual}' : ''}) and what it means for ${event.affectedPairs.take(3).join(', ')}.';

  ref.read(pendingChatDraftProvider.notifier).state = prefill;
  try {
    ref.read(chatControllerProvider.notifier).newChat();
  } catch (_) {}
  context.go('/chat');
}
