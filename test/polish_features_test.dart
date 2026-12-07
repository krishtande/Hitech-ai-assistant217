import 'dart:typed_data';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/core/ai/ai_provider_provider.dart';
import 'package:hitech/core/ai/mock_ai_provider.dart';
import 'package:hitech/core/constants/motion_helper.dart';
import 'package:hitech/core/network/connectivity_controller.dart';
import 'package:hitech/core/network/offline_banner.dart';
import 'package:hitech/core/theme/app_theme.dart';
import 'package:hitech/core/theme/app_theme_id.dart';
import 'package:hitech/data/database/app_database.dart';
import 'package:hitech/data/database/database_provider.dart';
import 'package:hitech/data/repositories/conversation_repository.dart';
import 'package:hitech/features/briefing/data/briefing_local_cache.dart';
import 'package:hitech/features/briefing/data/briefing_repository.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/features/briefing/state/briefing_controller.dart';
import 'package:hitech/features/chat/services/recent_chats_cache_service.dart';
import 'package:hitech/features/image_studio/state/image_studio_controller.dart';
import 'package:hitech/features/onboarding/presentation/onboarding_screen.dart';
import 'package:hitech/features/settings/presentation/settings_screen.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';
import 'package:hitech/features/vault/services/vault_auth_service.dart';
import 'package:hitech/features/vault/services/vault_crypto_service.dart';
import 'package:hitech/features/vault/state/vault_controller.dart';
import 'package:hitech/models/chat_message.dart';
import 'package:hitech/models/conversation.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/spline_chart_widget.dart';
import 'package:hitech/shared/widgets/staggered_entrance.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HiTech Polish Features (Onboarding, Offline Mode, Animations)', () {
    late AppDatabase db;
    late ConversationRepository convRepo;
    late MockAiProvider mockAi;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      db = AppDatabase(NativeDatabase.memory());
      convRepo = ConversationRepository(db);
      mockAi = MockAiProvider();
    });

    tearDown(() async {
      await db.close();
    });

    testWidgets('Onboarding renders 3 slides, page indicator, Skip & persists hasSeenOnboarding',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final container = ProviderContainer(
        overrides: [
          conversationRepositoryProvider.overrideWithValue(convRepo),
          aiProviderProvider.overrideWithValue(mockAi),
          mockAiProvider.overrideWithValue(mockAi),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.buildTheme(AppThemeId.auroraMidnight, Brightness.dark),
            home: const OnboardingScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Slide 1
      expect(find.text('Meet HiTech — Your Everyday AI Companion'), findsOneWidget);
      expect(find.byKey(const Key('onboarding_name_input')), findsOneWidget);
      expect(find.byKey(const Key('onboarding_page_indicator')), findsOneWidget);
      expect(find.byKey(const Key('onboarding_skip_button')), findsOneWidget);

      // Advance to Slide 2
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Documents, Weekly Insights & Reminders'), findsOneWidget);

      // Advance to Slide 3
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Private AES-256-GCM Local Vault'), findsOneWidget);

      // Advance to Slide 4 (Optional Gemini Key with 3-step help)
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Connect Free Gemini AI (Optional)'), findsOneWidget);
      expect(find.byKey(const Key('onboarding_gemini_3step_help')), findsOneWidget);
      expect(find.text('Get Started'), findsOneWidget);

      // Complete onboarding & verify flag saved
      await tester.tap(find.text('Get Started'));
      await tester.pumpAndSettle();

      expect(container.read(settingsControllerProvider).hasSeenOnboarding, isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('hitech_onboarding_seen_v1'), isTrue);

      container.dispose();
    });

    test('Offline cache persists BriefingDigest and recent non-vault Chats cleanly', () async {
      const digest = BriefingDigest(
        greeting: 'Good afternoon, Executive',
        dateString: 'Friday, Nov 27',
        executiveSummary: 'Cached executive synthesis.',
        keyTakeaways: ['Sovereign cache verified'],
        markets: [
          MacroMarketItem(
            symbol: 'GOLD',
            name: 'Precious Metal',
            price: '\$4,010.00',
            changePercent: '+0.8%',
            isPositive: true,
            note: 'Cached Quote',
          ),
        ],
        agenda: [
          AgendaItem(
            id: 'a1',
            time: '11:00 AM',
            title: 'Cached Agenda Item',
            location: 'Boardroom',
            priority: 'High',
            isCompleted: true,
            preparationNote: 'Prep',
          ),
        ],
        signals: [
          IntelligenceSignal(
            id: 's1',
            category: 'AI',
            headline: 'Cached High-Priority Signal',
            summary: 'Offline resilience active',
            source: 'HiTech Wire',
            impact: 'High Impact',
            timeAgo: '10m ago',
            readDuration: '2 min',
          ),
        ],
        recommendedActions: ['Review cached signals'],
      );

      await BriefingLocalCache.saveDigest(digest);
      final restoredDigest = await BriefingLocalCache.loadDigest();
      expect(restoredDigest, isNotNull);
      // Cached market prices are intentionally stripped so stale numbers never appear as live
      expect(restoredDigest!.markets, isEmpty);
      expect(restoredDigest.agenda.first.isCompleted, isTrue);
      expect(restoredDigest.signals.first.headline, 'Cached High-Priority Signal');

      // Recent Chats Cache excludes Vault conversations!
      final now = DateTime.now();
      await RecentChatsCacheService.saveRecentConversations([
        Conversation(
          id: 'public-1',
          title: 'Q4 Strategy Review',
          createdAt: now,
          updatedAt: now,
          isVault: false,
          messages: [
            ChatMessage(
              id: 'm1',
              role: MessageRole.user,
              text: 'Summarize market outlook',
              createdAt: now,
              status: MessageStatus.done,
            ),
          ],
        ),
        Conversation(
          id: 'vault-secret-1',
          title: 'Secret Vault Session',
          createdAt: now,
          updatedAt: now,
          isVault: true,
        ),
      ]);

      final cachedChats = await RecentChatsCacheService.loadRecentConversations();
      expect(cachedChats.length, 1);
      expect(cachedChats.first.id, 'public-1');
      expect(cachedChats.first.messages.first.text, 'Summarize market outlook');
    });

    test('ConnectivityController detects offline/online transitions & auto-reconnect callback',
        () async {
      bool reconnectedFired = false;
      final ctrl = ConnectivityController(
        startMonitoring: false,
        onReconnect: () => reconnectedFired = true,
      );

      expect(ctrl.state.isOnline, isTrue);

      ctrl.applyResults(const [ConnectivityResult.none]);
      expect(ctrl.state.isOffline, isTrue);
      expect(ctrl.state.connectionLabel, 'Offline');
      expect(reconnectedFired, isFalse);

      ctrl.applyResults(const [ConnectivityResult.wifi]);
      expect(ctrl.state.isOnline, isTrue);
      expect(ctrl.state.justReconnected, isTrue);
      expect(ctrl.state.connectionLabel, 'Wi-Fi');
      expect(reconnectedFired, isTrue);

      ctrl.dispose();
    });

    test('Internet-required ImageStudioNotifier fails gracefully with clear offline message',
        () async {
      final connCtrl = ConnectivityController(startMonitoring: false);
      connCtrl.setSimulatedOffline(true);

      final container = ProviderContainer(
        overrides: [
          connectivityProvider.overrideWith((_) => connCtrl),
        ],
      );

      final studio = container.read(imageStudioControllerProvider.notifier);
      studio.setPrompt('A futuristic skyline');
      await studio.generateImage();

      final st = container.read(imageStudioControllerProvider);
      expect(st.isGenerating, isFalse);
      expect(st.generationError, contains('Connect to the internet'));

      container.dispose();
    });

    testWidgets('OfflineStatusBanner shows Offline banner and Back Online notice cleanly',
        (tester) async {
      final connCtrl = ConnectivityController(startMonitoring: false);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            connectivityProvider.overrideWith((_) => connCtrl),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  OfflineStatusBanner(),
                  Text('Content'),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('offline_status_banner')), findsNothing);

      connCtrl.setSimulatedOffline(true);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('offline_status_banner')), findsOneWidget);
      expect(find.textContaining('Offline Mode'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      connCtrl.setSimulatedOffline(false);
      await tester.pump();
      expect(find.textContaining('Back Online'), findsOneWidget);

      await tester.pump(const Duration(seconds: 3));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Settings renders Reduce Motion & Replay Onboarding and persists preferences',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final auth = VaultAuthService(crypto: VaultCryptoService(), biometricsOverride: false);
      final container = ProviderContainer(
        overrides: [
          conversationRepositoryProvider.overrideWithValue(convRepo),
          aiProviderProvider.overrideWithValue(mockAi),
          mockAiProvider.overrideWithValue(mockAi),
          vaultAuthServiceProvider.overrideWithValue(auth),
          vaultControllerProvider.overrideWith((_) => VaultController(
                auth,
                VaultCryptoService(),
                convRepo,
                mockAi,
                enableInactivityTimer: false,
              )),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(body: SettingsScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final reduceSwitch = find.byKey(const Key('reduce_motion_switch'));
      expect(reduceSwitch, findsOneWidget);
      await tester.ensureVisible(reduceSwitch);
      await tester.tap(reduceSwitch);
      await tester.pumpAndSettle();
      expect(container.read(settingsControllerProvider).reduceMotion, isTrue);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('hitech_reduce_motion_v1'), isTrue);

      final replayBtn = find.byKey(const Key('replay_onboarding_button'));
      await tester.ensureVisible(replayBtn);
      expect(replayBtn, findsOneWidget);
      expect(find.text('Replay Onboarding'), findsOneWidget);

      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      container.dispose();
    });

    testWidgets('SplineChartWidget draw-in and StaggeredEntrance honor Reduce Motion smoothly',
        (tester) async {
      expect(MotionHelper.duration(true, const Duration(milliseconds: 300)), Duration.zero);
      expect(MotionHelper.duration(false, const Duration(milliseconds: 300)),
          const Duration(milliseconds: 300));

      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(size: Size(600, 400), disableAnimations: true),
            child: Scaffold(
              body: StaggeredEntrance(
                index: 2,
                child: GlassCard(
                  child: SizedBox(
                    height: 180,
                    child: SplineChartWidget(),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SplineChartWidget), findsOneWidget);
      // Low-end / Reduce Motion bypasses costly BackdropFilter GPU blur passes cleanly
      expect(find.byType(BackdropFilter), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Onboarding Skip persists flag and Replay resets flag cleanly', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final container = ProviderContainer(
        overrides: [
          conversationRepositoryProvider.overrideWithValue(convRepo),
          aiProviderProvider.overrideWithValue(mockAi),
          mockAiProvider.overrideWithValue(mockAi),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.buildTheme(AppThemeId.auroraMidnight, Brightness.dark),
            home: const OnboardingScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('onboarding_skip_button')));
      await tester.pumpAndSettle();
      expect(container.read(settingsControllerProvider).hasSeenOnboarding, isTrue);

      await container.read(settingsControllerProvider.notifier).resetOnboarding();
      expect(container.read(settingsControllerProvider).hasSeenOnboarding, isFalse);

      container.dispose();
    });

    test('Offline reconnect auto-refreshes BriefingController & guards image edit/describe',
        () async {
      final spyRepo = _SpyBriefingRepository();
      final connCtrl = ConnectivityController(startMonitoring: false);
      connCtrl.setSimulatedOffline(true);

      final memDb = AppDatabase(NativeDatabase.memory());
      final memConvRepo = ConversationRepository(memDb);
      addTearDown(() async => await memDb.close());

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(memDb),
          conversationRepositoryProvider.overrideWithValue(memConvRepo),
          connectivityProvider.overrideWith((_) => connCtrl),
          briefingRepositoryProvider.overrideWithValue(spyRepo),
        ],
      );

      // Initialize BriefingController while offline -> relies on cache/local, zero live fetches
      container.read(briefingControllerProvider);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(spyRepo.liveFetchCount, equals(0));
      expect(container.read(briefingControllerProvider).digest, isNotNull);

      // Internet returns -> Connectivity transition automatically triggers live briefing refresh
      connCtrl.setSimulatedOffline(false);
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(spyRepo.liveFetchCount, greaterThanOrEqualTo(1));

      // Verify edit/describe fail gracefully while offline
      connCtrl.setSimulatedOffline(true);
      final studio = container.read(imageStudioControllerProvider.notifier);
      studio.setPrompt('Enhance contrast');
      studio.setSourceReferenceImage(Uint8List.fromList([1, 2, 3, 4]));
      await studio.editCurrentImage();
      expect(
        container.read(imageStudioControllerProvider).generationError,
        contains('Connect to the internet'),
      );

      await studio.describeActiveImage();
      expect(
        container.read(imageStudioControllerProvider).generationError,
        contains('Connect to the internet'),
      );

      container.dispose();
    });
  });
}

class _SpyBriefingRepository extends BriefingRepository {
  int liveFetchCount = 0;

  @override
  Future<BriefingDigest> fetchLiveBriefing({
    bool forceRefresh = false,
    String? userName,
  }) async {
    liveFetchCount++;
    return getExecutiveBriefing(userName: userName);
  }
}
