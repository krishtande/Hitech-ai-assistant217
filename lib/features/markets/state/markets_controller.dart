import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/features/markets/data/markets_repository.dart';
import 'package:hitech/features/markets/models/market_quote.dart';
import 'package:hitech/features/reminders/services/local_notification_service.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';

const String _kWatchlistPrefsKey = 'hitech_market_watchlist_v1';
const String _kAlertsPrefsKey = 'hitech_market_alerts_v1';

const List<String> kDefaultWatchlistSymbols = [
  'BTC',
  'USDINR',
  'XAUUSD',
  'NIFTY50',
  'RELIANCE',
  'AAPL',
];

const List<String> kCoreMacroSymbols = [
  'USDINR',
  'DXY',
  'EURUSD',
  'XAUUSD',
  'NIFTY50',
  'SENSEX',
  'SP500',
  'NASDAQ100',
  'WTI',
  'BRENT',
  'BTC',
  'ETH',
  'VIX',
  'US10Y',
];

class MarketsState {
  final MarketCategoryTab selectedTab;
  final Map<String, LiveMarketQuote> quotesBySymbol;
  final Map<String, List<double>> sparklinesBySymbol;
  final Map<String, PriceFlashDirection> flashBySymbol;
  final List<String> watchlist;
  final List<PriceAlertRule> alerts;
  final List<MarketSearchResult> searchResults;
  final String searchQuery;
  final bool isSearching;
  final bool isLoading;
  final bool isStreaming;
  final bool isPollingFallback;
  final String? error;
  final String? lastTriggeredAlertMessage;
  final DateTime? lastSyncedAt;

  const MarketsState({
    this.selectedTab = MarketCategoryTab.crypto,
    this.quotesBySymbol = const {},
    this.sparklinesBySymbol = const {},
    this.flashBySymbol = const {},
    this.watchlist = kDefaultWatchlistSymbols,
    this.alerts = const [],
    this.searchResults = const [],
    this.searchQuery = '',
    this.isSearching = false,
    this.isLoading = false,
    this.isStreaming = false,
    this.isPollingFallback = false,
    this.error,
    this.lastTriggeredAlertMessage,
    this.lastSyncedAt,
  });

  List<String> symbolsForTab(MarketCategoryTab tab) {
    if (tab == MarketCategoryTab.watchlist) {
      return watchlist;
    }
    return tab.defaultSymbols;
  }

  List<LiveMarketQuote> quotesForSymbols(List<String> symbols) {
    final out = <LiveMarketQuote>[];
    for (final s in symbols) {
      final q = quotesBySymbol[s.toUpperCase()];
      if (q != null) out.add(q);
    }
    return out;
  }

  MarketsState copyWith({
    MarketCategoryTab? selectedTab,
    Map<String, LiveMarketQuote>? quotesBySymbol,
    Map<String, List<double>>? sparklinesBySymbol,
    Map<String, PriceFlashDirection>? flashBySymbol,
    List<String>? watchlist,
    List<PriceAlertRule>? alerts,
    List<MarketSearchResult>? searchResults,
    String? searchQuery,
    bool? isSearching,
    bool? isLoading,
    bool? isStreaming,
    bool? isPollingFallback,
    String? error,
    bool clearError = false,
    String? lastTriggeredAlertMessage,
    bool clearAlertBanner = false,
    DateTime? lastSyncedAt,
  }) {
    return MarketsState(
      selectedTab: selectedTab ?? this.selectedTab,
      quotesBySymbol: quotesBySymbol ?? this.quotesBySymbol,
      sparklinesBySymbol: sparklinesBySymbol ?? this.sparklinesBySymbol,
      flashBySymbol: flashBySymbol ?? this.flashBySymbol,
      watchlist: watchlist ?? this.watchlist,
      alerts: alerts ?? this.alerts,
      searchResults: searchResults ?? this.searchResults,
      searchQuery: searchQuery ?? this.searchQuery,
      isSearching: isSearching ?? this.isSearching,
      isLoading: isLoading ?? this.isLoading,
      isStreaming: isStreaming ?? this.isStreaming,
      isPollingFallback: isPollingFallback ?? this.isPollingFallback,
      error: clearError ? null : (error ?? this.error),
      lastTriggeredAlertMessage: clearAlertBanner
          ? null
          : (lastTriggeredAlertMessage ?? this.lastTriggeredAlertMessage),
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    );
  }
}

final marketsRepositoryProvider = Provider<MarketsRepository>((ref) {
  final backendUrl = ref.watch(
    settingsControllerProvider.select((s) => s.backendUrl),
  );
  return MarketsRepository(backendUrl: backendUrl);
});

final marketsControllerProvider =
    StateNotifierProvider<MarketsController, MarketsState>((ref) {
  final repo = ref.watch(marketsRepositoryProvider);
  return MarketsController(repo);
});

class MarketsController extends StateNotifier<MarketsState> {
  final MarketsRepository _repo;
  final bool _autoStart;
  final Duration _pollInterval;
  final Future<void> Function(int id, String title, String body)? _notifyOverride;

  StreamSubscription<LiveMarketQuote>? _sseSub;
  Timer? _reconnectTimer;
  Timer? _pollTimer;
  final Map<String, Timer> _flashTimers = {};
  int _reconnectAttempt = 0;
  bool _disposed = false;
  DateTime? _lastSparklineFetchAt;

  MarketsController(
    this._repo, {
    bool autoStart = true,
    Duration pollInterval = const Duration(seconds: 15),
    Future<void> Function(int id, String title, String body)? notifyOverride,
  })  : _autoStart = autoStart,
        _pollInterval = pollInterval,
        _notifyOverride = notifyOverride,
        super(const MarketsState()) {
    if (_autoStart) {
      Future.microtask(_bootstrap);
    }
  }

  Future<void> _bootstrap() async {
    await _loadLocalPreferences();
    if (_disposed) return;
    await loadAllActivePrices();
    if (_disposed || state.error != null) return;
    startLiveStream();
  }

  Future<void> _loadLocalPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedWatchlist = prefs.getStringList(_kWatchlistPrefsKey);
      final rawAlerts = prefs.getString(_kAlertsPrefsKey);

      final watchlist = (savedWatchlist != null)
          ? savedWatchlist
              .map((s) => s.trim().toUpperCase())
              .where((s) => s.isNotEmpty)
              .toSet()
              .toList()
          : kDefaultWatchlistSymbols;

      final alerts = <PriceAlertRule>[];
      if (rawAlerts != null && rawAlerts.trim().isNotEmpty) {
        final decoded = jsonDecode(rawAlerts) as List<dynamic>;
        for (final item in decoded) {
          if (item is Map<String, dynamic>) {
            final parsed = PriceAlertRule.fromJson(item);
            if (parsed.symbol.isNotEmpty && parsed.id.isNotEmpty) {
              alerts.add(parsed);
            }
          }
        }
      }
      if (!mounted) return;
      state = state.copyWith(watchlist: watchlist, alerts: alerts);
    } catch (e) {
      debugPrint('[MarketsController] Preferences load skipped: $e');
    }
  }

  Future<void> _persistWatchlist(List<String> list) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_kWatchlistPrefsKey, list);
    } catch (_) {}
  }

  Future<void> _persistAlerts(List<PriceAlertRule> list) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _kAlertsPrefsKey,
        jsonEncode(list.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  List<String> _streamSymbolsForCurrentView() {
    final ordered = <String>{
      ...state.symbolsForTab(state.selectedTab),
      ...state.watchlist,
      ...kCoreMacroSymbols.take(6), // Keep dashboard/forex core rates synced cleanly
    }.toList();
    return ordered.take(20).toList();
  }

  List<String> _allFetchSymbols() {
    return <String>{
      ...state.symbolsForTab(state.selectedTab),
      ...kCoreMacroSymbols,
      ...state.watchlist,
    }.toList();
  }

  Future<void> selectTab(MarketCategoryTab tab) async {
    if (state.selectedTab == tab) return;
    state = state.copyWith(selectedTab: tab);
    await loadAllActivePrices();
    if (!_disposed && _autoStart) {
      startLiveStream();
    }
  }

  Future<void> loadAllActivePrices({bool userInitiated = false}) async {
    if (!mounted) return;
    state = state.copyWith(
      isLoading: true,
      clearError: true,
    );
    try {
      final symbols = _allFetchSymbols();
      final res = await _repo.fetchQuotes(symbols, refresh: userInitiated);
      if (!mounted) return;

      final nextMap = Map<String, LiveMarketQuote>.from(state.quotesBySymbol);
      for (final q in res.quotes) {
        _applyIncomingQuoteToMap(nextMap, q, triggerFlash: false);
      }
      state = state.copyWith(
        quotesBySymbol: nextMap,
        isLoading: false,
        lastSyncedAt: DateTime.now(),
        clearError: true,
      );
      _evaluateAlerts(res.quotes);

      // Refresh sparklines for currently visible tab rows lazily (at most once per 90s or manual)
      final now = DateTime.now();
      if (userInitiated ||
          _lastSparklineFetchAt == null ||
          now.difference(_lastSparklineFetchAt!).inSeconds >= 90) {
        _lastSparklineFetchAt = now;
        unawaited(_loadSparklinesForSymbols(state.symbolsForTab(state.selectedTab)));
      }
    } catch (_) {
      if (!mounted) return;
      state = state.copyWith(
        isLoading: false,
        // Never keep old cached numbers pretending to be live when unreachable.
        quotesBySymbol: const {},
        error: 'Live prices unavailable',
      );
    }
  }

  Future<void> retry() async {
    _reconnectAttempt = 0;
    await loadAllActivePrices(userInitiated: true);
    if (!_disposed && state.error == null) {
      startLiveStream();
    }
  }

  Future<void> _loadSparklinesForSymbols(List<String> symbols) async {
    if (symbols.isEmpty) return;
    final batch = symbols.take(10).toList();
    final updated = Map<String, List<double>>.from(state.sparklinesBySymbol);
    await Future.wait(
      batch.map((sym) async {
        if (!mounted) return;
        try {
          final series = await _repo.fetchHistory(sym, range: '1d');
          if (series.points.isNotEmpty) {
            updated[sym.toUpperCase()] =
                series.points.map((p) => p.close).toList();
          }
        } catch (_) {}
      }),
    );
    if (!mounted) return;
    state = state.copyWith(sparklinesBySymbol: updated);
  }

  Future<MarketHistorySeries> fetchChartHistory(
    String symbol, {
    String range = '1d',
  }) async {
    return _repo.fetchHistory(symbol, range: range);
  }

  void _applyIncomingQuoteToMap(
    Map<String, LiveMarketQuote> map,
    LiveMarketQuote incoming, {
    required bool triggerFlash,
  }) {
    final key = incoming.symbol.toUpperCase();
    final prev = map[key];
    map[key] = incoming;

    if (triggerFlash && prev != null && prev.price != incoming.price) {
      final dir = incoming.price > prev.price
          ? PriceFlashDirection.up
          : PriceFlashDirection.down;
      _setFlash(key, dir);
    }
  }

  void _setFlash(String symbol, PriceFlashDirection direction) {
    _flashTimers[symbol]?.cancel();
    final nextFlash = Map<String, PriceFlashDirection>.from(state.flashBySymbol);
    nextFlash[symbol] = direction;
    state = state.copyWith(flashBySymbol: nextFlash);

    _flashTimers[symbol] = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      final cleared = Map<String, PriceFlashDirection>.from(state.flashBySymbol);
      cleared.remove(symbol);
      state = state.copyWith(flashBySymbol: cleared);
    });
  }

  void _onStreamQuote(LiveMarketQuote quote) {
    if (!mounted) return;
    _reconnectAttempt = 0;
    _stopPollingFallback();

    final nextMap = Map<String, LiveMarketQuote>.from(state.quotesBySymbol);
    _applyIncomingQuoteToMap(nextMap, quote, triggerFlash: true);

    final nextSparks = Map<String, List<double>>.from(state.sparklinesBySymbol);
    final existingSeries = nextSparks[quote.symbol];
    if (existingSeries != null && existingSeries.isNotEmpty) {
      final appended = List<double>.from(existingSeries)..add(quote.price);
      if (appended.length > 96) {
        appended.removeAt(0);
      }
      nextSparks[quote.symbol] = appended;
    }

    state = state.copyWith(
      quotesBySymbol: nextMap,
      sparklinesBySymbol: nextSparks,
      isStreaming: true,
      isPollingFallback: false,
      lastSyncedAt: DateTime.now(),
      clearError: true,
    );
    _evaluateAlerts([quote]);
  }

  void startLiveStream() {
    _reconnectTimer?.cancel();
    _sseSub?.cancel();
    final streamSymbols = _streamSymbolsForCurrentView();
    if (streamSymbols.isEmpty) return;

    state = state.copyWith(isStreaming: true);
    _sseSub = _repo.streamQuotes(streamSymbols).listen(
      _onStreamQuote,
      onError: (_) => _handleStreamDrop(),
      onDone: _handleStreamDrop,
      cancelOnError: true,
    );
  }

  void _handleStreamDrop() {
    if (!mounted || _disposed) return;
    state = state.copyWith(isStreaming: false, isPollingFallback: true);
    _startPollingFallback();
    _scheduleStreamReconnect();
  }

  void _scheduleStreamReconnect() {
    _reconnectTimer?.cancel();
    if (_disposed) return;
    final expSeconds = (2 << _reconnectAttempt).clamp(2, 30);
    _reconnectAttempt = (_reconnectAttempt + 1).clamp(0, 4);
    _reconnectTimer = Timer(Duration(seconds: expSeconds), () {
      if (!_disposed && mounted) {
        startLiveStream();
      }
    });
  }

  void _startPollingFallback() {
    if (_pollTimer != null && _pollTimer!.isActive) return;
    _pollTimer = Timer.periodic(_pollInterval, (_) async {
      if (_disposed || !mounted) return;
      await pollOnce();
    });
  }

  @visibleForTesting
  Future<void> pollOnce() async {
    try {
      final res = await _repo.fetchQuotes(_allFetchSymbols(), refresh: false);
      if (!mounted) return;
      final nextMap = Map<String, LiveMarketQuote>.from(state.quotesBySymbol);
      for (final q in res.quotes) {
        _applyIncomingQuoteToMap(nextMap, q, triggerFlash: true);
      }
      state = state.copyWith(
        quotesBySymbol: nextMap,
        lastSyncedAt: DateTime.now(),
        clearError: true,
      );
      _evaluateAlerts(res.quotes);
    } catch (_) {
      if (!mounted) return;
      if (state.quotesBySymbol.isEmpty) {
        state = state.copyWith(error: 'Live prices unavailable');
      }
    }
  }

  void _stopPollingFallback() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  /// Searches `/v1/market/search` for any symbol / alias / company name.
  Future<void> search(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      state = state.copyWith(
        searchQuery: '',
        searchResults: const [],
        isSearching: false,
      );
      return;
    }
    state = state.copyWith(searchQuery: trimmed, isSearching: true);
    try {
      final hits = await _repo.searchSymbols(trimmed);
      if (!mounted) return;
      state = state.copyWith(searchResults: hits, isSearching: false);
    } catch (_) {
      if (!mounted) return;
      state = state.copyWith(searchResults: const [], isSearching: false);
    }
  }

  void clearSearch() {
    state = state.copyWith(
      searchQuery: '',
      searchResults: const [],
      isSearching: false,
    );
  }

  bool isInWatchlist(String symbol) {
    return state.watchlist.contains(symbol.trim().toUpperCase());
  }

  Future<void> addToWatchlist(String symbol) async {
    final clean = symbol.trim().toUpperCase();
    if (clean.isEmpty) return;
    if (state.watchlist.contains(clean)) return;
    final updated = <String>[clean, ...state.watchlist];
    state = state.copyWith(watchlist: updated);
    await _persistWatchlist(updated);

    // Fetch live price immediately for the newly added symbol
    try {
      final res = await _repo.fetchQuotes([clean], refresh: false);
      if (mounted && res.quotes.isNotEmpty) {
        final nextMap = Map<String, LiveMarketQuote>.from(state.quotesBySymbol);
        for (final q in res.quotes) {
          _applyIncomingQuoteToMap(nextMap, q, triggerFlash: false);
        }
        state = state.copyWith(quotesBySymbol: nextMap, clearError: true);
      }
    } catch (_) {}
  }

  Future<void> removeFromWatchlist(String symbol) async {
    final clean = symbol.trim().toUpperCase();
    final updated = state.watchlist.where((s) => s != clean).toList();
    state = state.copyWith(watchlist: updated);
    await _persistWatchlist(updated);
  }

  Future<void> addPriceAlert({
    required String symbol,
    required String condition,
    required double targetPrice,
  }) async {
    final cleanSym = symbol.trim().toUpperCase();
    if (cleanSym.isEmpty || targetPrice <= 0) return;
    final rule = PriceAlertRule(
      id: 'alert_${cleanSym}_${DateTime.now().millisecondsSinceEpoch}',
      symbol: cleanSym,
      condition: condition == 'below' ? 'below' : 'above',
      targetPrice: targetPrice,
      enabled: true,
    );
    final updated = [rule, ...state.alerts];
    state = state.copyWith(alerts: updated);
    await _persistAlerts(updated);

    final current = state.quotesBySymbol[cleanSym];
    if (current != null) {
      _evaluateAlerts([current]);
    }
  }

  Future<void> removePriceAlert(String id) async {
    final updated = state.alerts.where((a) => a.id != id).toList();
    state = state.copyWith(alerts: updated);
    await _persistAlerts(updated);
  }

  void dismissAlertBanner() {
    state = state.copyWith(clearAlertBanner: true);
  }

  void _evaluateAlerts(List<LiveMarketQuote> quotes) {
    if (state.alerts.isEmpty || quotes.isEmpty) return;
    final bySym = {for (final q in quotes) q.symbol.toUpperCase(): q};
    var changed = false;
    String? bannerMsg;
    final now = DateTime.now();

    final nextAlerts = state.alerts.map((rule) {
      final q = bySym[rule.symbol.toUpperCase()];
      if (q == null || !rule.enabled || rule.triggeredAt != null) return rule;
      if (rule.matches(q.price)) {
        changed = true;
        final verb = rule.condition == 'above' ? 'crossed above' : 'dropped below';
        final msg =
            '${q.symbol} $verb ${rule.targetPrice} (now ${q.displayPrice}, ${q.formattedChangePercent})';
        bannerMsg = msg;
        final notifId = rule.id.hashCode & 0x7fffffff;
        if (_notifyOverride != null) {
          unawaited(_notifyOverride(notifId, 'Price Alert: ${q.symbol}', msg));
        } else {
          unawaited(
            LocalNotificationService.instance.showImmediate(
              id: notifId,
              title: 'Price Alert: ${q.symbol}',
              body: msg,
            ),
          );
        }
        return rule.copyWith(enabled: false, triggeredAt: now);
      }
      return rule;
    }).toList();

    if (changed) {
      state = state.copyWith(
        alerts: nextAlerts,
        lastTriggeredAlertMessage: bannerMsg,
      );
      unawaited(_persistAlerts(nextAlerts));
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _sseSub?.cancel();
    _reconnectTimer?.cancel();
    _stopPollingFallback();
    for (final t in _flashTimers.values) {
      t.cancel();
    }
    _flashTimers.clear();
    super.dispose();
  }
}
