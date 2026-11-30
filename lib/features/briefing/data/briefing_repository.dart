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
      economicEvents: const [
        EconomicEventItem(
          id: 'ev-1',
          title: 'US CB Consumer Confidence & JOLTS Job Openings',
          category: 'EMPLOYMENT',
          country: 'USD',
          currency: 'USD',
          flag: '🇺🇸',
          impact: 'High',
          date: '2026-10-28',
          time: '10:00 AM EDT (07:30 PM IST)',
          isoDatetime: '2026-10-28T10:00:00-04:00',
          forecast: '100.8',
          previous: '98.7',
          actual: '101.4',
          horizon: 'TODAY',
          source: 'The Conference Board & US BLS',
          affectedPairs: ['EUR/USD', 'USD/JPY', 'Gold (XAU)'],
          note: 'Conference Board consumer sentiment index & US job openings velocity',
          whyItMatters: 'Consumer confidence drives 70% of US GDP consumption; strong readings signal sustained retail demand.',
          bullishScenario: 'Actual > Forecast reinforces Fed rate-hold patience; USD gains against EUR & GBP.',
          bearishScenario: 'Sharp drop under 98 accelerates rate cut expectations; Gold and Equities rally.',
        ),
        EconomicEventItem(
          id: 'ev-2',
          title: 'US Advance GDP (Q3 Annualized Growth)',
          category: 'GDP',
          country: 'USD',
          currency: 'USD',
          flag: '🇺🇸',
          impact: 'High',
          date: '2026-10-29',
          time: '08:30 AM EDT (06:00 PM IST)',
          isoDatetime: '2026-10-29T08:30:00-04:00',
          forecast: '2.8%',
          previous: '3.0%',
          actual: '--',
          horizon: 'TOMORROW',
          source: 'Bureau of Economic Analysis (BEA)',
          affectedPairs: ['USD/JPY', 'EUR/USD', 'S&P 500'],
          note: 'Bureau of Economic Analysis comprehensive Q3 economic output report',
          whyItMatters: 'First estimate of quarterly economic expansion; defines sovereign growth trajectory.',
          bullishScenario: 'GDP > 3.0% signals exceptional US economic resilience; strengthens USD index (DXY).',
          bearishScenario: 'GDP < 2.5% ignites recession debate; yields pull back sharply.',
        ),
        EconomicEventItem(
          id: 'ev-3',
          title: 'US Core PCE Price Index MoM/YoY',
          category: 'CPI',
          country: 'USD',
          currency: 'USD',
          flag: '🇺🇸',
          impact: 'High',
          date: '2026-10-30',
          time: '08:30 AM EDT (06:00 PM IST)',
          isoDatetime: '2026-10-30T08:30:00-04:00',
          forecast: '2.7% YoY',
          previous: '2.7% YoY',
          actual: '--',
          horizon: 'THIS_WEEK',
          source: 'Bureau of Economic Analysis (BEA)',
          affectedPairs: ['EUR/USD', 'USD/CHF', 'Gold'],
          note: 'Federal Reserve primary targeted inflation metric excluding volatile food & energy',
          whyItMatters: 'The Fed officially targets 2.0% Core PCE as its governing inflation benchmark.',
          bullishScenario: 'Core PCE >= 2.9% signals persistent inflation; delays upcoming rate cuts.',
          bearishScenario: 'Core PCE <= 2.5% provides green light for aggressive Fed policy easing.',
        ),
        EconomicEventItem(
          id: 'ev-4',
          title: 'ECB Main Refinancing Rate Decision & Press Conference',
          category: 'CENTRAL BANK',
          country: 'EUR',
          currency: 'EUR',
          flag: '🇪🇺',
          impact: 'High',
          date: '2026-10-31',
          time: '09:15 AM EDT (06:45 PM IST)',
          isoDatetime: '2026-10-31T09:15:00-04:00',
          forecast: '3.25%',
          previous: '3.40%',
          actual: '--',
          hasLiveStream: true,
          horizon: 'THIS_WEEK',
          source: 'European Central Bank (ECB)',
          affectedPairs: ['EUR/USD', 'EUR/GBP', 'EUR/JPY'],
          note: 'Christine Lagarde policy address & European monetary easing corridor',
          whyItMatters: 'Determines the baseline borrowing cost across all 20 Eurozone member states.',
          bullishScenario: 'Hawkish pause or cautious guidance lifts EUR/USD towards 1.10.',
          bearishScenario: 'Dovish 50 bps cut or growth downgrade pushes EUR lower against USD.',
        ),
        EconomicEventItem(
          id: 'ev-5',
          title: 'FOMC Interest Rate Decision & Policy Statement',
          category: 'FOMC',
          country: 'USD',
          currency: 'USD',
          flag: '🇺🇸',
          impact: 'High',
          date: '2026-11-04',
          time: '02:00 PM EST (11:30 PM IST)',
          isoDatetime: '2026-11-04T14:00:00-05:00',
          forecast: '4.75%',
          previous: '5.00%',
          actual: '--',
          horizon: 'NEXT_WEEK',
          source: 'Federal Reserve Board of Governors',
          affectedPairs: ['EUR/USD', 'USD/JPY', 'Gold', 'Bitcoin'],
          note: 'Federal Reserve benchmark Fed Funds corridor decision & policy statement release',
          whyItMatters: 'The most influential monetary policy release globally; dictates worldwide liquidity.',
          bullishScenario: 'Rates held or hawkish 25 bps cut with cautious statement rallies USD.',
          bearishScenario: 'Jumbo 50 bps cut triggers massive global equity and crypto liquidity inflows.',
        ),
        EconomicEventItem(
          id: 'ev-6',
          title: 'FOMC Press Conference — Fed Chair Live Address',
          category: 'FOMC',
          country: 'USD',
          currency: 'USD',
          flag: '🇺🇸',
          impact: 'High',
          date: '2026-11-04',
          time: '02:30 PM EST (12:00 AM IST)',
          isoDatetime: '2026-11-04T14:30:00-05:00',
          forecast: 'Live Stream',
          previous: 'Neutral',
          actual: '--',
          hasLiveStream: true,
          horizon: 'NEXT_WEEK',
          source: 'Federal Reserve Live Webcast',
          affectedPairs: ['EUR/USD', 'USD/JPY', 'NASDAQ', 'Gold'],
          note: 'Live 45-minute Q&A with Fed Chair Jerome Powell on inflation path & labor balance',
          whyItMatters: 'Press conference tone frequently reverses initial 02:00 PM algorithmic knee-jerk moves.',
          bullishScenario: 'Powell highlights strong labor resilience and patience; USD surges.',
          bearishScenario: 'Powell hints at neutral rate proximity and downside employment risks; risk rally.',
        ),
        EconomicEventItem(
          id: 'ev-7',
          title: 'Bank of England (BoE) Official Bank Rate & Minutes',
          category: 'CENTRAL BANK',
          country: 'GBP',
          currency: 'GBP',
          flag: '🇬🇧',
          impact: 'High',
          date: '2026-11-05',
          time: '07:00 AM EST (04:30 PM IST)',
          isoDatetime: '2026-11-05T07:00:00-05:00',
          forecast: '4.75%',
          previous: '5.00%',
          actual: '--',
          horizon: 'NEXT_WEEK',
          source: 'Bank of England Monetary Policy Committee (MPC)',
          affectedPairs: ['GBP/USD', 'EUR/GBP', 'FTSE 100'],
          note: 'BoE MPC voting split (e.g. 8-1 vs 5-4) & UK inflation outlook report',
          whyItMatters: 'Governs Sterling credit spreads and UK sovereign gilt bond benchmarks.',
          bullishScenario: 'Close vote split (hawkish hold) drives GBP/USD momentum above 1.31.',
          bearishScenario: 'Unanimous rate cut accelerates Sterling sell-off toward support.',
        ),
        EconomicEventItem(
          id: 'ev-8',
          title: 'US Non-Farm Payrolls (NFP) & Unemployment Rate',
          category: 'NFP',
          country: 'USD',
          currency: 'USD',
          flag: '🇺🇸',
          impact: 'High',
          date: '2026-11-06',
          time: '08:30 AM EST (07:00 PM IST)',
          isoDatetime: '2026-11-06T08:30:00-05:00',
          forecast: '+160K / 4.1%',
          previous: '+254K / 4.1%',
          actual: '--',
          horizon: 'NEXT_WEEK',
          source: 'Bureau of Labor Statistics (BLS)',
          affectedPairs: ['EUR/USD', 'USD/JPY', 'Gold', 'S&P 500'],
          note: 'Bureau of Labor Statistics marquee monthly employment and wage growth census',
          whyItMatters: 'Defines the health of the US labor market, influencing Fed dual-mandate decisions.',
          bullishScenario: 'NFP > 200K + Wage Growth > 0.4% MoM strengthens USD and boosts Treasury yields.',
          bearishScenario: 'NFP < 120K triggers sharp USD sell-off and sovereign bond rally.',
        ),
        EconomicEventItem(
          id: 'ev-9',
          title: 'Bank of Japan (BoJ) Policy Rate & Outlook',
          category: 'CENTRAL BANK',
          country: 'JPY',
          currency: 'JPY',
          flag: '🇯🇵',
          impact: 'High',
          date: '2026-11-07',
          time: '11:00 PM EST (08:30 AM IST)',
          isoDatetime: '2026-11-07T23:00:00-05:00',
          forecast: '0.50%',
          previous: '0.25%',
          actual: '--',
          hasLiveStream: true,
          horizon: 'NEXT_WEEK',
          source: 'Bank of Japan (Governor Ueda)',
          affectedPairs: ['USD/JPY', 'EUR/JPY', 'Nikkei 225'],
          note: 'Yen carry-trade bellwether; policy normalization and quarterly inflation forecast',
          whyItMatters: 'Shifts in BoJ interest rates trigger massive global Yen carry-trade unwinding.',
          bullishScenario: 'Rate hike to 0.50% causes swift Yen appreciation; USD/JPY drops toward 145.',
          bearishScenario: 'BoJ pauses with dovish language; USD/JPY rallies back to 153+.',
        ),
        EconomicEventItem(
          id: 'ev-10',
          title: 'Reserve Bank of India (RBI) MPC Repo Rate Decision',
          category: 'CENTRAL BANK',
          country: 'INR',
          currency: 'INR',
          flag: '🇮🇳',
          impact: 'High',
          date: '2026-11-10',
          time: '12:30 AM EST (10:00 AM IST)',
          isoDatetime: '2026-11-10T10:00:00+05:30',
          forecast: '6.25%',
          previous: '6.50%',
          actual: '--',
          hasLiveStream: true,
          horizon: 'NEXT_WEEK',
          source: 'Reserve Bank of India (RBI Governor Address)',
          affectedPairs: ['USD/INR', 'NIFTY 50', 'SENSEX'],
          note: 'RBI Governor live policy address, neutral stance shift & liquidity guidance',
          whyItMatters: 'Dictates Indian sovereign borrowing yields and foreign institutional equity flows.',
          bullishScenario: 'Supportive rate cut with growth optimism drives NIFTY to record highs; INR stabilizes.',
          bearishScenario: 'Prolonged high food inflation rhetoric delays rate cuts; bond yields spike.',
        ),
        EconomicEventItem(
          id: 'ev-11',
          title: 'US CPI Inflation Rate (Headline & Core MoM/YoY)',
          category: 'CPI',
          country: 'USD',
          currency: 'USD',
          flag: '🇺🇸',
          impact: 'High',
          date: '2026-11-12',
          time: '08:30 AM EST (07:00 PM IST)',
          isoDatetime: '2026-11-12T08:30:00-05:00',
          forecast: '2.5% YoY',
          previous: '2.4% YoY',
          actual: '--',
          horizon: 'NEXT_WEEK',
          source: 'Bureau of Labor Statistics (BLS)',
          affectedPairs: ['EUR/USD', 'USD/JPY', 'Gold', 'NASDAQ'],
          note: 'Official US Consumer Price Index; marquee monthly retail inflation release',
          whyItMatters: 'CPI directly shapes market expectations for subsequent FOMC meetings.',
          bullishScenario: 'CPI hotter than expected (e.g. 2.7%) pushes Treasury yields higher; USD rallies.',
          bearishScenario: 'CPI cools below 2.4%; Gold rallies past \$4,050/oz; USD softens.',
        ),
        EconomicEventItem(
          id: 'ev-12',
          title: 'Eurozone Harmonised CPI Inflation (Flash YoY)',
          category: 'CPI',
          country: 'EUR',
          currency: 'EUR',
          flag: '🇪🇺',
          impact: 'Medium',
          date: '2026-11-14',
          time: '05:00 AM EST (02:30 PM IST)',
          isoDatetime: '2026-11-14T05:00:00-05:00',
          forecast: '1.9% YoY',
          previous: '1.8% YoY',
          actual: '--',
          horizon: 'NEXT_WEEK',
          source: 'Eurostat (European Union)',
          affectedPairs: ['EUR/USD', 'EUR/GBP', 'DAX 40'],
          note: 'Eurostat preliminary estimate across major economies (Germany, France, Italy)',
          whyItMatters: 'Confirms whether Eurozone inflation remains anchored beneath the 2.0% target.',
          bullishScenario: 'Inflation sticky at 2.1%+ reduces probability of consecutive ECB cuts; EUR stabilizes.',
          bearishScenario: 'Sub-1.8% print confirms disinflation; ECB greenlights faster cuts.',
        ),
        EconomicEventItem(
          id: 'ev-13',
          title: 'Reserve Bank of Australia (RBA) Cash Rate Decision',
          category: 'CENTRAL BANK',
          country: 'AUD',
          currency: 'AUD',
          flag: '🇦🇺',
          impact: 'High',
          date: '2026-11-18',
          time: '10:30 PM EST (09:00 AM IST)',
          isoDatetime: '2026-11-18T22:30:00-05:00',
          forecast: '4.10%',
          previous: '4.35%',
          actual: '--',
          horizon: 'NEXT_WEEK',
          source: 'Reserve Bank of Australia (RBA Statement)',
          affectedPairs: ['AUD/USD', 'AUD/JPY', 'AUD/NZD'],
          note: 'RBA Governor Michele Bullock statement & economic outlook',
          whyItMatters: 'Key high-yielding commodity currency benchmark tied to Asia-Pacific trade velocity.',
          bullishScenario: 'Hawkish hold on inflation concerns drives AUD/USD higher.',
          bearishScenario: 'Dovish guidance leads to AUD depreciation against USD and Yen.',
        ),
        EconomicEventItem(
          id: 'ev-14',
          title: 'FOMC Rate Decision, Dot Plot & Economic Projections',
          category: 'FOMC',
          country: 'USD',
          currency: 'USD',
          flag: '🇺🇸',
          impact: 'High',
          date: '2026-12-16',
          time: '02:00 PM EST (12:30 AM IST)',
          isoDatetime: '2026-12-16T14:00:00-05:00',
          forecast: '4.50%',
          previous: '4.75%',
          actual: '--',
          hasLiveStream: true,
          horizon: 'NEXT_WEEK',
          source: 'Federal Reserve Board of Governors',
          affectedPairs: ['EUR/USD', 'USD/JPY', 'Gold', 'Bitcoin'],
          note: 'Year-end interest rate dot plot & FOMC 2027 forecasts summary (SEP)',
          whyItMatters: 'Dot plot reveals every Fed governor’s projected interest rate endpoint for 2027-2028.',
          bullishScenario: 'Dot plot shows fewer cuts for 2027; long-term yield curve steepens; USD gains.',
          bearishScenario: 'Dovish dot plot with lower terminal rate unleashes massive year-end risk rally.',
        ),
      ],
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
    List<EconomicEventItem>? liveEvents;

    final baseBackend = _resolvedBackendBase();

    if (baseBackend.isNotEmpty) {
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
        final calUrl = Uri.parse('$baseBackend/v1/market/economic-calendar${forceRefresh ? '?refresh=true' : ''}');
        final calResp = await _client.get(calUrl).timeout(const Duration(seconds: 4));
        if (calResp.statusCode == 200) {
          final data = jsonDecode(calResp.body) as Map<String, dynamic>;
          final rawEvents = data['events'] as List<dynamic>?;
          if (rawEvents != null && rawEvents.isNotEmpty) {
            liveEvents = rawEvents.map((item) {
              final e = item as Map<String, dynamic>;
              return EconomicEventItem(
                id: e['id'] as String? ?? 'ev-${rawEvents.indexOf(item)}',
                title: e['title'] as String? ?? '',
                category: e['category'] as String? ?? 'EVENT',
                country: e['country'] as String? ?? 'USD',
                impact: e['impact'] as String? ?? 'High',
                date: e['date'] as String? ?? '',
                time: e['time'] as String? ?? '',
                isoDatetime: e['isoDatetime'] as String? ?? '',
                forecast: e['forecast'] as String? ?? '--',
                previous: e['previous'] as String? ?? '--',
                note: e['note'] as String? ?? 'Live Verified Release',
              );
            }).toList();
          }
        }
      } catch (_) {
        // Backend proxy calendar unreachable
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

    final finalEvents = (liveEvents != null && liveEvents.isNotEmpty)
        ? liveEvents
        : baseDigest.economicEvents;

    _cachedDigest = BriefingDigest(
      greeting: baseDigest.greeting,
      dateString: baseDigest.dateString,
      executiveSummary: baseDigest.executiveSummary,
      keyTakeaways: baseDigest.keyTakeaways,
      markets: finalMarkets,
      agenda: baseDigest.agenda,
      signals: baseDigest.signals,
      recommendedActions: baseDigest.recommendedActions,
      economicEvents: finalEvents,
    );
    _lastFetchTime = now;
    return _cachedDigest!;
  }
}
