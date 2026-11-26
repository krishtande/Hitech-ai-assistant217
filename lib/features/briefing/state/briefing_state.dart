import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/features/briefing/models/briefing_interactive_models.dart';

enum BriefingStatus { loading, ready, refreshing, error }

class BriefingState {
  final BriefingStatus status;
  final BriefingDigest? digest;
  final bool isAudioPlaying;
  final double audioRate;
  final bool isManualRefreshing;
  final String selectedCategory; // 'All' or specific category
  final String selectedImpact; // 'All' | 'High' | 'Medium' | 'Low'
  final String signalSearchQuery;
  final bool showPinnedOnly;
  final Set<String> pinnedSignalIds;
  final List<ExecutiveTask> tasks;
  final List<BriefingWidgetConfig> widgetConfigs;
  final String? errorMessage;

  const BriefingState({
    this.status = BriefingStatus.loading,
    this.digest,
    this.isAudioPlaying = false,
    this.audioRate = 1.0,
    this.isManualRefreshing = false,
    this.selectedCategory = 'All',
    this.selectedImpact = 'All',
    this.signalSearchQuery = '',
    this.showPinnedOnly = false,
    this.pinnedSignalIds = const {},
    this.tasks = const [],
    this.widgetConfigs = const [],
    this.errorMessage,
  });

  int get pendingTasksCount => tasks.where((t) => !t.isCompleted).length;
  int get completedTasksCount => tasks.where((t) => t.isCompleted).length;

  List<IntelligenceSignal> get filteredSignals {
    final all = digest?.signals ?? const <IntelligenceSignal>[];
    final q = signalSearchQuery.trim().toLowerCase();

    return all.where((sig) {
      if (selectedCategory != 'All' && sig.category != selectedCategory) {
        return false;
      }
      if (selectedImpact != 'All' &&
          sig.impactLevel.toLowerCase() != selectedImpact.toLowerCase()) {
        return false;
      }
      if (showPinnedOnly && !pinnedSignalIds.contains(sig.id)) {
        return false;
      }
      if (q.isNotEmpty) {
        final haystack =
            '${sig.headline} ${sig.summary} ${sig.category} ${sig.source} ${sig.impact}'
                .toLowerCase();
        if (!haystack.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  BriefingState copyWith({
    BriefingStatus? status,
    BriefingDigest? digest,
    bool? isAudioPlaying,
    double? audioRate,
    bool? isManualRefreshing,
    String? selectedCategory,
    String? selectedImpact,
    String? signalSearchQuery,
    bool? showPinnedOnly,
    Set<String>? pinnedSignalIds,
    List<ExecutiveTask>? tasks,
    List<BriefingWidgetConfig>? widgetConfigs,
    String? errorMessage,
  }) {
    return BriefingState(
      status: status ?? this.status,
      digest: digest ?? this.digest,
      isAudioPlaying: isAudioPlaying ?? this.isAudioPlaying,
      audioRate: audioRate ?? this.audioRate,
      isManualRefreshing: isManualRefreshing ?? this.isManualRefreshing,
      selectedCategory: selectedCategory ?? this.selectedCategory,
      selectedImpact: selectedImpact ?? this.selectedImpact,
      signalSearchQuery: signalSearchQuery ?? this.signalSearchQuery,
      showPinnedOnly: showPinnedOnly ?? this.showPinnedOnly,
      pinnedSignalIds: pinnedSignalIds ?? this.pinnedSignalIds,
      tasks: tasks ?? this.tasks,
      widgetConfigs: widgetConfigs ?? this.widgetConfigs,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}
