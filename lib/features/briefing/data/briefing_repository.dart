import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:hitech/core/config/app_backend_config.dart';
import 'package:hitech/features/briefing/data/briefing_local_cache.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';

class SignalsFetchResult {
  final List<IntelligenceSignal> signals;
  final bool isDemoData;
  final bool isFromOfflineCache;
  final String? errorMessage;

  const SignalsFetchResult({
    required this.signals,
    this.isDemoData = false,
    this.isFromOfflineCache = false,
    this.errorMessage,
  });
}

class BriefingRepository {
  final String? backendUrl;
  final http.Client _client;

  BriefingRepository({this.backendUrl, http.Client? client})
      : _client = client ?? http.Client();

  String _resolvedBackendBase() {
    final raw = backendUrl;
    if (raw == null) return AppBackendConfig.defaultBackendUrl;
    if (raw.trim().isEmpty) return '';
    return AppBackendConfig.normalizeAndValidateUrl(raw) ?? '';
  }

  BriefingDigest getExecutiveBriefing() {
    final now = DateTime.now();
    final hour = now.hour;

    String greeting;
    if (hour < 12) {
      greeting = 'Good morning, Executive';
    } else if (hour < 17) {
      greeting = 'Good afternoon, Executive';
    } else {
      greeting = 'Good evening, Executive';
    }

    final dateFormatted = DateFormat('EEEE, MMMM d, y').format(now);

    return BriefingDigest(
      greeting: greeting,
      dateString: dateFormatted,
      executiveSummary:
          'Global capital markets are leaning risk-on following central bank guidance on rate moderation. '
          'Enterprise generative AI adoption reached a critical milestone today with new sovereign compute frameworks '
          'announced across North America and Europe. You have 3 strategic engagements today, starting with the Executive '
          'Strategy Sync at 10:00 AM.',
      keyTakeaways: [
        'Macro risk posture: Modest expansion, 10-Year Treasury yields steady at 4.08%.',
        'Key milestone: Final board approval on the autonomous infrastructure expansion slated for 2:30 PM.',
        'Competitive intelligence: Major tier-1 cloud providers announced unified high-density silicon clusters.',
        'Liquidity reserve audit passed with top-quartile efficiency ratings.',
      ],
      markets: const [
        MacroMarketItem(
          symbol: 'BITCOIN',
          name: 'Digital Reserve Asset',
          price: '\$80,290.00',
          changePercent: '-1.61%',
          isPositive: false,
          note: 'Binance Live Institutional Feed',
        ),
        MacroMarketItem(
          symbol: 'ETHEREUM',
          name: 'Smart Contracts & DeFi',
          price: '\$2,323.80',
          changePercent: '-3.47%',
          isPositive: false,
          note: 'Ethereum Global Spot',
        ),
        MacroMarketItem(
          symbol: 'S&P 500',
          name: 'US Large Cap Benchmark',
          price: '7,623.68',
          changePercent: '-0.52%',
          isPositive: false,
          note: 'S&P 500 Official Index',
        ),
        MacroMarketItem(
          symbol: 'NASDAQ 100',
          name: 'Technology Leader Index',
          price: '704.40',
          changePercent: '-0.01%',
          isPositive: false,
          note: 'Invesco Nasdaq 100 ETF',
        ),
        MacroMarketItem(
          symbol: 'GOLD (XAU)',
          name: 'Precious Metals Benchmark',
          price: '\$4,007.90',
          changePercent: '-1.29%',
          isPositive: false,
          note: 'COMEX Gold Spot/Futures',
        ),
        MacroMarketItem(
          symbol: 'CRUDE OIL',
          name: 'Energy Benchmark (WTI)',
          price: '\$103.27',
          changePercent: '+3.82%',
          isPositive: true,
          note: 'NYMEX Light Sweet Crude',
        ),
        MacroMarketItem(
          symbol: 'US 10Y YIELD',
          name: 'Treasury Benchmark Yield',
          price: '4.99%',
          changePercent: '+0.71%',
          isPositive: false,
          note: 'Cboe 10-Year Treasury Yield',
        ),
      ],
      agenda: const [
        AgendaItem(
          id: 'agenda-1',
          time: '10:00 AM',
          title: 'Executive Strategy & Capital Allocation Sync',
          location: 'Executive Boardroom / Encrypted Telepresence',
          priority: 'Critical',
          isCompleted: false,
          preparationNote:
              'Focus on Q4 compute capital budget reallocation. CFO will present margin sensitivity charts on slide 7.',
        ),
        AgendaItem(
          id: 'agenda-2',
          time: '11:45 AM',
          title: 'Private Equity & Venture Syndicate Briefing',
          location: 'Private Dining Room · Apex Tower',
          priority: 'Strategic',
          isCompleted: false,
          preparationNote:
              'Partners seeking commentary on autonomous infrastructure rollout milestones and unit economics.',
        ),
        AgendaItem(
          id: 'agenda-3',
          time: '02:30 PM',
          title: 'Board Audit, Risk & Cyber Resilience Committee',
          location: 'Virtual Secure Session',
          priority: 'Critical',
          isCompleted: false,
          preparationNote:
              'Compliance and redundancy audit cleared 100%. Review proposed cyber insurance renewal terms.',
        ),
        AgendaItem(
          id: 'agenda-4',
          time: '04:45 PM',
          title: 'AI Product Architecture & Deep Research Review',
          location: 'Design Studio Lab',
          priority: 'Operational',
          isCompleted: false,
          preparationNote:
              'Review latency benchmarks on local on-device small language models and neural quantization.',
        ),
      ],
      signals: const [
        IntelligenceSignal(
          id: 'sig-1',
          category: 'AI & Silicon',
          headline: 'Next-Gen Wafer-Scale Silicon Breakthrough Announced',
          summary:
              'New 2nm lithography packaging architecture yields 38% reduction in inference thermal throttling, radically lowering enterprise datacenter footprint.',
          source: 'Bloomberg Technology',
          url: 'https://www.bloomberg.com/technology',
          impact: 'High Impact',
          impactLevel: 'High',
          impactScore: 9.6,
          confidencePercent: 98,
          trendPoints: [0.35, 0.52, 0.48, 0.72, 0.68, 0.90, 0.94],
          timeAgo: '42m ago',
          readDuration: '3 min read',
        ),
        IntelligenceSignal(
          id: 'sig-2',
          category: 'Macroeconomics',
          headline: 'Federal Reserve & G10 Central Banks Harmonize Settlement Protocols',
          summary:
              'A coalition of G10 monetary authorities initiated pilot live testing of instantaneous tokenized treasury settlements and overnight liquidity corridors.',
          source: 'Financial Times Global',
          url: 'https://www.ft.com/markets',
          impact: 'High Impact',
          impactLevel: 'High',
          impactScore: 9.2,
          confidencePercent: 96,
          trendPoints: [0.40, 0.55, 0.50, 0.68, 0.80, 0.86, 0.91],
          timeAgo: '1h 15m ago',
          readDuration: '4 min read',
        ),
        IntelligenceSignal(
          id: 'sig-3',
          category: 'M&A Strategy',
          headline: 'Consolidation Accelerates in Enterprise Cybersecurity',
          summary:
              'Tier-1 infrastructure conglomerate signs \$6.2B definitive agreement to acquire leading identity graph security provider.',
          source: 'Wall Street Journal Intelligence',
          url: 'https://www.wsj.com/business',
          impact: 'Medium Impact',
          impactLevel: 'Medium',
          impactScore: 7.4,
          confidencePercent: 91,
          trendPoints: [0.50, 0.48, 0.60, 0.58, 0.71, 0.74, 0.76],
          timeAgo: '2h ago',
          readDuration: '2 min read',
        ),
        IntelligenceSignal(
          id: 'sig-4',
          category: 'Geopolitics',
          headline: 'Global Maritime Supply Routes Re-stabilize with Automated Freight',
          summary:
              'Autonomous container shipping routes demonstrate a 19% improvement in port turnaround times across Asia-Pacific logistics hubs.',
          source: 'Nikkei Asian Review',
          url: 'https://asia.nikkei.com/Business/Transportation',
          impact: 'Medium Impact',
          impactLevel: 'Medium',
          impactScore: 6.8,
          confidencePercent: 89,
          trendPoints: [0.42, 0.45, 0.55, 0.52, 0.65, 0.70, 0.73],
          timeAgo: '3h 30m ago',
          readDuration: '3 min read',
        ),
        IntelligenceSignal(
          id: 'sig-5',
          category: 'AI & Silicon',
          headline: 'Open-Weight Quantized Models Reach Parity on Workstation GPUs',
          summary:
              '4-bit mixed-precision kernels cut local inference RAM requirements in half while preserving coding and reasoning accuracy.',
          source: 'MIT Technology Review',
          url: 'https://www.technologyreview.com',
          impact: 'Low Impact',
          impactLevel: 'Low',
          impactScore: 5.4,
          confidencePercent: 86,
          trendPoints: [0.25, 0.32, 0.40, 0.44, 0.50, 0.55, 0.58],
          timeAgo: '5h ago',
          readDuration: '2 min read',
        ),
        IntelligenceSignal(
          id: 'sig-6',
          category: 'Macroeconomics',
          headline: 'European Industrial Power Futures Ease Ahead of Q4 Inventory Cycle',
          summary:
              'Grid reserve buffers rose above five-year seasonal medians, keeping industrial manufacturing energy spreads contained.',
          source: 'Reuters Markets Desk',
          url: 'https://www.reuters.com/markets',
          impact: 'Low Impact',
          impactLevel: 'Low',
          impactScore: 4.9,
          confidencePercent: 84,
          trendPoints: [0.60, 0.54, 0.50, 0.46, 0.44, 0.42, 0.45],
          timeAgo: '6h ago',
          readDuration: '2 min read',
        ),
      ],
      recommendedActions: const [
        'Prepare concise talking points for the 10:00 AM Strategy Sync',
        'Analyze the impact of 2nm packaging breakthroughs on our compute budget',
        'Draft an executive summary of today\'s macro signals for the board',
        'Review talking points on unit economics for the 11:45 AM PE syndicate',
      ],
      economicEvents: const [],
    );
  }

  DateTime? _lastFetchTime;
  BriefingDigest? _cachedDigest;

  /// Fetches live RSS-aggregated signals from backend `GET /signals`.
  Future<List<IntelligenceSignal>> fetchRemoteSignals({
    bool forceRefresh = false,
  }) async {
    final baseBackend = _resolvedBackendBase();
    if (baseBackend.isEmpty) {
      throw StateError('Backend URL is not configured.');
    }

    final uri = Uri.parse(
      '$baseBackend/signals${forceRefresh ? '?refresh=true' : ''}',
    );
    final response = await _client.get(uri).timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw Exception('Signals backend returned HTTP ${response.statusCode}');
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final rawList = decoded['signals'] as List<dynamic>? ?? const [];
    final parsed = rawList
        .whereType<Map<String, dynamic>>()
        .map(IntelligenceSignal.fromJson)
        .where((s) => s.headline.isNotEmpty)
        .toList();

    if (parsed.isEmpty) {
      throw StateError('Signals feed returned empty results.');
    }
    return parsed;
  }

  /// Resolves signals from live backend `/signals`, saving successful responses to
  /// offline cache. Falls back to offline cache when disconnected or demo mock data
  /// with explicit [SignalsFetchResult.isDemoData] & error state when unavailable.
  Future<SignalsFetchResult> resolveSignals({
    bool forceRefresh = false,
    bool isOffline = false,
  }) async {
    if (isOffline) {
      final cached = await BriefingLocalCache.loadSignals();
      if (cached != null && cached.isNotEmpty) {
        return SignalsFetchResult(
          signals: cached,
          isFromOfflineCache: true,
          isDemoData: false,
        );
      }
      return SignalsFetchResult(
        signals: getExecutiveBriefing().signals,
        isDemoData: true,
        isFromOfflineCache: false,
      );
    }

    try {
      final liveSignals = await fetchRemoteSignals(forceRefresh: forceRefresh);
      await BriefingLocalCache.saveSignals(liveSignals);
      return SignalsFetchResult(
        signals: liveSignals,
        isDemoData: false,
        isFromOfflineCache: false,
      );
    } catch (_) {
      final cached = await BriefingLocalCache.loadSignals();
      if (cached != null && cached.isNotEmpty) {
        return SignalsFetchResult(
          signals: cached,
          isDemoData: false,
          isFromOfflineCache: true,
          errorMessage:
              'Unable to reach live signals feed. Showing last cached signals.',
        );
      }
      return SignalsFetchResult(
        signals: getExecutiveBriefing().signals,
        isDemoData: true,
        isFromOfflineCache: false,
        errorMessage:
            'Unable to reach live signals feed. Showing demo data.',
      );
    }
  }

  /// Fetches executive briefing with real live cryptocurrency/macro market quotes
  /// and economic calendar events (FOMC, CPI, NFP, GDP) backed by in-memory cache.
  Future<BriefingDigest> fetchLiveBriefing({bool forceRefresh = false}) async {
    final now = DateTime.now();
    if (!forceRefresh &&
        _cachedDigest != null &&
        _lastFetchTime != null &&
        now.difference(_lastFetchTime!).inSeconds < 15) {
      return _cachedDigest!;
    }

    final baseDigest = getExecutiveBriefing();
    List<MacroMarketItem>? liveMarkets;
    List<EconomicEventItem> liveEvents = const [];
    String? calendarError;
    bool calendarStale = false;
    String? calendarFetchedAt;

    final baseBackend = _resolvedBackendBase();

    if (baseBackend.isEmpty) {
      calendarError = 'CALENDAR_UNAVAILABLE';
    } else {
      // 1. Primary: Try HiTech FastAPI backend proxy (returns market quotes & economic calendar)
      try {
        final proxyUrl = Uri.parse('$baseBackend/v1/market/quotes${forceRefresh ? '?refresh=true' : ''}');
        final response = await _client.get(proxyUrl).timeout(const Duration(seconds: 4));
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          final rawList = data['markets'] as List<dynamic>?;
          if (rawList != null && rawList.isNotEmpty) {
            liveMarkets = rawList.map((item) {
              final m = item as Map<String, dynamic>;
              return MacroMarketItem(
                symbol: m['symbol'] as String? ?? '',
                name: m['name'] as String? ?? '',
                price: m['price'] as String? ?? '',
                changePercent: m['changePercent'] as String? ?? '',
                isPositive: m['isPositive'] as bool? ?? true,
                note: m['note'] as String? ?? 'Real-time Live Feed',
              );
            }).toList();
          }
        }
      } catch (_) {
        // Backend proxy quotes unreachable
      }

      // 1b. Fetch Economic Calendar from Backend
      try {
        final calUrl = Uri.parse(
          '$baseBackend/v1/market/economic-calendar${forceRefresh ? '?refresh=true' : ''}',
        );
        final calResp = await _client.get(calUrl).timeout(const Duration(seconds: 9));
        if (calResp.statusCode == 200) {
          final data = jsonDecode(calResp.body) as Map<String, dynamic>;
          final calStatus = data['status'] as String? ?? 'ok';
          final calErr = data['error'] as String?;
          calendarStale = data['stale'] == true;
          calendarFetchedAt = data['fetchedAt'] as String?;
          if (calStatus == 'error' || (calErr != null && calErr.isNotEmpty)) {
            calendarError = calErr ?? 'CALENDAR_UNAVAILABLE';
            liveEvents = const [];
          } else {
            final rawEvents = data['events'] as List<dynamic>? ?? const [];
            liveEvents = rawEvents
                .whereType<Map<String, dynamic>>()
                .map(EconomicEventItem.fromApiJson)
                .toList();
          }
        } else {
          calendarError = 'CALENDAR_UNAVAILABLE';
        }
      } catch (_) {
        calendarError = 'CALENDAR_UNAVAILABLE';
      }
    }

    // 2. Secondary fallback: Direct Binance Public Ticker (CORS-friendly for Web)
    if (liveMarkets == null || liveMarkets.isEmpty) {
      try {
        final binanceUrl = Uri.parse(
          'https://api.binance.com/api/v3/ticker/24hr?symbols=["BTCUSDT","ETHUSDT","PAXGUSDT"]',
        );
        final response = await _client.get(binanceUrl).timeout(const Duration(seconds: 4));
        if (response.statusCode == 200) {
          final list = jsonDecode(response.body) as List<dynamic>;
          final map = {for (var item in list) item['symbol']: item};

          liveMarkets = baseDigest.markets.map((m) {
            if (m.symbol == 'BITCOIN' && map.containsKey('BTCUSDT')) {
              final btc = map['BTCUSDT'];
              final p = double.tryParse(btc['lastPrice']?.toString() ?? '') ?? 0.0;
              final c = double.tryParse(btc['priceChangePercent']?.toString() ?? '') ?? 0.0;
              return MacroMarketItem(
                symbol: 'BITCOIN',
                name: 'Digital Reserve (Binance Live)',
                price: '\$${NumberFormat("#,##0.00", "en_US").format(p)}',
                changePercent: '${c >= 0 ? "+" : ""}${c.toStringAsFixed(2)}%',
                isPositive: c >= 0,
                note: 'Live spot ticker feed',
              );
            }
            if (m.symbol == 'ETHEREUM' && map.containsKey('ETHUSDT')) {
              final eth = map['ETHUSDT'];
              final p = double.tryParse(eth['lastPrice']?.toString() ?? '') ?? 0.0;
              final c = double.tryParse(eth['priceChangePercent']?.toString() ?? '') ?? 0.0;
              return MacroMarketItem(
                symbol: 'ETHEREUM',
                name: 'Smart Contracts (Binance Live)',
                price: '\$${NumberFormat("#,##0.00", "en_US").format(p)}',
                changePercent: '${c >= 0 ? "+" : ""}${c.toStringAsFixed(2)}%',
                isPositive: c >= 0,
                note: 'Live spot ticker feed',
              );
            }
            if (m.symbol.contains('GOLD') && map.containsKey('PAXGUSDT')) {
              final paxg = map['PAXGUSDT'];
              final p = double.tryParse(paxg['lastPrice']?.toString() ?? '') ?? 0.0;
              final c = double.tryParse(paxg['priceChangePercent']?.toString() ?? '') ?? 0.0;
              return MacroMarketItem(
                symbol: 'GOLD (XAU)',
                name: 'Physical Gold Spot (Live)',
                price: '\$${NumberFormat("#,##0.00", "en_US").format(p)}',
                changePercent: '${c >= 0 ? "+" : ""}${c.toStringAsFixed(2)}%',
                isPositive: c >= 0,
                note: 'Pax Gold 1:1 Spot Ounce',
              );
            }
            return m;
          }).toList();
        }
      } catch (_) {
        // Fallback gracefully
      }
    }

    final finalMarkets = (liveMarkets != null && liveMarkets.isNotEmpty)
        ? liveMarkets
        : baseDigest.markets;

    _cachedDigest = BriefingDigest(
      greeting: baseDigest.greeting,
      dateString: baseDigest.dateString,
      executiveSummary: baseDigest.executiveSummary,
      keyTakeaways: baseDigest.keyTakeaways,
      markets: finalMarkets,
      agenda: baseDigest.agenda,
      signals: baseDigest.signals,
      recommendedActions: baseDigest.recommendedActions,
      economicEvents: liveEvents,
      calendarError: calendarError,
      calendarStale: calendarStale,
      calendarFetchedAt: calendarFetchedAt,
    );
    _lastFetchTime = now;
    return _cachedDigest!;
  }

  /// Fetch filtered economic calendar feed from backend `/v1/market/economic-calendar`.
  Future<EconomicCalendarFetchResult> fetchEconomicCalendar({
    bool forceRefresh = false,
    Set<String> impacts = const {'High', 'Medium'},
    Set<String> currencies = const {},
    int? days = 7,
  }) async {
    final baseBackend = _resolvedBackendBase();
    if (baseBackend.isEmpty) {
      return const EconomicCalendarFetchResult(error: 'CALENDAR_UNAVAILABLE');
    }
    try {
      final params = <String, String>{};
      if (forceRefresh) params['refresh'] = 'true';
      if (impacts.isNotEmpty) {
        params['impact'] = impacts.map((i) => i.toLowerCase()).join(',');
      }
      if (currencies.isNotEmpty) {
        params['currency'] = currencies.map((c) => c.toUpperCase()).join(',');
      }
      if (days != null && days >= 0) {
        params['days'] = days.toString();
      }
      final uri = Uri.parse('$baseBackend/v1/market/economic-calendar')
          .replace(queryParameters: params.isEmpty ? null : params);
      final resp = await _client.get(uri).timeout(const Duration(seconds: 9));
      if (resp.statusCode != 200) {
        return const EconomicCalendarFetchResult(error: 'CALENDAR_UNAVAILABLE');
      }
      final data = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
      final calStatus = data['status'] as String? ?? 'ok';
      final calErr = data['error'] as String?;
      final stale = data['stale'] == true;
      final fetchedAt = data['fetchedAt'] as String?;
      if (calStatus == 'error' || (calErr != null && calErr.isNotEmpty)) {
        return EconomicCalendarFetchResult(
          events: const [],
          stale: stale,
          fetchedAt: fetchedAt,
          error: calErr ?? 'CALENDAR_UNAVAILABLE',
        );
      }
      final rawEvents = data['events'] as List<dynamic>? ?? const [];
      final events = rawEvents
          .whereType<Map<String, dynamic>>()
          .map(EconomicEventItem.fromApiJson)
          .toList();
      return EconomicCalendarFetchResult(
        events: events,
        stale: stale,
        fetchedAt: fetchedAt,
        error: null,
      );
    } catch (_) {
      return const EconomicCalendarFetchResult(error: 'CALENDAR_UNAVAILABLE');
    }
  }

  /// Fetch multi-asset market snapshot + deterministic mood from `/v1/market/snapshot`.
  Future<MarketSnapshotData?> fetchMarketSnapshot({bool forceRefresh = false}) async {
    final baseBackend = _resolvedBackendBase();
    if (baseBackend.isEmpty) return null;
    try {
      final uri = Uri.parse(
        '$baseBackend/v1/market/snapshot${forceRefresh ? '?refresh=true' : ''}',
      );
      final resp = await _client.get(uri).timeout(const Duration(seconds: 9));
      if (resp.statusCode != 200) return null;
      final data = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
      return MarketSnapshotData.fromJson(data);
    } catch (_) {
      return null;
    }
  }

  /// Fetch 10-min cached 5-line Hinglish AI brief from `/v1/market/brief`.
  Future<MarketBriefData?> fetchMarketBrief({bool forceRefresh = false}) async {
    final baseBackend = _resolvedBackendBase();
    if (baseBackend.isEmpty) return null;
    try {
      final uri = Uri.parse(
        '$baseBackend/v1/market/brief${forceRefresh ? '?refresh=true' : ''}',
      );
      final resp = await _client.get(uri).timeout(const Duration(seconds: 12));
      if (resp.statusCode == 200 || resp.statusCode == 503) {
        final data = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
        return MarketBriefData.fromJson(data);
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
