import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/core/theme/app_theme.dart';
import 'package:hitech/features/briefing/data/briefing_repository.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/features/briefing/presentation/forex_calendar_screen.dart';
import 'package:hitech/features/briefing/presentation/widgets/forex_market_calendar_card.dart';
import 'package:hitech/features/briefing/state/briefing_controller.dart';
import 'package:hitech/features/briefing/state/briefing_state.dart';

class _TestBriefingController extends BriefingController {
  _TestBriefingController(BriefingState initialState, BriefingRepository repo)
      : super(repo) {
    state = initialState;
  }

  @override
  void loadBriefing() {
    // No-op in widget test so no periodic timer or live network call is scheduled.
  }

  @override
  Future<void> refreshBriefing({bool userInitiated = false}) async {
    // No-op stub for Retry interactions in test.
  }
}

List<EconomicEventItem> _sampleLiveEvents() => [
      EconomicEventItem.fromApiJson(const {
        'id': 'hash-cpi-usd-1',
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
        'category': 'CPI',
        'latestReleased': {
          'value': '2.62% YoY',
          'period': '2026-10-01',
        },
      }),
      EconomicEventItem.fromApiJson(const {
        'id': 'hash-rbi-inr-2',
        'title': 'RBI Interest Rate Decision',
        'currency': 'INR',
        'impact': 'Medium',
        'utcDatetime': '2026-12-10T04:30:00Z',
        'istDatetime': '2026-12-10T10:00:00+05:30',
        'forecast': '6.50%',
        'previous': '6.50%',
        'actual': '6.50%',
        'status': 'released',
        'minutesToEvent': -30,
        'category': 'CENTRAL BANK',
      }),
    ];

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('BriefingRepository.getExecutiveBriefing has no hardcoded fake events', () {
    final repo = BriefingRepository(backendUrl: '');
    final digest = repo.getExecutiveBriefing();
    expect(digest.economicEvents, isEmpty);
  });

  test('BriefingRepository.fetchLiveBriefing parses live events and surfaces calendarError on failure', () async {
    final okClient = MockClient((request) async {
      if (request.url.path.endsWith('/v1/market/economic-calendar')) {
        return http.Response(
          jsonEncode({
            'status': 'ok',
            'timestamp': 1700000000.0,
            'stale': true,
            'fetchedAt': '2026-12-07T10:00:00Z',
            'error': null,
            'events': [
              {
                'id': 'ev-hash-1',
                'title': 'CPI y/y',
                'currency': 'USD',
                'impact': 'High',
                'utcDatetime': '2026-12-09T13:30:00Z',
                'istDatetime': '2026-12-09T19:00:00+05:30',
                'forecast': '2.7%',
                'previous': '2.6%',
                'actual': null,
                'status': 'upcoming',
                'minutesToEvent': 120,
                'category': 'CPI',
                'latestReleased': {'value': '2.62% YoY', 'period': '2026-10-01'},
              },
            ],
          }),
          200,
        );
      }
      return http.Response('{"markets": []}', 200);
    });

    final okRepo = BriefingRepository(backendUrl: 'http://127.0.0.1:8000', client: okClient);
    final okDigest = await okRepo.fetchLiveBriefing(forceRefresh: true);
    expect(okDigest.calendarError, isNull);
    expect(okDigest.calendarStale, isTrue);
    expect(okDigest.calendarFetchedAt, '2026-12-07T10:00:00Z');
    expect(okDigest.economicEvents.length, 1);
    expect(okDigest.economicEvents.first.actual, '--');
    expect(okDigest.economicEvents.first.latestReleasedValue, '2.62% YoY');
    expect(okDigest.economicEvents.first.latestReleasedPeriod, '2026-10-01');

    final failClient = MockClient((request) async {
      if (request.url.path.endsWith('/v1/market/economic-calendar')) {
        return http.Response(
          jsonEncode({
            'status': 'error',
            'timestamp': 1700000000.0,
            'stale': false,
            'fetchedAt': null,
            'error': 'CALENDAR_UNAVAILABLE',
            'events': [],
          }),
          200,
        );
      }
      return http.Response('{"markets": []}', 200);
    });

    final failRepo = BriefingRepository(backendUrl: 'http://127.0.0.1:8000', client: failClient);
    final failDigest = await failRepo.fetchLiveBriefing(forceRefresh: true);
    expect(failDigest.economicEvents, isEmpty);
    expect(failDigest.calendarError, 'CALENDAR_UNAVAILABLE');
  });

  testWidgets('ForexMarketCalendarCard renders events, FRED actual, and toggles Show Filters panel',
      (tester) async {
    final events = _sampleLiveEvents();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: ForexMarketCalendarCard(events: events),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Forex Market Calendar'), findsOneWidget);
    expect(find.text('US CPI y/y'), findsWidgets);
    expect(find.text('RBI Interest Rate Decision'), findsOneWidget);
    expect(find.text('FRED Latest (2026-10-01): 2.62% YoY'), findsOneWidget);

    await tester.tap(find.text('Show Filters'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Hide Filters'), findsOneWidget);
    expect(find.text('Time Horizon:'), findsOneWidget);
  });

  testWidgets('ForexMarketCalendarCard shows Calendar unavailable when feed fails and no fake rows exist',
      (tester) async {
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
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Calendar unavailable'), findsOneWidget);
    expect(find.text('UNAVAILABLE'), findsOneWidget);
    expect(find.text('FOMC Rate Decision'), findsNothing);
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    expect(retried, isTrue);
  });

  testWidgets('ForexCalendarScreen renders standalone view cleanly in unavailable state without fake events',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final repo = BriefingRepository(backendUrl: '');
    final emptyDigest = repo.getExecutiveBriefing();
    final fakeCtrl = _TestBriefingController(
      BriefingState(
        status: BriefingStatus.ready,
        digest: emptyDigest,
        calendarError: 'CALENDAR_UNAVAILABLE',
      ),
      repo,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          briefingControllerProvider.overrideWith((_) => fakeCtrl),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const ForexCalendarScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Calendar unavailable'), findsWidgets);
    expect(find.text('FOMC Rate Decision'), findsNothing);
  });
}
