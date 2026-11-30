import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hitech/core/network/connectivity_controller.dart';
import 'package:hitech/core/utils/external_link_opener.dart';
import 'package:hitech/features/briefing/data/briefing_local_cache.dart';
import 'package:hitech/features/briefing/data/briefing_repository.dart';
import 'package:hitech/features/briefing/presentation/briefing_screen.dart';
import 'package:hitech/features/briefing/presentation/widgets/intelligence_signals_section.dart';
import 'package:hitech/features/briefing/presentation/widgets/priority_signals_bento_card.dart';
import 'package:hitech/features/briefing/presentation/widgets/signal_detail_sheet.dart';
import 'package:hitech/features/briefing/state/briefing_controller.dart';
import 'package:hitech/shared/widgets/skeleton_shimmer.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    debugSignalLinkLauncherOverride = null;
  });

  tearDown(() {
    debugSignalLinkLauncherOverride = null;
  });

  Map<String, dynamic> liveSignalsPayload() => {
        'status': 'ok',
        'timestamp': 1732900000.0,
        'cached': false,
        'cache_ttl_seconds': 720,
        'feeds_total': 3,
        'feeds_succeeded': 3,
        'failed_feeds': <String>[],
        'signals': [
          {
            'id': 'rss-fin-1',
            'category': 'Finance',
            'headline': 'Federal Reserve Signals Measured Liquidity Path',
            'summary': 'Treasury desks adjust yield expectations following policy comments.',
            'source': 'CNBC Finance',
            'url': 'https://www.cnbc.com/fed-liquidity-path',
            'impact': 'High Impact',
            'impactLevel': 'High',
            'impactScore': 9.3,
            'confidencePercent': 95,
            'trendPoints': [0.4, 0.6, 0.85, 0.92],
            'timeAgo': '14m ago',
            'readDuration': '2 min read',
            'publishedAt': '2026-11-30T10:15:00Z',
          },
          {
            'id': 'rss-tech-1',
            'category': 'Technology',
            'headline': 'Enterprise Silicon Vendors Unveil 2nm Inference Nodes',
            'summary': 'Next-gen packaging halves memory bandwidth overhead for edge models.',
            'source': 'BBC Technology',
            'url': 'https://www.bbc.co.uk/news/tech-2nm-nodes',
            'impact': 'Medium Impact',
            'impactLevel': 'Medium',
            'impactScore': 7.4,
            'confidencePercent': 89,
            'trendPoints': [0.35, 0.5, 0.62, 0.72],
            'timeAgo': '48m ago',
            'readDuration': '3 min read',
            'publishedAt': '2026-11-30T09:40:00Z',
          },
        ],
      };

  group('Real RSS Signals Feed, Fallback & Offline Cache', () {
    test('fetches live /signals from backend, persists offline cache, and restores offline', () async {
      var signalsCalls = 0;
      final client = MockClient((req) async {
        if (req.url.path == '/signals') {
          signalsCalls++;
          return http.Response(jsonEncode(liveSignalsPayload()), 200);
        }
        return http.Response('{}', 404);
      });

      final repo = BriefingRepository(
        backendUrl: 'https://api.hitech.example',
        client: client,
      );

      final result = await repo.resolveSignals(forceRefresh: true, isOffline: false);
      expect(signalsCalls, equals(1));
      expect(result.isDemoData, isFalse);
      expect(result.isFromOfflineCache, isFalse);
      expect(result.errorMessage, isNull);
      expect(result.signals.length, equals(2));
      expect(result.signals.first.source, equals('CNBC Finance'));
      expect(result.signals.first.url, equals('https://www.cnbc.com/fed-liquidity-path'));
      expect(result.signals.first.category, equals('Finance'));
      expect(result.signals.first.impactLevel, equals('High'));

      // Saved to offline signals cache
      final cached = await BriefingLocalCache.loadSignals();
      expect(cached, isNotNull);
      expect(cached!.length, equals(2));
      expect(cached.first.url, equals('https://www.cnbc.com/fed-liquidity-path'));

      // Offline mode restores last fetched live signals without touching network
      final offlineResult = await repo.resolveSignals(isOffline: true);
      expect(signalsCalls, equals(1));
      expect(offlineResult.isFromOfflineCache, isTrue);
      expect(offlineResult.isDemoData, isFalse);
      expect(offlineResult.signals.first.headline,
          equals('Federal Reserve Signals Measured Liquidity Path'));
    });

    test('falls back cleanly to mock data with Demo data flag and error message when backend fails',
        () async {
      final repo = BriefingRepository(
        backendUrl: 'https://down.hitech.example',
        client: MockClient((req) async => http.Response('error', 503)),
      );

      final result = await repo.resolveSignals(forceRefresh: true, isOffline: false);
      expect(result.isDemoData, isTrue);
      expect(result.isFromOfflineCache, isFalse);
      expect(result.errorMessage, isNotNull);
      expect(result.signals.length, greaterThanOrEqualTo(3));
      expect(result.signals.first.source, isNotEmpty);
      expect(result.signals.first.url, isNotNull);
    });

    testWidgets(
        'BriefingScreen shows skeleton while loading, Demo data + error Retry on failure, and live RSS + clickable links on success',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 2200));

      final openedUris = <Uri>[];
      debugSignalLinkLauncherOverride = (uri) async {
        openedUris.add(uri);
        return true;
      };

      var shouldFail = true;
      Completer<http.Response>? signalsGate;
      var fetchCount = 0;

      final client = MockClient((req) async {
        if (req.url.path == '/signals') {
          fetchCount++;
          final activeGate = signalsGate;
          if (activeGate != null && !activeGate.isCompleted) {
            return activeGate.future;
          }
          if (shouldFail) {
            return http.Response('Service Unavailable', 503);
          }
          return http.Response(jsonEncode(liveSignalsPayload()), 200);
        }
        return http.Response('{}', 404);
      });

      final repo = BriefingRepository(
        backendUrl: 'https://signals.hitech.example',
        client: client,
      );
      final connCtrl = ConnectivityController(startMonitoring: false);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            connectivityProvider.overrideWith((_) => connCtrl),
            briefingRepositoryProvider.overrideWithValue(repo),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: BriefingScreen(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      // Backend failed initially -> "Demo data" label + inline error + Retry button + pull-to-refresh exist
      expect(find.byType(RefreshIndicator), findsOneWidget);
      expect(find.byKey(const Key('signals_demo_data_badge')), findsOneWidget);
      expect(find.text('Demo data'), findsWidgets);
      expect(find.byKey(const Key('signals_error_banner')), findsOneWidget);
      expect(find.byKey(const Key('signals_retry_button')), findsOneWidget);

      // Next retry holds response briefly so we can verify Signals loading skeleton state
      shouldFail = false;
      signalsGate = Completer<http.Response>();
      await tester.ensureVisible(find.byKey(const Key('signals_retry_button')));
      await tester.tap(find.byKey(const Key('signals_retry_button')));
      await tester.pump();

      expect(find.byKey(const Key('signals_loading_skeleton')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('signals_loading_skeleton')),
          matching: find.byType(SkeletonListItem),
        ),
        findsNWidgets(3),
      );

      // Complete live /signals response
      signalsGate.complete(http.Response(jsonEncode(liveSignalsPayload()), 200));
      await tester.pump(const Duration(milliseconds: 300));

      expect(fetchCount, greaterThanOrEqualTo(2));
      expect(find.byKey(const Key('signals_demo_data_badge')), findsNothing);
      expect(find.byKey(const Key('signals_error_banner')), findsNothing);
      expect(
        find.text('Federal Reserve Signals Measured Liquidity Path'),
        findsWidgets,
      );
      expect(find.textContaining('CNBC Finance'), findsWidgets);
      expect(find.text('cnbc.com'), findsWidgets);

      // Clicking original signal link opens original article URL
      final linkFinder = find.byKey(const Key('signal_source_link_rss-fin-1'));
      await tester.ensureVisible(linkFinder);
      await tester.tap(linkFinder);
      await tester.pump();
      expect(openedUris.length, equals(1));
      expect(
        openedUris.first.toString(),
        equals('https://www.cnbc.com/fed-liquidity-path'),
      );

      // Tapping row opens SignalDetailSheet with Open Original Source button
      final rowHeadlineFinder = find.descendant(
        of: find.byType(PrioritySignalsBentoCard),
        matching: find.text('Federal Reserve Signals Measured Liquidity Path'),
      );
      await tester.ensureVisible(rowHeadlineFinder);
      await tester.pump();
      await tester.tap(rowHeadlineFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.byType(SignalDetailSheet), findsOneWidget);
      final sheetOpenBtn = find.byKey(const Key('signal_detail_open_source_button'));
      expect(sheetOpenBtn, findsOneWidget);
      await tester.ensureVisible(sheetOpenBtn);
      await tester.pump();
      await tester.tap(sheetOpenBtn);
      await tester.pump();
      expect(openedUris.length, equals(2));

      // Close sheet and verify dynamic category filter chip ('Finance') works
      Navigator.of(tester.element(find.byType(SignalDetailSheet))).pop();
      await tester.pump(const Duration(milliseconds: 300));
      final financeChip = find.descendant(
        of: find.byType(IntelligenceSignalsSection),
        matching: find.text('Finance'),
      );
      expect(financeChip, findsWidgets);

      // Dispose widget tree cleanly (cancelling controller periodic refresh timer)
      await tester.pumpWidget(const SizedBox());
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('restores last fetched signals in offline mode with Offline Cache label',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 1800));
      // Pre-populate offline cache via live fetch
      final liveRepo = BriefingRepository(
        backendUrl: 'https://signals.hitech.example',
        client: MockClient((req) async {
          if (req.url.path == '/signals') {
            return http.Response(jsonEncode(liveSignalsPayload()), 200);
          }
          return http.Response('{}', 404);
        }),
      );
      await liveRepo.resolveSignals(forceRefresh: true, isOffline: false);

      // Start fresh offline UI
      final connCtrl = ConnectivityController(startMonitoring: false);
      connCtrl.setSimulatedOffline(true);
      final offlineRepo = BriefingRepository(
        backendUrl: 'https://signals.hitech.example',
        client: MockClient((_) async => throw Exception('No network in offline mode')),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            connectivityProvider.overrideWith((_) => connCtrl),
            briefingRepositoryProvider.overrideWithValue(offlineRepo),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: BriefingScreen(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.byKey(const Key('signals_cached_badge')), findsOneWidget);
      expect(find.text('Offline Cache'), findsWidgets);
      expect(find.byKey(const Key('signals_demo_data_badge')), findsNothing);
      expect(
        find.text('Federal Reserve Signals Measured Liquidity Path'),
        findsWidgets,
      );

      await tester.pumpWidget(const SizedBox());
      await tester.binding.setSurfaceSize(null);
    });
  });
}
