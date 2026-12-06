import 'dart:async';
import 'dart:convert';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hitech/core/ai/ai_provider_provider.dart';
import 'package:hitech/core/ai/mock_ai_provider.dart';
import 'package:hitech/core/ai/proxy_ai_provider.dart';
import 'package:hitech/core/config/app_backend_config.dart';
import 'package:hitech/core/network/backend_health_controller.dart';
import 'package:hitech/core/network/connectivity_controller.dart';
import 'package:hitech/core/network/offline_banner.dart';
import 'package:hitech/data/database/app_database.dart';
import 'package:hitech/data/database/database_provider.dart';
import 'package:hitech/data/repositories/conversation_repository.dart';
import 'package:hitech/features/settings/presentation/widgets/ai_provider_card.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';
import 'package:hitech/features/vault/services/vault_auth_service.dart';
import 'package:hitech/features/vault/services/vault_crypto_service.dart';
import 'package:hitech/features/vault/state/vault_controller.dart';
import 'package:hitech/models/chat_message.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late AppDatabase db;
  late ConversationRepository repo;
  late MockAiProvider mockAi;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    db = AppDatabase(NativeDatabase.memory());
    repo = ConversationRepository(db);
    mockAi = MockAiProvider();
  });

  tearDown(() async {
    AppBackendConfig.debugEnvBackendUrlOverride = null;
    AppBackendConfig.debugIsDebugModeOverride = null;
    AppBackendConfig.debugIsWebOverride = null;
    AppBackendConfig.debugBaseUriOverride = null;
    await db.close();
  });

  ProviderContainer createTestContainer({
    BackendHealthController? healthController,
  }) {
    return ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        conversationRepositoryProvider.overrideWithValue(repo),
        mockAiProvider.overrideWithValue(mockAi),
        if (healthController != null)
          backendHealthProvider.overrideWith((_) => healthController),
        vaultControllerProvider.overrideWith(
          (ref) => VaultController(
            VaultAuthService(
              crypto: VaultCryptoService(),
              biometricsOverride: false,
            ),
            VaultCryptoService(),
            repo,
            mockAi,
            enableInactivityTimer: false,
          ),
        ),
      ],
    );
  }

  group('AppBackendConfig (--dart-define & defaults & validation)', () {
    test('uses http://localhost:8000 in debug mode when BACKEND_URL is unset', () {
      AppBackendConfig.debugEnvBackendUrlOverride = '';
      AppBackendConfig.debugIsDebugModeOverride = true;
      AppBackendConfig.debugIsWebOverride = false;

      expect(
        AppBackendConfig.defaultBackendUrl,
        equals('http://localhost:8000'),
      );
    });

    test('uses BACKEND_URL define (stripping trailing slashes) over debug default', () {
      AppBackendConfig.debugEnvBackendUrlOverride =
          'https://hitech-api.onrender.com///';
      AppBackendConfig.debugIsDebugModeOverride = true;

      expect(
        AppBackendConfig.defaultBackendUrl,
        equals('https://hitech-api.onrender.com'),
      );
    });

    test('returns empty string in release mode when BACKEND_URL is unset on non-8000 origin', () {
      AppBackendConfig.debugEnvBackendUrlOverride = '';
      AppBackendConfig.debugIsDebugModeOverride = false;
      AppBackendConfig.debugIsWebOverride = true;
      AppBackendConfig.debugBaseUriOverride =
          Uri.parse('https://krishtande.github.io/hitech/');

      expect(AppBackendConfig.defaultBackendUrl, isEmpty);
      expect(AppBackendConfig.resolveEffectiveUrl(''), isEmpty);
    });

    test('returns same-origin in release Web mode only when hosted directly on :8000', () {
      AppBackendConfig.debugEnvBackendUrlOverride = '';
      AppBackendConfig.debugIsDebugModeOverride = false;
      AppBackendConfig.debugIsWebOverride = true;
      AppBackendConfig.debugBaseUriOverride =
          Uri.parse('http://localhost:8000/');

      expect(
        AppBackendConfig.defaultBackendUrl,
        equals('http://localhost:8000'),
      );
    });

    test('validates HTTP/HTTPS URLs cleanly and rejects malformed overrides', () {
      expect(
        AppBackendConfig.normalizeAndValidateUrl('https://api.hitech.ai/'),
        equals('https://api.hitech.ai'),
      );
      expect(
        AppBackendConfig.normalizeAndValidateUrl('http://127.0.0.1:8000'),
        equals('http://127.0.0.1:8000'),
      );
      expect(AppBackendConfig.normalizeAndValidateUrl(''), isNull);
      expect(AppBackendConfig.normalizeAndValidateUrl('ftp://host.com'), isNull);
      expect(AppBackendConfig.normalizeAndValidateUrl('http://'), isNull);
      expect(
        AppBackendConfig.normalizeAndValidateUrl('https://bad url.com'),
        isNull,
      );
      expect(
        AppBackendConfig.normalizeAndValidateUrl('https://api.hitech.ai?x=1'),
        isNull,
      );

      // Empty string is permitted when clearing an optional override
      expect(AppBackendConfig.validateOverrideInput(''), isNull);
      expect(AppBackendConfig.validateOverrideInput('not-a-url'), isNotNull);
    });
  });

  group('Settings Backend URL Override Persistence & UI Validation', () {
    test('SettingsController rejects invalid URL and persists/resets valid override', () async {
      AppBackendConfig.debugEnvBackendUrlOverride = 'https://prod-api.onrender.com';
      AppBackendConfig.debugIsDebugModeOverride = false;

      final container = createTestContainer();
      final notifier = container.read(settingsControllerProvider.notifier);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(
        container.read(settingsControllerProvider).backendUrl,
        equals('https://prod-api.onrender.com'),
      );
      expect(
        container.read(settingsControllerProvider).backendUrlOverride,
        isEmpty,
      );

      // Invalid override returns error message and leaves state/prefs intact
      final invalidErr = await notifier.setBackendUrl('ftp://invalid-scheme');
      expect(invalidErr, isNotNull);
      expect(
        container.read(settingsControllerProvider).backendUrl,
        equals('https://prod-api.onrender.com'),
      );

      // Valid override persists across controller reload
      final validErr = await notifier.setBackendUrl('https://custom.hitech.dev/');
      expect(validErr, isNull);
      expect(
        container.read(settingsControllerProvider).backendUrl,
        equals('https://custom.hitech.dev'),
      );
      expect(
        container.read(settingsControllerProvider).backendUrlOverride,
        equals('https://custom.hitech.dev'),
      );

      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString('hitech_settings_backend_url'),
        equals('https://custom.hitech.dev'),
      );
      container.dispose();

      // Reload fresh container and confirm saved override restores
      final reloaded = createTestContainer();
      reloaded.read(settingsControllerProvider);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(
        reloaded.read(settingsControllerProvider).backendUrl,
        equals('https://custom.hitech.dev'),
      );
      expect(
        reloaded.read(settingsControllerProvider).backendUrlOverride,
        equals('https://custom.hitech.dev'),
      );

      // Reset reverts cleanly back to build default
      await reloaded.read(settingsControllerProvider.notifier).resetBackendUrlOverride();
      expect(
        reloaded.read(settingsControllerProvider).backendUrl,
        equals('https://prod-api.onrender.com'),
      );
      expect(
        reloaded.read(settingsControllerProvider).backendUrlOverride,
        isEmpty,
      );
      expect(prefs.getString('hitech_settings_backend_url'), isNull);
      reloaded.dispose();
    });

    testWidgets('AiProviderCard validates, saves, and resets optional Backend URL override',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 1200));
      final mockClient = MockClient((req) async {
        return http.Response(jsonEncode({'status': 'ok'}), 200);
      });
      final healthCtrl = BackendHealthController(
        resolveBackendUrl: () => 'http://localhost:8000',
        client: mockClient,
      );
      final container = createTestContainer(healthController: healthCtrl);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: AiProviderCard(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final field = find.byKey(const Key('backend_url_override_field'));
      final saveBtn = find.byKey(const Key('save_backend_url_button'));
      expect(field, findsOneWidget);
      expect(saveBtn, findsOneWidget);

      // Invalid URL shows inline error without mutating settings
      await tester.enterText(field, 'not-valid');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();
      expect(find.textContaining('Enter a valid http:// or https:// URL'), findsOneWidget);
      expect(
        container.read(settingsControllerProvider).backendUrlOverride,
        isEmpty,
      );

      // Valid URL clears error, saves override, and shows Reset button
      await tester.enterText(field, 'https://render-proxy.example.com/');
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();
      expect(
        container.read(settingsControllerProvider).backendUrlOverride,
        equals('https://render-proxy.example.com'),
      );
      expect(
        container.read(settingsControllerProvider).backendUrl,
        equals('https://render-proxy.example.com'),
      );

      final resetBtn = find.byKey(const Key('reset_backend_url_button'));
      expect(resetBtn, findsOneWidget);
      await tester.tap(resetBtn);
      await tester.pumpAndSettle();
      expect(
        container.read(settingsControllerProvider).backendUrlOverride,
        isEmpty,
      );
      expect(
        container.read(settingsControllerProvider).backendUrl,
        equals('http://localhost:8000'),
      );

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      container.dispose();
      await tester.binding.setSurfaceSize(null);
    });
  });

  group('BackendHealthController & Offline/Demo Fallback', () {
    test('transitions through waking state with Hindi wakeup notice then recovers on 200 ok', () async {
      final responseGate = Completer<http.Response>();
      var calls = 0;
      final client = MockClient((req) async {
        calls++;
        expect(req.url.toString(), equals('https://sleepy.onrender.com/health'));
        return responseGate.future;
      });

      final controller = BackendHealthController(
        resolveBackendUrl: () => 'https://sleepy.onrender.com',
        client: client,
        slowWakeThreshold: const Duration(milliseconds: 25),
        requestTimeout: const Duration(seconds: 5),
      );

      final future = controller.checkHealth();
      expect(controller.state.status, equals(BackendHealthStatus.checking));

      await Future<void>.delayed(const Duration(milliseconds: 45));
      expect(controller.state.status, equals(BackendHealthStatus.waking));
      expect(
        controller.state.message,
        equals('Server jag raha hai, 30-60 sec lag sakte hain'),
      );

      responseGate.complete(http.Response(jsonEncode({'status': 'ok'}), 200));
      final ok = await future;
      expect(ok, isTrue);
      expect(calls, equals(1));
      expect(controller.state.status, equals(BackendHealthStatus.online));
      controller.dispose();
    });

    test('falls back to offlineDemo when backend is unreachable or empty, and retry restores online', () async {
      var shouldFail = true;
      final client = MockClient((req) async {
        if (shouldFail) {
          throw http.ClientException('Connection refused', req.url);
        }
        return http.Response(jsonEncode({'status': 'ok'}), 200);
      });

      final controller = BackendHealthController(
        resolveBackendUrl: () => 'http://localhost:8000',
        client: client,
        slowWakeThreshold: const Duration(milliseconds: 25),
      );

      final first = await controller.checkHealth();
      expect(first, isFalse);
      expect(controller.state.status, equals(BackendHealthStatus.offlineDemo));

      shouldFail = false;
      final retried = await controller.retry();
      expect(retried, isTrue);
      expect(controller.state.status, equals(BackendHealthStatus.online));
      controller.dispose();

      // Empty backend URL enters offlineDemo immediately without HTTP calls
      var httpAttempted = false;
      final noUrlCtrl = BackendHealthController(
        resolveBackendUrl: () => '',
        client: MockClient((_) async {
          httpAttempted = true;
          return http.Response('ok', 200);
        }),
      );
      expect(await noUrlCtrl.checkHealth(), isFalse);
      expect(httpAttempted, isFalse);
      expect(noUrlCtrl.state.status, equals(BackendHealthStatus.offlineDemo));
      noUrlCtrl.dispose();
    });

    testWidgets('OfflineStatusBanner renders wake message, Offline/Demo badge, and retry button',
        (tester) async {
      final connCtrl = ConnectivityController(startMonitoring: false);
      final gate = Completer<http.Response>();
      var healthCalls = 0;
      final healthCtrl = BackendHealthController(
        resolveBackendUrl: () => 'https://sleepy.onrender.com',
        client: MockClient((req) async {
          healthCalls++;
          if (healthCalls == 1) {
            return gate.future;
          }
          return http.Response(jsonEncode({'status': 'ok'}), 200);
        }),
        slowWakeThreshold: const Duration(milliseconds: 20),
        requestTimeout: const Duration(seconds: 2),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            connectivityProvider.overrideWith((_) => connCtrl),
            backendHealthProvider.overrideWith((_) => healthCtrl),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  OfflineStatusBanner(),
                  Text('Workspace'),
                ],
              ),
            ),
          ),
        ),
      );

      // Start /health request -> passes slow threshold -> waking UI shown
      final pending = healthCtrl.checkHealth();
      await tester.pump(const Duration(milliseconds: 40));

      expect(find.byKey(const Key('backend_waking_banner')), findsOneWidget);
      expect(
        find.text('Server jag raha hai, 30-60 sec lag sakte hain'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('backend_health_retry_button')), findsOneWidget);

      // Simulate backend failure -> Offline/Demo label visible
      gate.complete(http.Response('Service unavailable', 503));
      await pending;
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('offline_demo_badge')), findsOneWidget);
      expect(find.text('Offline/Demo'), findsOneWidget);

      // Tapping Retry calls /health again and clears badge once backend is healthy
      await tester.tap(find.byKey(const Key('backend_health_retry_button')));
      await tester.pumpAndSettle();

      expect(healthCalls, equals(2));
      expect(find.byKey(const Key('offline_demo_badge')), findsNothing);
      expect(find.text('Offline/Demo'), findsNothing);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('OfflineStatusBanner shows degraded live AI key warning when /health reports degraded',
        (tester) async {
      final connCtrl = ConnectivityController(startMonitoring: false);
      var callCount = 0;
      final healthCtrl = BackendHealthController(
        resolveBackendUrl: () => 'https://prod.hitech.example',
        client: MockClient((req) async {
          callCount++;
          if (callCount == 1) {
            return http.Response(
              jsonEncode({
                'status': 'ok',
                'provider': 'gemini',
                'chat_model': 'gemini-3.8-flash',
                'available_models': <String>[],
                'key_present': false,
                'chat_mode': 'degraded',
                'version': '1.0.0',
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'status': 'ok',
              'provider': 'gemini',
              'chat_model': 'gemini-3.8-flash',
              'available_models': ['gemini-3.8-flash'],
              'key_present': true,
              'chat_mode': 'live',
              'version': '1.0.0',
            }),
            200,
          );
        }),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            connectivityProvider.overrideWith((_) => connCtrl),
            backendHealthProvider.overrideWith((_) => healthCtrl),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  OfflineStatusBanner(),
                  Text('Workspace'),
                ],
              ),
            ),
          ),
        ),
      );

      await healthCtrl.checkHealth();
      await tester.pumpAndSettle();

      expect(healthCtrl.state.isDegraded, isTrue);
      expect(find.byKey(const Key('degraded_ai_key_banner')), findsOneWidget);
      expect(
        find.text('Live AI key missing, answers will be limited'),
        findsOneWidget,
      );

      // Recovers to live mode and hides banner when key becomes available
      await healthCtrl.retry();
      await tester.pumpAndSettle();
      expect(healthCtrl.state.isDegraded, isFalse);
      expect(find.byKey(const Key('degraded_ai_key_banner')), findsNothing);

      await tester.pumpWidget(const SizedBox());
    });

    test('ProxyAiProvider immediately falls back to mock/local engine when URL is empty or offlineDemo', () async {
      AppBackendConfig.debugEnvBackendUrlOverride = '';
      AppBackendConfig.debugIsDebugModeOverride = false;
      AppBackendConfig.debugIsWebOverride = false;

      var backendCalled = false;
      final spyClient = MockClient((_) async {
        backendCalled = true;
        return http.Response('unexpected', 500);
      });

      final provider = ProxyAiProvider(
        baseUrl: '',
        fallbackProvider: mockAi,
        client: spyClient,
      );

      ChatMessage userMsg(String id, String text) => ChatMessage(
            id: id,
            role: MessageRole.user,
            text: text,
            createdAt: DateTime(2026, 1, 1),
            status: MessageStatus.done,
          );

      final reply = await provider.streamReply([userMsg('u1', '/help')]).join();
      final title = await provider.generateTitle([
        userMsg('u2', 'Board Liquidity Strategy'),
      ]);

      expect(backendCalled, isFalse);
      expect(reply, isNotEmpty);
      expect(title, equals('Board Liquidity Strategy'));

      // Also test explicit forceFallback flag when URL is present (offlineDemo)
      final offlineDemoProxy = ProxyAiProvider(
        baseUrl: 'http://localhost:8000',
        fallbackProvider: mockAi,
        forceFallback: true,
        client: spyClient,
      );
      final demoReply =
          await offlineDemoProxy.streamReply([userMsg('u3', '/help')]).join();
      expect(backendCalled, isFalse);
      expect(demoReply, isNotEmpty);

      // Verify Riverpod wiring switches aiProviderProvider into forceFallback on offlineDemo
      final failingHealth = BackendHealthController(
        resolveBackendUrl: () => 'http://localhost:8000',
        client: MockClient((req) async => http.Response('down', 503)),
      );
      await failingHealth.checkHealth();
      final container = createTestContainer(healthController: failingHealth);
      final wired = container.read(aiProviderProvider);
      expect(wired, isA<ProxyAiProvider>());
      expect((wired as ProxyAiProvider).forceFallback, isTrue);
      container.dispose();
    });
  });
}
