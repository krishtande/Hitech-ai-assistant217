import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/core/theme/app_theme.dart';
import 'package:hitech/features/briefing/data/briefing_repository.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/features/briefing/presentation/forex_calendar_screen.dart';
import 'package:hitech/features/briefing/presentation/widgets/macro_markets_strip.dart';
import 'package:hitech/features/briefing/presentation/widgets/market_pulse_bento_card.dart';
import 'package:hitech/features/briefing/presentation/widgets/market_snapshot_strip.dart';
import 'package:hitech/features/briefing/state/briefing_controller.dart';
import 'package:hitech/features/briefing/state/briefing_state.dart';
import 'package:hitech/features/chat/state/briefing_chat_context.dart';
import 'package:hitech/features/markets/data/markets_repository.dart';
import 'package:hitech/features/markets/models/market_quote.dart';
import 'package:hitech/features/markets/presentation/markets_screen.dart';
import 'package:hitech/features/markets/presentation/widgets/market_detail_sheet.dart';
import 'package:hitech/features/markets/presentation/widgets/sparkline_painter.dart';
import 'package:hitech/features/markets/state/markets_controller.dart';

class _FakeMarketHttpClient extends http.BaseClient {
  bool failQuotes = false;
  int quoteCalls = 0;
  final List<String> requestedHistoryRanges = [];
  StreamController<List<int>>? sseController;

  Map<String, Map<String, dynamic>> mockQuotes = {
    'BTC': {
      'symbol': 'BTC',
      'ticker': 'BTCUSDT',
      'name': 'Bitcoin',
      'category': 'crypto',
      'price': 98000.0,
      'displayPrice': '\$98,000.00',
      'change': 1200.0,
      'changePercent': 1.24,
      'dayHigh': 99200.0,
      'dayLow': 96400.0,
      'open': 96800.0,
      'prevClose': 96800.0,
      'asOfUtc': '2026-12-07T08:00:00Z',
      'asOfIst': '2026-12-07T13:30:00+05:30',
      'source': 'Binance WS',
      'delayedMinutes': 0,
      'marketState': 'LIVE',
    },
    'ETH': {
      'symbol': 'ETH',
      'ticker': 'ETHUSDT',
      'name': 'Ethereum',
      'category': 'crypto',
      'price': 3650.0,
      'displayPrice': '\$3,650.00',
      'change': -45.0,
      'changePercent': -1.22,
      'dayHigh': 3710.0,
      'dayLow': 3610.0,
      'open': 3695.0,
      'prevClose': 3695.0,
      'asOfUtc': '2026-12-07T08:00:00Z',
      'source': 'CoinGecko',
      'delayedMinutes': 15,
      'marketState': 'DELAYED',
      'attribution': 'Data provided by CoinGecko',
    },
    'BNB': {
      'symbol': 'BNB',
      'ticker': 'BNBUSDT',
      'name': 'BNB',
      'category': 'crypto',
      'price': 710.0,
      'displayPrice': '\$710.00',
      'change': 5.0,
      'changePercent': 0.71,
      'asOfUtc': '2026-12-07T08:00:00Z',
      'source': 'Yahoo Finance',
      'delayedMinutes': 0,
      'marketState': 'CLOSED',
    },
    'SOL': {
      'symbol': 'SOL',
      'ticker': 'SOLUSDT',
      'name': 'Solana',
      'category': 'crypto',
      'price': 220.0,
      'displayPrice': '\$220.00',
      'change': 2.0,
      'changePercent': 0.92,
      'asOfUtc': '2026-12-07T08:00:00Z',
      'source': 'Stale Feed',
      'delayedMinutes': 0,
      'marketState': 'STALE',
    },
    'USDINR': {
      'symbol': 'USDINR',
      'ticker': 'INR=X',
      'name': 'USD / INR',
      'category': 'forex',
      'price': 84.50,
      'displayPrice': '₹84.5000',
      'change': 0.18,
      'changePercent': 0.21,
      'dayHigh': 84.58,
      'dayLow': 84.32,
      'open': 84.34,
      'prevClose': 84.32,
      'asOfUtc': '2026-12-07T08:00:00Z',
      'source': 'Yahoo Finance',
      'delayedMinutes': 0,
      'marketState': 'LIVE',
    },
    'DXY': {
      'symbol': 'DXY',
      'ticker': 'DX-Y.NYB',
      'name': 'US Dollar Index',
      'category': 'indices',
      'price': 104.25,
      'displayPrice': '104.25',
      'change': -0.35,
      'changePercent': -0.33,
      'asOfUtc': '2026-12-07T08:00:00Z',
      'source': 'Yahoo Finance',
      'delayedMinutes': 0,
      'marketState': 'LIVE',
    },
    'EURUSD': {
      'symbol': 'EURUSD',
      'ticker': 'EURUSD=X',
      'name': 'EUR / USD',
      'category': 'forex',
      'price': 1.0842,
      'displayPrice': '1.0842',
      'change': 0.0040,
      'changePercent': 0.37,
      'asOfUtc': '2026-12-07T08:00:00Z',
      'source': 'Yahoo Finance',
      'delayedMinutes': 0,
      'marketState': 'LIVE',
    },
    'XAUUSD': {
      'symbol': 'XAUUSD',
      'ticker': 'GC=F',
      'name': 'Gold Spot',
      'category': 'commodities',
      'price': 2740.50,
      'displayPrice': '\$2,740.50',
      'change': 15.20,
      'changePercent': 0.56,
      'asOfUtc': '2026-12-07T08:00:00Z',
      'source': 'Yahoo Finance',
      'delayedMinutes': 0,
      'marketState': 'LIVE',
    },
    'NIFTY50': {
      'symbol': 'NIFTY50',
      'ticker': '^NSEI',
      'name': 'Nifty 50',
      'category': 'india',
      'price': 24680.0,
      'displayPrice': '₹24,680.00',
      'change': -95.0,
      'changePercent': -0.38,
      'asOfUtc': '2026-12-07T08:00:00Z',
      'source': 'Yahoo Finance',
      'delayedMinutes': 0,
      'marketState': 'CLOSED',
    },
    'VIX': {
      'symbol': 'VIX',
      'ticker': '^VIX',
      'name': 'CBOE VIX',
      'category': 'indices',
      'price': 14.20,
      'displayPrice': '14.20',
      'change': -0.80,
      'changePercent': -5.33,
      'asOfUtc': '2026-12-07T08:00:00Z',
      'source': 'Yahoo Finance',
      'delayedMinutes': 0,
      'marketState': 'LIVE',
    },
    'RELIANCE': {
      'symbol': 'RELIANCE',
      'ticker': 'RELIANCE.NS',
      'name': 'Reliance Industries Ltd',
      'category': 'india',
      'price': 1315.40,
      'displayPrice': '₹1,315.40',
      'change': 12.10,
      'changePercent': 0.93,
      'asOfUtc': '2026-12-07T08:00:00Z',
      'source': 'Yahoo Finance',
      'delayedMinutes': 0,
      'marketState': 'LIVE',
    },
    'AAPL': {
      'symbol': 'AAPL',
      'ticker': 'AAPL',
      'name': 'Apple Inc.',
      'category': 'us_stocks',
      'price': 242.10,
      'displayPrice': '\$242.10',
      'change': 1.85,
      'changePercent': 0.77,
      'asOfUtc': '2026-12-07T08:00:00Z',
      'source': 'Finnhub',
      'delayedMinutes': 0,
      'marketState': 'LIVE',
    },
    'TSLA': {
      'symbol': 'TSLA',
      'ticker': 'TSLA',
      'name': 'Tesla Inc.',
      'category': 'us_stocks',
      'price': 389.20,
      'displayPrice': '\$389.20',
      'change': 9.40,
      'changePercent': 2.47,
      'asOfUtc': '2026-12-07T08:00:00Z',
      'source': 'Finnhub',
      'delayedMinutes': 0,
      'marketState': 'LIVE',
    },
  };

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final path = request.url.path;

    if (path.endsWith('/v1/market/stream')) {
      sseController?.close();
      sseController = StreamController<List<int>>();
      return http.StreamedResponse(
        sseController!.stream,
        200,
        headers: {'content-type': 'text/event-stream'},
      );
    }

    if (path.endsWith('/v1/market/quote')) {
      quoteCalls += 1;
      if (failQuotes) {
        return http.StreamedResponse(
          Stream.value(utf8.encode(jsonEncode({'error': 'upstream_down'}))),
          503,
        );
      }
      final rawSyms = (request.url.queryParameters['symbols'] ?? '')
          .split(',')
          .map((s) => s.trim().toUpperCase())
          .where((s) => s.isNotEmpty)
          .toList();
      final list = <Map<String, dynamic>>[];
      for (final s in rawSyms) {
        final found = mockQuotes[s];
        if (found != null) {
          list.add(found);
        }
      }
      return http.StreamedResponse(
        Stream.value(
          utf8.encode(
            jsonEncode({
              'quotes': list,
              'notFound': <String>[],
              'unavailable': <String>[],
              'stale': false,
            }),
          ),
        ),
        200,
        headers: {'content-type': 'application/json'},
      );
    }

    if (path.endsWith('/v1/market/search')) {
      final q = request.url.queryParameters['q'] ?? '';
      return http.StreamedResponse(
        Stream.value(
          utf8.encode(
            jsonEncode({
              'query': q,
              'results': [
                {
                  'symbol': 'TSLA',
                  'name': 'Tesla Inc.',
                  'category': 'us_stocks',
                  'ticker': 'TSLA',
                  'exchange': 'NASDAQ',
                  'known': true,
                },
              ],
            }),
          ),
        ),
        200,
        headers: {'content-type': 'application/json'},
      );
    }

    if (path.endsWith('/v1/market/history')) {
      final sym = request.url.queryParameters['symbol'] ?? 'BTC';
      final rng = request.url.queryParameters['range'] ?? '1d';
      requestedHistoryRanges.add(rng);
      final base = (mockQuotes[sym]?['price'] as num?)?.toDouble() ?? 100.0;
      return http.StreamedResponse(
        Stream.value(
          utf8.encode(
            jsonEncode({
              'symbol': sym,
              'name': mockQuotes[sym]?['name'] ?? sym,
              'range': rng,
              'source': 'Yahoo Finance',
              'points': [
                {'timestamp': 1700000100, 'utc': '2026-12-07T06:00:00Z', 'ist': '11:30', 'close': base - 20},
                {'timestamp': 1700000400, 'utc': '2026-12-07T06:30:00Z', 'ist': '12:00', 'close': base - 5},
                {'timestamp': 1700000700, 'utc': '2026-12-07T07:00:00Z', 'ist': '12:30', 'close': base + 8},
                {'timestamp': 1700001000, 'utc': '2026-12-07T08:00:00Z', 'ist': '13:30', 'close': base},
              ],
            }),
          ),
        ),
        200,
        headers: {'content-type': 'application/json'},
      );
    }

    return http.StreamedResponse(Stream.value(utf8.encode('{}')), 404);
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Markets live data layer & controller', () {
    test('defines all 7 tabs, enforces >60s STALE rule, handles SSE flash, alerts, and polling fallback',
        () async {
      expect(
        MarketCategoryTab.values.map((t) => t.label).toList(),
        ['Crypto', 'Forex', 'Commodities', 'Indices', 'India', 'US Stocks', 'Watchlist'],
      );

      final now = DateTime.now();
      final staleCheckQuote = LiveMarketQuote.fromJson(
        const {
          'symbol': 'BTC',
          'price': 98000.0,
          'displayPrice': '\$98,000.00',
          'asOfUtc': '2026-12-07T08:00:00Z',
          'source': 'Binance WS',
          'marketState': 'LIVE',
        },
        now: now.subtract(const Duration(seconds: 65)),
      );
      expect(staleCheckQuote.effectiveState(now), MarketQuoteState.stale);
      expect(MarketQuoteState.stale.badgeText(0), 'STALE');
      expect(MarketQuoteState.delayed.badgeText(15), 'DELAYED (15 min)');
      expect(MarketQuoteState.closed.badgeText(0), 'CLOSED');
      expect(MarketQuoteState.live.badgeText(0), 'LIVE');
      expect(staleCheckQuote.asOfIstClock, '13:30:00 IST');

      final client = _FakeMarketHttpClient();
      final repo = MarketsRepository(backendUrl: 'http://127.0.0.1:8000', client: client);
      final notifications = <({int id, String title, String body})>[];

      final controller = MarketsController(
        repo,
        autoStart: false,
        pollInterval: const Duration(milliseconds: 40),
        notifyOverride: (id, title, body) async {
          notifications.add((id: id, title: title, body: body));
        },
      );

      await controller.loadAllActivePrices();
      expect(controller.state.quotesBySymbol['BTC']?.price, 98000.0);

      // Register Price Alert above 99,200
      await controller.addPriceAlert(
        symbol: 'BTC',
        condition: 'above',
        targetPrice: 99200.0,
      );

      controller.startLiveStream();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(client.sseController, isNotNull);

      // Emit up tick via SSE -> flash UP & triggers above alert
      final upTick = jsonEncode({
        'symbol': 'BTC',
        'name': 'Bitcoin',
        'price': 99500.0,
        'displayPrice': '\$99,500.00',
        'change': 2700.0,
        'changePercent': 2.79,
        'asOfUtc': '2026-12-07T08:01:00Z',
        'source': 'Binance WS',
        'marketState': 'LIVE',
      });
      client.sseController!.add(utf8.encode('event: quote\ndata: $upTick\n\n'));
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(controller.state.quotesBySymbol['BTC']?.price, 99500.0);
      expect(controller.state.flashBySymbol['BTC'], PriceFlashDirection.up);
      expect(notifications.length, 1);
      expect(notifications.first.title, 'Price Alert: BTC');
      expect(controller.state.lastTriggeredAlertMessage, contains('BTC crossed above 99200.0'));

      // Emit down tick -> flash DOWN
      final downTick = jsonEncode({
        'symbol': 'BTC',
        'name': 'Bitcoin',
        'price': 99100.0,
        'displayPrice': '\$99,100.00',
        'change': 2300.0,
        'changePercent': 2.38,
        'asOfUtc': '2026-12-07T08:02:00Z',
        'source': 'Binance WS',
        'marketState': 'LIVE',
      });
      client.sseController!.add(utf8.encode('event: quote\ndata: $downTick\n\n'));
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(controller.state.flashBySymbol['BTC'], PriceFlashDirection.down);

      // Simulate SSE drop -> enters polling fallback and polls REST quotes
      final callsBeforeDrop = client.quoteCalls;
      client.mockQuotes['BTC'] = {
        ...client.mockQuotes['BTC']!,
        'price': 99888.0,
        'displayPrice': '\$99,888.00',
      };
      client.sseController!.addError(Exception('sse dropped'));
      await Future<void>.delayed(const Duration(milliseconds: 110));

      expect(controller.state.isPollingFallback, isTrue);
      expect(client.quoteCalls, greaterThan(callsBeforeDrop));
      expect(controller.state.quotesBySymbol['BTC']?.price, 99888.0);

      controller.dispose();
      await client.sseController?.close();
    });
  });

  group('MarketsScreen, DetailSheet, Dashboard & Forex integration', () {
    testWidgets(
        'renders 7 tabs, badges, sparkline, search+watchlist, detail sheet 1D/1W/1M, Ask HiTech, and retry error state',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 900));
      final client = _FakeMarketHttpClient();
      final repo = MarketsRepository(backendUrl: 'http://127.0.0.1:8000', client: client);
      late MarketsController ctrl;

      final container = ProviderContainer(
        overrides: [
          marketsRepositoryProvider.overrideWithValue(repo),
          marketsControllerProvider.overrideWith((ref) {
            ctrl = MarketsController(repo, autoStart: false);
            return ctrl;
          }),
        ],
      );

      await tester.runAsync(() async {
        await container.read(marketsControllerProvider.notifier).loadAllActivePrices();
      });

      final router = GoRouter(
        initialLocation: '/markets',
        routes: [
          GoRoute(
            path: '/markets',
            builder: (_, __) => const Scaffold(body: MarketsScreen()),
          ),
          GoRoute(
            path: '/chat',
            builder: (_, __) => const Scaffold(body: Center(child: Text('ChatRoute'))),
          ),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: AppTheme.darkTheme,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify all 7 category tabs
      expect(find.byKey(const Key('markets_tab_crypto')), findsOneWidget);
      expect(find.byKey(const Key('markets_tab_forex')), findsOneWidget);
      expect(find.byKey(const Key('markets_tab_commodities')), findsOneWidget);
      expect(find.byKey(const Key('markets_tab_indices')), findsOneWidget);
      expect(find.byKey(const Key('markets_tab_india')), findsOneWidget);
      expect(find.byKey(const Key('markets_tab_usStocks')), findsOneWidget);
      expect(find.byKey(const Key('markets_tab_watchlist')), findsOneWidget);

      // Verify Crypto tab rows, sparklines, and LIVE/DELAYED/CLOSED/STALE badges
      expect(find.text('BTC'), findsOneWidget);
      expect(find.text('Bitcoin'), findsOneWidget);
      expect(find.text('\$98,000.00'), findsOneWidget);
      expect(find.byType(MarketSparkline), findsWidgets);
      expect(find.text('LIVE'), findsWidgets);
      expect(find.text('DELAYED (15 min)'), findsOneWidget);
      expect(find.text('CLOSED'), findsOneWidget);
      expect(find.text('STALE'), findsOneWidget);

      // Search & Add new symbol ('TSLA') to Watchlist
      await tester.enterText(find.byKey(const Key('markets_search_field')), 'tesla');
      await tester.tap(find.byKey(const Key('markets_search_submit')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pumpAndSettle();
      expect(find.text('TSLA · Tesla Inc.'), findsOneWidget);

      await tester.tap(find.text('Watchlist').last);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pumpAndSettle();
      expect(find.text('Watchlist (7)'), findsOneWidget);
      expect(container.read(marketsControllerProvider).watchlist, contains('TSLA'));

      // Switch to India tab & verify
      await tester.tap(find.byKey(const Key('markets_tab_india')));
      await tester.pumpAndSettle();
      expect(find.text('NIFTY50'), findsOneWidget);
      expect(find.text('₹24,680.00'), findsOneWidget);

      // Back to Crypto -> tap BTC row to open MarketDetailSheet
      await tester.tap(find.byKey(const Key('markets_tab_crypto')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('market_row_BTC')));
      await tester.pumpAndSettle();

      expect(find.byType(MarketDetailSheet), findsOneWidget);
      expect(find.text('Day Range'), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);
      expect(find.text('Previous Close'), findsOneWidget);
      expect(find.text('Source'), findsOneWidget);
      expect(find.text('As Of (IST)'), findsOneWidget);
      expect(find.textContaining('13:30:00 IST'), findsWidgets);

      // Switch chart range 1D -> 1W -> 1M
      await tester.tap(find.byKey(const Key('market_chart_range_1W')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('market_chart_range_1M')));
      await tester.pumpAndSettle();
      expect(client.requestedHistoryRanges, containsAll(<String>['1d', '5d', '1mo']));

      // Tap 'Ask HiTech about this' -> attaches symbol + current price & routes to /chat
      await tester.ensureVisible(find.byKey(const Key('ask_hitech_market_button')));
      await tester.tap(find.byKey(const Key('ask_hitech_market_button')));
      await tester.pumpAndSettle();

      final chatCtx = container.read(activeBriefingContextProvider);
      final chatDraft = container.read(pendingChatDraftProvider);
      expect(chatCtx?.marketSnapshot, contains('BTC'));
      expect(chatCtx?.marketSnapshot, contains('\$98,000.00'));
      expect(chatDraft, contains('\$98,000.00'));
      expect(find.text('ChatRoute'), findsOneWidget);

      // Navigate back and verify backend unreachable shows 'Live prices unavailable' + Retry
      router.go('/markets');
      await tester.pumpAndSettle();
      client.failQuotes = true;
      await tester.runAsync(() => ctrl.loadAllActivePrices());
      await tester.pumpAndSettle();

      expect(find.text('Live prices unavailable'), findsOneWidget);
      expect(find.byKey(const Key('markets_retry_button')), findsOneWidget);

      client.failQuotes = false;
      await tester.tap(find.byKey(const Key('markets_retry_button')));
      await tester.pumpAndSettle();
      expect(find.text('\$98,000.00'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      container.dispose();
    });

    testWidgets('shared marketsControllerProvider matches across Dashboard cards and Forex MarketSnapshotStrip',
        (tester) async {
      final client = _FakeMarketHttpClient();
      final repo = MarketsRepository(backendUrl: 'http://127.0.0.1:8000', client: client);
      final container = ProviderContainer(
        overrides: [
          marketsRepositoryProvider.overrideWithValue(repo),
          marketsControllerProvider.overrideWith(
            (ref) => MarketsController(repo, autoStart: false),
          ),
        ],
      );

      await tester.runAsync(() async {
        await container.read(marketsControllerProvider.notifier).loadAllActivePrices();
      });

      final quotes = container.read(marketsControllerProvider).quotesBySymbol;
      final dashItems = [
        MacroMarketItem(
          symbol: quotes['BTC']!.symbol,
          name: quotes['BTC']!.name,
          price: quotes['BTC']!.displayPrice,
          changePercent: quotes['BTC']!.formattedChangePercent,
          isPositive: true,
          note: quotes['BTC']!.source,
        ),
        MacroMarketItem(
          symbol: quotes['USDINR']!.symbol,
          name: quotes['USDINR']!.name,
          price: quotes['USDINR']!.displayPrice,
          changePercent: quotes['USDINR']!.formattedChangePercent,
          isPositive: true,
          note: quotes['USDINR']!.source,
        ),
      ];

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    MacroMarketsStrip(
                      markets: dashItems,
                      isDemoData: false,
                    ),
                    MarketPulseBentoCard(
                      markets: dashItems,
                      isDemoData: false,
                    ),
                    MarketSnapshotStrip(
                      snapshot: null,
                      liveQuotesBySymbol: quotes,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      // Exact live prices shared between Dashboard strip and Forex snapshot strip
      expect(find.text('\$98,000.00'), findsOneWidget);
      expect(find.text('₹84.5000'), findsNWidgets(2));
      expect(find.text('\$2,740.50'), findsOneWidget);
      expect(find.text('₹24,680.00'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();

      // Verify unavailable + Retry on Dashboard, MarketSnapshotStrip, and ForexCalendarScreen
      var dashRetried = false;
      var stripRetried = false;
      final emptyBriefingRepo = BriefingRepository(backendUrl: '');
      final emptyBriefingCtrl = _FixedBriefingController(
        const BriefingState(
          status: BriefingStatus.ready,
          digest: BriefingDigest(
            greeting: 'Hi',
            dateString: 'Today',
            executiveSummary: '',
            keyTakeaways: [],
            markets: [],
            agenda: [],
            signals: [],
            recommendedActions: [],
            economicEvents: [],
          ),
        ),
        emptyBriefingRepo,
      );
      final sharedContainer = ProviderContainer(
        overrides: [
          briefingControllerProvider.overrideWith((_) => emptyBriefingCtrl),
          marketsRepositoryProvider.overrideWithValue(repo),
          marketsControllerProvider.overrideWith(
            (ref) => MarketsController(repo, autoStart: false),
          ),
        ],
      );
      await tester.runAsync(() async {
        await sharedContainer.read(marketsControllerProvider.notifier).loadAllActivePrices();
      });

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: sharedContainer,
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(body: ForexCalendarScreen()),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      // ForexCalendarScreen pulls live USDINR / Gold / Nifty directly from shared marketsControllerProvider
      expect(find.text('₹84.5000'), findsOneWidget);
      expect(find.text('\$2,740.50'), findsOneWidget);
      expect(find.text('₹24,680.00'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: Column(
              children: [
                MacroMarketsStrip(
                  markets: const [],
                  errorMessage: 'Live prices unavailable',
                  onRetry: () => dashRetried = true,
                ),
                MarketSnapshotStrip(
                  snapshot: null,
                  liveQuotesBySymbol: const {},
                  error: 'Live prices unavailable',
                  onRetry: () => stripRetried = true,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('Live prices unavailable'), findsNWidgets(2));
      await tester.tap(find.byKey(const Key('macro_markets_retry_button')));
      await tester.tap(find.byKey(const Key('snapshot_strip_retry_button')));
      expect(dashRetried, isTrue);
      expect(stripRetried, isTrue);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      sharedContainer.dispose();
      container.dispose();
    });
  });
}

class _FixedBriefingController extends BriefingController {
  _FixedBriefingController(BriefingState initial, BriefingRepository repo)
      : super(repo) {
    state = initial;
  }

  @override
  Future<void> loadBriefing() async {}

  @override
  Future<void> refreshBriefing({bool userInitiated = false}) async {}
}
