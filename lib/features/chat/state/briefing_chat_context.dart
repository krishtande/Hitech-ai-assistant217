import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Snapshot of Executive Briefing context handed off to ChatScreen when
/// user taps "Consult Assistant" or "Ask AI" from a Signal.
class BriefingChatContext {
  final String headline;
  final String executiveSummary;
  final int pendingTasksCount;
  final List<String> topPendingTasks;
  final List<String> activeSignals;
  final List<String> pinnedSignals;
  final String marketSnapshot;
  final String vaultStatus;
  final String? focusedSignalHeadline;
  final String? focusedSignalSummary;
  final DateTime attachedAt;

  const BriefingChatContext({
    required this.headline,
    required this.executiveSummary,
    required this.pendingTasksCount,
    required this.topPendingTasks,
    required this.activeSignals,
    required this.pinnedSignals,
    required this.marketSnapshot,
    required this.vaultStatus,
    this.focusedSignalHeadline,
    this.focusedSignalSummary,
    required this.attachedAt,
  });

  String toAugmentedPrompt(String userPrompt) {
    final buffer = StringBuffer()
      ..writeln('[EXECUTIVE BRIEFING CONTEXT ATTACHED]')
      ..writeln('Date Snapshot: ${attachedAt.toLocal()}')
      ..writeln('Executive Summary: $executiveSummary')
      ..writeln('Market Snapshot: $marketSnapshot')
      ..writeln('Vault Status: $vaultStatus')
      ..writeln('Pending Tasks ($pendingTasksCount): ${topPendingTasks.isEmpty ? "None pending" : topPendingTasks.join(" | ")}')
      ..writeln('Live Signals: ${activeSignals.isEmpty ? "None" : activeSignals.join(" | ")}');

    if (pinnedSignals.isNotEmpty) {
      buffer.writeln('Pinned Signals: ${pinnedSignals.join(" | ")}');
    }
    if (focusedSignalHeadline != null && focusedSignalHeadline!.isNotEmpty) {
      buffer.writeln('Focused Signal: $focusedSignalHeadline — ${focusedSignalSummary ?? ""}');
    }
    buffer
      ..writeln('[END BRIEFING CONTEXT]')
      ..writeln()
      ..write(userPrompt.trim());
    return buffer.toString();
  }
}

final activeBriefingContextProvider = StateProvider<BriefingChatContext?>((ref) => null);

/// Optional pre-filled input box text when navigating from an event ("Ask HiTech").
final pendingChatDraftProvider = StateProvider<String?>((ref) => null);

