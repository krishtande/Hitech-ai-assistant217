import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/core/network/connectivity_controller.dart';
import 'package:hitech/core/utils/greeting_helper.dart';
import 'package:hitech/features/briefing/data/briefing_local_cache.dart';
import 'package:hitech/features/briefing/data/briefing_repository.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/features/briefing/models/briefing_interactive_models.dart';
import 'package:hitech/features/briefing/services/briefing_speech_service.dart';
import 'package:hitech/features/briefing/services/calendar_notification_scheduler.dart';
import 'package:hitech/features/briefing/state/briefing_state.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';

const String _kTasksPrefsKey = 'hitech_executive_tasks_v1';
const String _kPinnedSignalsPrefsKey = 'hitech_pinned_signals_v1';
const String _kWidgetConfigsPrefsKey = 'hitech_briefing_widgets_v1';
const String _kCalendarAlertsPrefsKey = 'hitech_calendar_alerts_enabled_v1';

final briefingRepositoryProvider = Provider<BriefingRepository>((ref) {
  final backendUrl = ref.watch(
    settingsControllerProvider.select((s) => s.backendUrl),
  );
  return BriefingRepository(backendUrl: backendUrl);
});

final briefingControllerProvider =
    StateNotifierProvider<BriefingController, BriefingState>((ref) {
  final repo = ref.watch(briefingRepositoryProvider);
  final controller = BriefingController(repo, ref: ref);

  ref.listen<ConnectivityState>(connectivityProvider, (prev, next) {
    if ((prev?.isOffline ?? false) && next.isOnline) {
      controller.refreshBriefing();
    }
  });

  return controller;
});

class BriefingController extends StateNotifier<BriefingState> {
  final BriefingRepository _repo;
  final BriefingSpeechEngine _speechEngine;
  final Ref? _ref;
  Timer? _refreshTimer;
  String? _lastSpeechScript;
  bool _hasMutatedTasks = false;
  bool _hasMutatedPins = false;
  bool _hasMutatedWidgets = false;
  bool _hasLiveDigest = false;
  bool _hasLiveSignals = false;

  static List<ExecutiveTask> _defaultTasks() {
    final now = DateTime.now();
    return [
      ExecutiveTask(
        id: 'task-1',
        title: 'Demo: Review morning market snapshot & calendar',
        priority: 'High',
        dueTime: '09:00 AM',
        isCompleted: false,
        createdAt: now,
      ),
      ExecutiveTask(
        id: 'task-2',
        title: 'Demo: Try uploading a PDF in Documents for cited Q&A',
        priority: 'Medium',
        dueTime: '11:30 AM',
        isCompleted: false,
        createdAt: now,
      ),
      ExecutiveTask(
        id: 'task-3',
        title: 'Demo: Check AI key status in Settings',
        priority: 'Low',
        dueTime: '04:00 PM',
        isCompleted: false,
        createdAt: now,
      ),
    ];
  }

  String _resolveUserName() {
    if (_ref == null) return '';
    try {
      return _ref.read(settingsControllerProvider).userName;
    } catch (_) {
      return '';
    }
  }

  BriefingController(
    this._repo, {
    BriefingSpeechEngine? speechEngine,
    Ref? ref,
  })  : _speechEngine = speechEngine ?? BriefingSpeechEngine(),
        _ref = ref,
        super(
          BriefingState(
            tasks: _defaultTasks(),
            widgetConfigs: BriefingWidgetConfig.defaultLayout(),
          ),
        ) {
    loadBriefing();
    _loadPersistedPreferences();
  }

  Future<void> _loadPersistedPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // 0. Restore cached last BriefingDigest & Signals immediately for offline resilience
      final cachedDigest = await BriefingLocalCache.loadDigest();
      final cachedSignals = await BriefingLocalCache.loadSignals();
      if (!_hasLiveDigest && mounted) {
        final effectiveDigest = cachedDigest ?? state.digest;
        if (effectiveDigest != null &&
            cachedSignals != null &&
            cachedSignals.isNotEmpty &&
            !_hasLiveSignals) {
          final merged = BriefingDigest(
            greeting: GreetingHelper.greetingFor(userName: _resolveUserName()),
            dateString: effectiveDigest.dateString,
            executiveSummary: effectiveDigest.executiveSummary,
            keyTakeaways: effectiveDigest.keyTakeaways,
            markets: effectiveDigest.markets,
            agenda: effectiveDigest.agenda,
            signals: cachedSignals,
            recommendedActions: effectiveDigest.recommendedActions,
            economicEvents: effectiveDigest.economicEvents,
            calendarError: effectiveDigest.calendarError,
            calendarStale: effectiveDigest.calendarStale,
            calendarFetchedAt: effectiveDigest.calendarFetchedAt,
            marketsUsingDemoData: effectiveDigest.marketsUsingDemoData,
            summaryUsingDemoData: effectiveDigest.summaryUsingDemoData,
            agendaUsingDemoData: effectiveDigest.agendaUsingDemoData,
          );
          state = state.copyWith(
            status: BriefingStatus.ready,
            digest: merged,
            signalsFromOfflineCache: true,
            signalsUsingDemoData: false,
            calendarError: merged.calendarError,
            calendarStale: merged.calendarStale,
            calendarFetchedAt: merged.calendarFetchedAt,
          );
        } else if (cachedDigest != null) {
          state = state.copyWith(
            status: BriefingStatus.ready,
            digest: cachedDigest,
          );
        }
      }

      // 1. Load saved tasks
      if (!_hasMutatedTasks) {
        final rawTasks = prefs.getString(_kTasksPrefsKey);
        if (rawTasks != null && rawTasks.isNotEmpty) {
          final parsed = (jsonDecode(rawTasks) as List<dynamic>)
              .map((e) => ExecutiveTask.fromJson(e as Map<String, dynamic>))
              .toList();
          if (!_hasMutatedTasks && mounted) {
            state = state.copyWith(tasks: parsed);
          }
        }
      }

      // 2. Load pinned signals
      if (!_hasMutatedPins) {
        final savedPins = prefs.getStringList(_kPinnedSignalsPrefsKey);
        if (savedPins != null && !_hasMutatedPins && mounted) {
          state = state.copyWith(pinnedSignalIds: savedPins.toSet());
        }
      }

      // 3. Load smart widget layout (preserving newly introduced widgets too)
      if (!_hasMutatedWidgets) {
        final rawWidgets = prefs.getString(_kWidgetConfigsPrefsKey);
        if (rawWidgets != null && rawWidgets.isNotEmpty) {
          final decoded = (jsonDecode(rawWidgets) as List<dynamic>)
              .map((e) => BriefingWidgetConfig.fromJson(e as Map<String, dynamic>))
              .toList();
          if (decoded.isNotEmpty && !_hasMutatedWidgets && mounted) {
            final defaults = BriefingWidgetConfig.defaultLayout();
            final merged = <BriefingWidgetConfig>[];
            final seenIds = <BriefingWidgetId>{};
            for (final w in decoded) {
              if (!seenIds.contains(w.id)) {
                final def = defaults.where((d) => d.id == w.id).firstOrNull;
                merged.add(
                  def != null
                      ? BriefingWidgetConfig(
                          id: w.id,
                          title: def.title,
                          subtitle: def.subtitle,
                          isVisible: w.isVisible,
                        )
                      : w,
                );
                seenIds.add(w.id);
              }
            }
            for (final def in defaults) {
              if (!seenIds.contains(def.id)) {
                merged.add(def);
              }
            }
            state = state.copyWith(widgetConfigs: merged);
          }
        }
      }

      // 4. Load optional 15m High-impact calendar alert preference
      final alertsEnabled = prefs.getBool(_kCalendarAlertsPrefsKey) ?? false;
      if (mounted) {
        state = state.copyWith(highImpactAlertsEnabled: alertsEnabled);
      }
    } catch (_) {
      // Non-fatal fallback to seeded defaults
    }
  }

  Future<void> _persistTasks() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _kTasksPrefsKey,
        jsonEncode(state.tasks.map((t) => t.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<void> _persistPinnedSignals() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_kPinnedSignalsPrefsKey, state.pinnedSignalIds.toList());
    } catch (_) {}
  }

  Future<void> _persistWidgetConfigs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _kWidgetConfigsPrefsKey,
        jsonEncode(state.widgetConfigs.map((w) => w.toJson()).toList()),
      );
    } catch (_) {}
  }

  void loadBriefing() {
    state = state.copyWith(status: BriefingStatus.loading);
    try {
      final digest = _repo.getExecutiveBriefing(userName: _resolveUserName());
      state = state.copyWith(
        status: BriefingStatus.ready,
        digest: digest,
        signalsUsingDemoData: true,
        signalsFromOfflineCache: false,
      );
      BriefingLocalCache.saveDigest(digest);
      // Seamlessly fetch real-time live market quotes and signals immediately
      refreshBriefing();
      _startPeriodicRefresh();
    } catch (e) {
      state = state.copyWith(
        status: BriefingStatus.error,
        errorMessage: 'Unable to synthesize daily briefing: $e',
      );
    }
  }

  void _startPeriodicRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(const Duration(seconds: 45), (_) {
      refreshBriefing();
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _speechEngine.stop();
    super.dispose();
  }

  bool get _isOfflineNow {
    if (_ref == null) return false;
    try {
      return _ref.read(connectivityProvider).isOffline;
    } catch (_) {
      return false;
    }
  }

  String _resolveCategorySelection(
    String currentCategory,
    List<IntelligenceSignal> signals,
  ) {
    if (currentCategory == 'All') return 'All';
    return signals.any((s) => s.category == currentCategory)
        ? currentCategory
        : 'All';
  }

  BriefingDigest _withSignals(
    BriefingDigest base,
    List<IntelligenceSignal> signals,
  ) {
    return BriefingDigest(
      greeting: base.greeting,
      dateString: base.dateString,
      executiveSummary: base.executiveSummary,
      keyTakeaways: base.keyTakeaways,
      markets: base.markets,
      agenda: base.agenda,
      signals: signals,
      recommendedActions: base.recommendedActions,
      economicEvents: base.economicEvents,
      calendarError: base.calendarError,
      calendarStale: base.calendarStale,
      calendarFetchedAt: base.calendarFetchedAt,
      marketsUsingDemoData: base.marketsUsingDemoData,
      summaryUsingDemoData: base.summaryUsingDemoData,
      agendaUsingDemoData: base.agendaUsingDemoData,
    );
  }

  Future<void> refreshSignals({bool userInitiated = true}) async {
    state = state.copyWith(
      isSignalsLoading: true,
      clearSignalsError: true,
    );
    final result = await _repo.resolveSignals(
      forceRefresh: userInitiated,
      isOffline: _isOfflineNow,
    );
    if (!mounted) return;
    _hasLiveSignals = !result.isDemoData && !result.isFromOfflineCache;
    final currentDigest = state.digest ?? _repo.getExecutiveBriefing(userName: _resolveUserName());
    final updatedDigest = _withSignals(currentDigest, result.signals);
    await BriefingLocalCache.saveDigest(updatedDigest);
    if (!mounted) return;
    state = state.copyWith(
      digest: updatedDigest,
      selectedCategory: _resolveCategorySelection(
        state.selectedCategory,
        result.signals,
      ),
      isSignalsLoading: false,
      signalsUsingDemoData: result.isDemoData,
      signalsFromOfflineCache: result.isFromOfflineCache,
      signalsErrorMessage: result.errorMessage,
      clearSignalsError: result.errorMessage == null,
    );
  }

  Future<void> refreshBriefing({bool userInitiated = false}) async {
    if (_isOfflineNow) {
      final cachedDigest = await BriefingLocalCache.loadDigest();
      final cachedSignals = await BriefingLocalCache.loadSignals();
      if (!mounted) return;
      final base = cachedDigest ?? state.digest ?? _repo.getExecutiveBriefing(userName: _resolveUserName());
      final hasCachedLive = cachedSignals != null && cachedSignals.isNotEmpty;
      final merged = hasCachedLive ? _withSignals(base, cachedSignals) : base;
      final hasCachedCalendar = merged.economicEvents.isNotEmpty;
      state = state.copyWith(
        status: BriefingStatus.ready,
        isManualRefreshing: false,
        isSignalsLoading: false,
        digest: merged,
        selectedCategory: _resolveCategorySelection(
          state.selectedCategory,
          merged.signals,
        ),
        signalsFromOfflineCache: hasCachedLive,
        signalsUsingDemoData: !hasCachedLive,
        clearSignalsError: true,
        calendarError: hasCachedCalendar ? null : 'CALENDAR_UNAVAILABLE',
        clearCalendarError: hasCachedCalendar,
        calendarStale: hasCachedCalendar,
        calendarFetchedAt: merged.calendarFetchedAt,
      );
      return;
    }

    state = state.copyWith(
      status: BriefingStatus.refreshing,
      isManualRefreshing: userInitiated,
      isSignalsLoading: true,
      isCalendarLoading: true,
      isSnapshotLoading: true,
      clearSignalsError: true,
      clearSnapshotError: true,
      clearBriefError: true,
    );
    try {
      if (userInitiated) {
        await Future<void>.delayed(const Duration(milliseconds: 350));
      }
      final results = await Future.wait<dynamic>([
        _repo.fetchLiveBriefing(forceRefresh: true, userName: _resolveUserName()),
        _repo.resolveSignals(forceRefresh: true, isOffline: false),
        _repo.fetchMarketSnapshot(forceRefresh: userInitiated),
        _repo.fetchMarketBrief(forceRefresh: userInitiated),
      ]);
      if (!mounted) return;

      final liveBriefing = results[0] as BriefingDigest;
      final signalsResult = results[1] as SignalsFetchResult;
      final snapshot = results[2] as MarketSnapshotData?;
      final brief = results[3] as MarketBriefData?;
      final digest = _withSignals(liveBriefing, signalsResult.signals);

      _hasLiveDigest = true;
      _hasLiveSignals =
          !signalsResult.isDemoData && !signalsResult.isFromOfflineCache;
      await BriefingLocalCache.saveDigest(digest);
      if (!mounted) return;

      final alertsCount = await CalendarNotificationScheduler.instance
          .scheduleHighImpactAlerts(
        digest.economicEvents,
        enabled: state.highImpactAlertsEnabled,
      );
      if (!mounted) return;

      state = state.copyWith(
        status: BriefingStatus.ready,
        isManualRefreshing: false,
        isSignalsLoading: false,
        isCalendarLoading: false,
        isSnapshotLoading: false,
        digest: digest,
        marketSnapshot: snapshot ?? state.marketSnapshot,
        marketBrief: brief ?? state.marketBrief,
        snapshotError: snapshot == null ? 'Snapshot unavailable' : null,
        clearSnapshotError: snapshot != null,
        briefError: (brief == null || (brief.error != null && brief.error!.isNotEmpty))
            ? (brief?.error ?? 'AI brief unavailable')
            : null,
        clearBriefError: brief != null && (brief.error == null || brief.error!.isEmpty),
        selectedCategory: _resolveCategorySelection(
          state.selectedCategory,
          digest.signals,
        ),
        signalsUsingDemoData: signalsResult.isDemoData,
        signalsFromOfflineCache: signalsResult.isFromOfflineCache,
        signalsErrorMessage: signalsResult.errorMessage,
        clearSignalsError: signalsResult.errorMessage == null,
        calendarError: digest.calendarError,
        clearCalendarError: digest.calendarError == null,
        calendarStale: digest.calendarStale,
        calendarFetchedAt: digest.calendarFetchedAt,
        scheduledAlertsCount: alertsCount,
      );
    } catch (e) {
      if (!mounted) return;
      final cached = state.digest ?? await BriefingLocalCache.loadDigest();
      final cachedSignals = await BriefingLocalCache.loadSignals();
      if (!mounted) return;
      final base = cached ?? _repo.getExecutiveBriefing(userName: _resolveUserName());
      final hasCachedLive = cachedSignals != null && cachedSignals.isNotEmpty;
      final merged = hasCachedLive ? _withSignals(base, cachedSignals) : base;
      final hasCalendarRows = merged.economicEvents.isNotEmpty;
      state = state.copyWith(
        status: cached != null ? BriefingStatus.ready : BriefingStatus.error,
        isManualRefreshing: false,
        isSignalsLoading: false,
        isCalendarLoading: false,
        isSnapshotLoading: false,
        digest: merged,
        signalsUsingDemoData: !hasCachedLive,
        signalsFromOfflineCache: hasCachedLive,
        signalsErrorMessage: 'Unable to refresh signals feed.',
        calendarError: hasCalendarRows ? null : 'CALENDAR_UNAVAILABLE',
        clearCalendarError: hasCalendarRows,
        calendarStale: hasCalendarRows,
        calendarFetchedAt: merged.calendarFetchedAt,
        snapshotError: state.marketSnapshot == null ? 'Snapshot unavailable' : null,
        briefError: state.marketBrief == null ? 'AI brief unavailable' : null,
        errorMessage: cached != null ? null : 'Unable to refresh briefing: $e',
      );
    }
  }

  /// Toggle local notifications 15 minutes before High-impact economic events.
  Future<void> toggleHighImpactAlerts(bool enabled) async {
    final events = state.digest?.economicEvents ?? const <EconomicEventItem>[];
    final count = await CalendarNotificationScheduler.instance
        .scheduleHighImpactAlerts(events, enabled: enabled);
    if (!mounted) return;
    state = state.copyWith(
      highImpactAlertsEnabled: enabled,
      scheduledAlertsCount: count,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kCalendarAlertsPrefsKey, enabled);
    } catch (_) {}
  }

  void toggleAgendaItem(String id) {
    final digest = state.digest;
    if (digest == null) return;

    final updatedAgenda = digest.agenda.map((item) {
      if (item.id == id) {
        return item.copyWith(isCompleted: !item.isCompleted);
      }
      return item;
    }).toList();

    final updatedDigest = BriefingDigest(
      greeting: digest.greeting,
      dateString: digest.dateString,
      executiveSummary: digest.executiveSummary,
      keyTakeaways: digest.keyTakeaways,
      markets: digest.markets,
      agenda: updatedAgenda,
      signals: digest.signals,
      recommendedActions: digest.recommendedActions,
      economicEvents: digest.economicEvents,
      calendarError: digest.calendarError,
      calendarStale: digest.calendarStale,
      calendarFetchedAt: digest.calendarFetchedAt,
      marketsUsingDemoData: digest.marketsUsingDemoData,
      summaryUsingDemoData: digest.summaryUsingDemoData,
      agendaUsingDemoData: digest.agendaUsingDemoData,
    );

    state = state.copyWith(digest: updatedDigest);
    BriefingLocalCache.saveDigest(updatedDigest);
  }

  // ---------------------------------------------------------------------------
  // Daily AI Briefing Voice Synthesis
  // ---------------------------------------------------------------------------

  String buildMorningSpeechText({
    String vaultSummary = 'Private Vault is encrypted and secure',
    String? meetingsSummary,
  }) {
    final digest = state.digest;
    final topSignal = (digest?.signals.isNotEmpty ?? false)
        ? digest!.signals.first.headline
        : 'All intelligence channels monitored';
    final topTask = state.tasks.where((t) => !t.isCompleted).firstOrNull?.title;
    final calendarLine = (meetingsSummary != null && meetingsSummary.trim().isNotEmpty)
        ? '${meetingsSummary.trim()} '
        : '';
    return '${GreetingHelper.greetingFor(userName: _resolveUserName())}. '
        'Today is ${digest?.dateString ?? "your daily briefing"}. '
        'You have ${state.pendingTasksCount} pending tasks'
        '${topTask != null ? ", led by $topTask" : ""}. '
        '$calendarLine'
        'There are ${digest?.signals.length ?? 0} live signals; top priority is $topSignal. '
        '$vaultSummary. '
        '${digest?.executiveSummary ?? ""}';
  }

  void toggleAudioPlayer([String? customSpeechText]) {
    final nextPlaying = !state.isAudioPlaying;
    state = state.copyWith(isAudioPlaying: nextPlaying);

    if (nextPlaying) {
      final script = (customSpeechText != null && customSpeechText.trim().isNotEmpty)
          ? customSpeechText
          : buildMorningSpeechText();
      _lastSpeechScript = script;
      _speechEngine.speak(
        script,
        rate: state.audioRate,
        onEnd: () {
          if (mounted && state.isAudioPlaying) {
            state = state.copyWith(isAudioPlaying: false);
          }
        },
      );
    } else {
      _speechEngine.stop();
    }
  }

  void cycleAudioSpeed() {
    final speeds = [0.9, 1.0, 1.25, 1.5];
    final idx = speeds.indexOf(state.audioRate);
    final next = speeds[(idx + 1) % speeds.length];
    final wasPlaying = state.isAudioPlaying;
    state = state.copyWith(audioRate: next);
    if (wasPlaying) {
      _speechEngine.stop();
      final script = _lastSpeechScript ?? buildMorningSpeechText();
      _speechEngine.speak(
        script,
        rate: next,
        onEnd: () {
          if (mounted && state.isAudioPlaying) {
            state = state.copyWith(isAudioPlaying: false);
          }
        },
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Signals Interactive Filtering, Search & Pinning
  // ---------------------------------------------------------------------------

  void selectCategory(String category) {
    state = state.copyWith(selectedCategory: category);
  }

  void selectImpact(String impact) {
    state = state.copyWith(selectedImpact: impact);
  }

  void setSignalSearchQuery(String query) {
    state = state.copyWith(signalSearchQuery: query);
  }

  void toggleShowPinnedOnly() {
    state = state.copyWith(showPinnedOnly: !state.showPinnedOnly);
  }

  Future<void> togglePinSignal(String signalId) async {
    _hasMutatedPins = true;
    final next = Set<String>.from(state.pinnedSignalIds);
    if (next.contains(signalId)) {
      next.remove(signalId);
    } else {
      next.add(signalId);
    }
    state = state.copyWith(pinnedSignalIds: next);
    await _persistPinnedSignals();
  }

  // ---------------------------------------------------------------------------
  // Pending Tasks CRUD (Persisted via SharedPreferences)
  // ---------------------------------------------------------------------------

  Future<void> addTask(
    String title, {
    String priority = 'High',
    String dueTime = 'Today',
  }) async {
    final clean = title.trim();
    if (clean.isEmpty) return;
    _hasMutatedTasks = true;
    final newTask = ExecutiveTask(
      id: 'task-${DateTime.now().microsecondsSinceEpoch}',
      title: clean,
      priority: priority,
      dueTime: dueTime.trim().isEmpty ? 'Today' : dueTime.trim(),
      isCompleted: false,
      createdAt: DateTime.now(),
    );
    state = state.copyWith(tasks: [newTask, ...state.tasks]);
    await _persistTasks();
  }

  Future<void> toggleTask(String id) async {
    _hasMutatedTasks = true;
    state = state.copyWith(
      tasks: state.tasks
          .map((t) => t.id == id ? t.copyWith(isCompleted: !t.isCompleted) : t)
          .toList(),
    );
    await _persistTasks();
  }

  Future<void> deleteTask(String id) async {
    _hasMutatedTasks = true;
    state = state.copyWith(
      tasks: state.tasks.where((t) => t.id != id).toList(),
    );
    await _persistTasks();
  }

  // ---------------------------------------------------------------------------
  // Smart Widgets: Reorder & Hide/Show (Persisted via SharedPreferences)
  // ---------------------------------------------------------------------------

  Future<void> reorderWidgets(
    int oldIndex,
    int newIndex, {
    bool indexAlreadyAdjusted = false,
  }) async {
    _hasMutatedWidgets = true;
    final list = List<BriefingWidgetConfig>.from(state.widgetConfigs);
    var targetIndex = newIndex;
    if (!indexAlreadyAdjusted && oldIndex < targetIndex) {
      targetIndex -= 1;
    }
    if (oldIndex < 0 ||
        oldIndex >= list.length ||
        targetIndex < 0 ||
        targetIndex >= list.length) {
      return;
    }
    final moved = list.removeAt(oldIndex);
    list.insert(targetIndex, moved);
    state = state.copyWith(widgetConfigs: list);
    await _persistWidgetConfigs();
  }

  /// Reorder among currently visible widgets while keeping hidden positions intact.
  Future<void> reorderVisibleWidgets(
    int oldVisibleIndex,
    int newVisibleIndex, {
    bool indexAlreadyAdjusted = false,
  }) async {
    final visible = state.widgetConfigs.where((w) => w.isVisible).toList();
    var targetVisibleIdx = newVisibleIndex;
    if (!indexAlreadyAdjusted && oldVisibleIndex < targetVisibleIdx) {
      targetVisibleIdx -= 1;
    }
    if (oldVisibleIndex < 0 ||
        oldVisibleIndex >= visible.length ||
        targetVisibleIdx < 0 ||
        targetVisibleIdx >= visible.length) {
      return;
    }
    final movedItem = visible[oldVisibleIndex];
    final anchorItem = visible[targetVisibleIdx];
    final fullOld = state.widgetConfigs.indexWhere((w) => w.id == movedItem.id);
    final fullNew = state.widgetConfigs.indexWhere((w) => w.id == anchorItem.id);
    await reorderWidgets(fullOld, fullNew, indexAlreadyAdjusted: true);
  }

  Future<void> toggleWidgetVisibility(BriefingWidgetId id) async {
    _hasMutatedWidgets = true;
    state = state.copyWith(
      widgetConfigs: state.widgetConfigs
          .map((w) => w.id == id ? w.copyWith(isVisible: !w.isVisible) : w)
          .toList(),
    );
    await _persistWidgetConfigs();
  }

  Future<void> resetWidgetsLayout() async {
    _hasMutatedWidgets = true;
    state = state.copyWith(widgetConfigs: BriefingWidgetConfig.defaultLayout());
    await _persistWidgetConfigs();
  }
}
