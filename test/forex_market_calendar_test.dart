import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/core/theme/app_theme.dart';
import 'package:hitech/features/briefing/data/briefing_repository.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/features/briefing/presentation/forex_calendar_screen.dart';
import 'package:hitech/features/briefing/presentation/widgets/calendar_status_widgets.dart';
import 'package:hitech/features/briefing/presentation/widgets/economic_calendar_helpers.dart';
import 'package:hitech/features/briefing/presentation/widgets/forex_market_calendar_card.dart';
import 'package:hitech/features/briefing/presentation/widgets/market_mood_brief_card.dart';
import 'package:hitech/features/briefing/presentation/widgets/market_snapshot_strip.dart';
import 'package:hitech/features/briefing/presentation/widgets/next_big_event_card.dart';
import 'package:hitech/features/briefing/state/briefing_controller.dart';
import 'package:hitech/features/briefing/state/briefing_state.dart';
import 'package:hitech/features/chat/state/briefing_chat_context.dart';

class _TestBriefingController extends BriefingController {
  _TestBriefingController(BriefingState initialState, BriefingRepository repo)
      : super(repo) {
    state = initialState;
  }

  @override
  void loadBriefing() {
    // Skip initial periodic timer in headless widget tests.
  }

  @override
  Future<void> refreshBriefing({bool userInitiated = false}) async {
    // No-op stub for pull-to-refresh / retry assertions.
  }
}

List<EconomicEventItem> _buildMixedEvents(DateTime nowUtc) {
  final in2h = nowUtc.add(const Duration(hours: 2));
  final tomorrow = nowUtc.add(const Duration(days: 1, hours: 4));
  final ago1h = nowUtc.subtract(const Duration(hours: 1));
  final in12d = nowUtc.add(const Duration(days: 12));

  return [
    EconomicEventItem.fromApiJson({
      'id': 'ev-high-1',
      'title': 'US CPI y/y',
      'currency': 'USD',
      'impact': 'High',
      'utcDatetime': in2h.toIso8601String(),
      'istDatetime': in2h.add(const Duration(hours: 5, minutes: 30)).toIso8601String(),
      'forecast': '2.7%',
      'previous': '2.6%',
      'actual': null,
      'status': 'upcoming',
      'minutesToEvent': 120,
      'category': 'CPI',
      'latestReleased': {'value': '2.62% YoY', 'period': '2026-10-01'},
    }),
    EconomicEventItem.fromApiJson({
      'id': 'ev-med-released',
      'title': 'RBI Interest Rate Decision',
      'currency': 'INR',
      'impact': 'Medium',
      'utcDatetime': ago1h.toIso8601String(),
      'istDatetime': ago1h.add(const Duration(hours: 5, minutes: 30)).toIso8601String(),
      'forecast': '6.25%',
      'previous': '6.50%',
      'actual': '6.35%',
      'status': 'released',
      'minutesToEvent': -60,
      'category': 'CENTRAL BANK',
    }),
    EconomicEventItem.fromApiJson({
      'id': 'ev-low-skip',
      'title': 'Japan M2 Money Stock',
      'currency': 'JPY',
      'impact': 'Low',
      'utcDatetime': tomorrow.toIso8601String(),
      'istDatetime': tomorrow.add(const Duration(hours: 5, minutes: 30)).toIso8601String(),
      'forecast': '1.2%',
      'previous': '1.1%',
      'actual': null,
      'status': 'upcoming',
      'minutesToEvent': 1680,
      'category': 'MACRO',
    }),
    EconomicEventItem.fromApiJson({
      'id': 'ev-high-beyond7',
      'title': 'Far Future BoE Decision',
      'currency': 'GBP',
      'impact': 'High',
      'utcDatetime': in12d.toIso8601String(),
      'istDatetime': in12d.add(const Duration(hours: 5, minutes: 30)).toIso8601String(),
      'forecast': '4.50%',
      'previous': '4.75%',
      'actual': null,
      'status': 'upcoming',
      'minutesToEvent': 12 * 1440,
      'category': 'CENTRAL BANK',
    }),
  ];
}

MarketSnapshotData _sampleSnapshot() => const MarketSnapshotData(
      asOf: '2026-12-07T08:00:00Z',
      mood: 'risk-on',
      reasons: ['VIX low at 14.20', 'DXY softening (-0.50%)'],
      quotes: [
        MarketSnapshotQuote(
          symbol: 'USD/INR',
          ticker: 'INR=X',
          name: 'US Dollar / Indian Rupee',
          price: 84.42,
          displayPrice: '₹84.4200',
          change: 0.12,
          changePercent: 0.14,
          dayHigh: 84.50,
          dayLow: 84.20,
          asOf: '2026-12-07T08:00:00Z',
          source: 'Yahoo Finance',
          marketState: 'open',
        ),
        MarketSnapshotQuote(
          symbol: 'DXY',
          ticker: 'DX-Y.NYB',
          name: 'US Dollar Index',
          price: 104.2,
          displayPrice: '104.20',
          change: -0.52,
          changePercent: -0.50,
          asOf: '2026-12-07T08:00:00Z',
          source: 'Yahoo Finance',
          marketState: 'open',
        ),
        MarketSnapshotQuote(
          symbol: 'EUR/USD',
          ticker: 'EURUSD=X',
          name: 'Euro / USD',
          price: 1.084,
          displayPrice: '1.0840',
          change: 0.004,
          changePercent: 0.37,
          asOf: '2026-12-07T08:00:00Z',
          source: 'Yahoo Finance',
          marketState: 'open',
        ),
        MarketSnapshotQuote(
          symbol: 'Gold',
          ticker: 'GC=F',
          name: 'COMEX Gold',
          price: 2740.5,
          displayPrice: '\$2,740.50',
          change: 15.2,
          changePercent: 0.56,
          asOf: '2026-12-07T08:00:00Z',
          source: 'Yahoo Finance',
          marketState: 'open',
        ),
        MarketSnapshotQuote(
          symbol: 'Nifty 50',
          ticker: '^NSEI',
          name: 'NIFTY 50 Index',
          price: 25698.9,
          displayPrice: '25,698.90',
          change: 120.5,
          changePercent: 0.47,
          asOf: '2026-12-07T08:00:00Z',
          source: 'Yahoo Finance',
          marketState: 'closed',
        ),
        MarketSnapshotQuote(
          symbol: 'VIX',
          ticker: '^VIX',
          name: 'CBOE VIX',
          price: 14.2,
          displayPrice: '14.20',
          change: -0.8,
          changePercent: -5.33,
          asOf: '2026-12-07T08:00:00Z',
          source: 'Yahoo Finance',
          marketState: 'open',
        ),
      ],
    );

MarketBriefData _sampleBrief() => const MarketBriefData(
      asOf: '2026-12-07T08:00:00Z',
      cached: true,
      mood: 'risk-on',
      lines: [
        'Global mood risk-on hai kyunki VIX 14.20 (-5.33%) par soft hai.',
        'USD/INR ₹84.4200 aur DXY 104.20 (-0.50%) par trade kar rahe hain.',
        'Gold \$2,740.50 (+0.56%) strong hai aur Nifty 50 abhi closed hai.',
        'EUR/USD 1.0840 (+0.37%) par Dollar weakness se support le raha hai.',
        'Aage US CPI y/y release par sabki nazar rahegi.',
      ],
      footer: 'AI summary from live data, not financial advice',
      brief: '',
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Helpers compute IST/UTC conversion, better/worse actuals, and stale age accurately', () {
    final ev = EconomicEventItem.fromApiJson(const {
      'id': 'ev-1',
      'title': 'US CPI y/y',
      'currency': 'USD',
      'impact': 'High',
      'utcDatetime': '2026-12-09T13:30:00Z',
      'forecast': '2.6%',
      'previous': '2.5%',
      'actual': '2.8%',
      'status': 'released',
    });

    expect(formatEventClock(ev, timezoneMode: 'IST'), '07:00 PM IST');
    expect(formatEventClock(ev, timezoneMode: 'UTC'), '13:30 UTC');
    expect(evaluateActualOutcome(ev), ActualOutcome.better);

    final unempMiss = EconomicEventItem.fromApiJson(const {
      'id': 'ev-unemp',
      'title': 'Unemployment Rate',
      'currency': 'USD',
      'impact': 'High',
      'utcDatetime': '2026-12-09T13:30:00Z',
      'forecast': '4.1%',
      'previous': '4.0%',
      'actual': '4.3%',
      'status': 'released',
    });
    expect(evaluateActualOutcome(unempMiss), ActualOutcome.worse);

    final nowRef = DateTime.utc(2026, 12, 7, 10, 12);
    expect(
      formatStaleAgeLabel('2026-12-07T10:00:00Z', nowOverride: nowRef),
      'updated 12 min ago',
    );
  });

  test('BriefingRepository fetches snapshot, brief, and filtered calendar without fake fallback', () async {
    final client = MockClient((request) async {
      const jsonHeaders = {'content-type': 'application/json; charset=utf-8'};
      if (request.url.path.endsWith('/v1/market/economic-calendar')) {
        expect(request.url.queryParameters['impact'], 'high,medium');
        expect(request.url.queryParameters['days'], '7');
        return http.Response(
          jsonEncode({
            'status': 'ok',
            'stale': true,
            'fetchedAt': '2026-12-07T09:48:00Z',
            'error': null,
            'events': [
              {
                'id': 'cpi-1',
                'title': 'US CPI y/y',
                'currency': 'USD',
                'impact': 'High',
                'utcDatetime': '2026-12-09T13:30:00Z',
                'istDatetime': '2026-12-09T19:00:00+05:30',
                'forecast': '2.7%',
                'previous': '2.6%',
                'actual': null,
                'status': 'upcoming',
                'minutesToEvent': 120,
              }
            ],
          }),
          200,
          headers: jsonHeaders,
        );
      }
      if (request.url.path.endsWith('/v1/market/snapshot')) {
        return http.Response(
          jsonEncode({
            'status': 'ok',
            'timestamp': 1700000000.0,
            'asOf': '2026-12-07T08:00:00Z',
            'mood': 'risk-off',
            'reasons': ['VIX elevated at 26.5'],
            'quotes': [
              {
                'symbol': 'USD/INR',
                'ticker': 'INR=X',
                'name': 'USD/INR',
                'price': 84.5,
                'displayPrice': '₹84.5000',
                'change': 0.2,
                'changePercent': 0.24,
                'asOf': '2026-12-07T08:00:00Z',
                'source': 'Yahoo Finance',
                'marketState': 'open',
              }
            ],
            'missingSymbols': [],
          }),
          200,
          headers: jsonHeaders,
        );
      }
      if (request.url.path.endsWith('/v1/market/brief')) {
        return http.Response(
          jsonEncode({
            'status': 'ok',
            'asOf': '2026-12-07T08:00:00Z',
            'cached': false,
            'mood': 'risk-off',
            'lines': ['L1', 'L2', 'L3', 'L4', 'L5'],
            'footer': 'AI summary from live data, not financial advice',
            'brief': 'L1\nL2\nL3\nL4\nL5\n\nAI summary from live data, not financial advice',
          }),
          200,
          headers: jsonHeaders,
        );
      }
      return http.Response('{}', 404, headers: jsonHeaders);
    });

    final repo = BriefingRepository(backendUrl: 'http://127.0.0.1:8000', client: client);
    expect(repo.getExecutiveBriefing().economicEvents, isEmpty);

    final calRes = await repo.fetchEconomicCalendar();
    expect(calRes.stale, isTrue);
    expect(calRes.fetchedAt, '2026-12-07T09:48:00Z');
    expect(calRes.events.length, 1);

    final snap = await repo.fetchMarketSnapshot();
    expect(snap?.mood, 'risk-off');
    expect(snap?.quotes.first.symbol, 'USD/INR');

    final brief = await repo.fetchMarketBrief();
    expect(brief?.lines.length, 5);
    expect(brief?.footer, 'AI summary from live data, not financial advice');
  });

  testWidgets('ForexMarketCalendarCard enforces High+Medium & 7D default filters, UTC toggle, expand, and Ask HiTech',
      (tester) async {
    final nowUtc = DateTime.now().toUtc();
    final events = _buildMixedEvents(nowUtc);
    EconomicEventItem? askedEvent;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: ForexMarketCalendarCard(
              events: events,
              calendarStale: true,
              calendarFetchedAt:
                  nowUtc.subtract(const Duration(minutes: 12)).toIso8601String(),
              onAskHiTech: (ev) => askedEvent = ev,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    // Default: High + Medium within next 7 days shown; Low and 12d events hidden
    expect(find.text('US CPI y/y'), findsOneWidget);
    expect(find.text('RBI Interest Rate Decision'), findsOneWidget);
    expect(find.text('Japan M2 Money Stock'), findsNothing);
    expect(find.text('Far Future BoE Decision'), findsNothing);

    // Stale badge visible with exact age wording
    expect(find.text('Stale · updated 12 min ago'), findsOneWidget);

    // Released actual & FRED baseline rendered
    expect(find.text('6.35%'), findsOneWidget);
    expect(find.text('FRED Latest (2026-10-01): 2.62% YoY'), findsOneWidget);

    // Tap row to expand 'What this means'
    await tester.tap(find.text('US CPI y/y'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('What this means'), findsOneWidget);

    // Tap Ask HiTech button on event row
    await tester.tap(find.text('Ask HiTech').first);
    await tester.pump(const Duration(milliseconds: 100));
    expect(askedEvent?.id, isNotNull);

    // Switch timezone toggle to UTC
    await tester.tap(find.text('UTC'));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.textContaining('UTC'), findsWidgets);
  });

  testWidgets('ForexMarketCalendarCard renders Skeleton loading and Calendar unavailable error state',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: const Scaffold(
          body: SingleChildScrollView(
            child: ForexMarketCalendarCard(
              events: [],
              isLoading: true,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(CalendarSkeletonView), findsOneWidget);

    bool retried = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: ForexMarketCalendarCard(
              events: const [],
              calendarError: 'CALENDAR_UNAVAILABLE',
              onRetry: () => retried = true,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Calendar unavailable'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(retried, isTrue);
  });

  testWidgets('NextBigEventCard, MarketSnapshotStrip, MarketMoodBriefCard & ForexCalendarScreen Ask HiTech flow',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final nowUtc = DateTime.now().toUtc();
    final events = _buildMixedEvents(nowUtc);
    final repo = BriefingRepository(backendUrl: '');
    final ctrl = _TestBriefingController(
      BriefingState(
        status: BriefingStatus.ready,
        digest: BriefingDigest(
          greeting: 'Morning',
          dateString: 'Mon',
          executiveSummary: '',
          keyTakeaways: const [],
          markets: const [],
          agenda: const [],
          signals: const [],
          recommendedActions: const [],
          economicEvents: events,
        ),
        marketSnapshot: _sampleSnapshot(),
        marketBrief: _sampleBrief(),
      ),
      repo,
    );

    final container = ProviderContainer(
      overrides: [briefingControllerProvider.overrideWith((_) => ctrl)],
    );
    addTearDown(container.dispose);

    final router = GoRouter(
      initialLocation: '/forex-calendar',
      routes: [
        GoRoute(
          path: '/forex-calendar',
          builder: (_, __) => const ForexCalendarScreen(),
        ),
        GoRoute(
          path: '/chat',
          builder: (_, __) => const Scaffold(body: Text('Chat Route')),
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
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byType(NextBigEventCard), findsOneWidget);
    expect(find.text('Next big event'), findsOneWidget);
    expect(find.byType(MarketSnapshotStrip), findsOneWidget);
    expect(find.text('USDINR'), findsOneWidget);
    expect(find.text('VIX'), findsOneWidget);
    expect(find.text('CLOSED'), findsOneWidget);

    expect(find.byType(MarketMoodBriefCard), findsOneWidget);
    expect(find.text('Mood: RISK-ON'), findsOneWidget);
    expect(find.text('AI summary from live data, not financial advice'), findsOneWidget);

    // Tapping 'Ask HiTech' on NextBigEventCard opens Chat with context & draft pre-filled
    await tester.tap(find.text('Ask HiTech').first);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Chat Route'), findsOneWidget);
    expect(container.read(activeBriefingContextProvider)?.headline, 'US CPI y/y');
    expect(container.read(pendingChatDraftProvider), contains('US CPI y/y'));
  });
}
