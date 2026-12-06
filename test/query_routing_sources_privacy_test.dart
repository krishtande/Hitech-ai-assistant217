import 'dart:convert';
import 'dart:typed_data';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hitech/core/ai/ai_provider_provider.dart';
import 'package:hitech/core/ai/mock_ai_provider.dart';
import 'package:hitech/core/ai/providers/gemini_ai_provider.dart';
import 'package:hitech/core/ai/providers/pollinations_text_ai_provider.dart';
import 'package:hitech/core/ai/proxy_ai_provider.dart';
import 'package:hitech/core/ai/services/api_key_vault_service.dart';
import 'package:hitech/core/network/connectivity_controller.dart';
import 'package:hitech/core/utils/external_link_opener.dart';
import 'package:hitech/data/database/app_database.dart';
import 'package:hitech/data/database/database_provider.dart';
import 'package:hitech/data/repositories/conversation_repository.dart';
import 'package:hitech/features/chat/presentation/widgets/message_bubble.dart';
import 'package:hitech/features/chat/state/chat_controller.dart';
import 'package:hitech/features/documents/state/document_library_controller.dart';
import 'package:hitech/features/settings/presentation/settings_screen.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';
import 'package:hitech/features/vault/services/vault_auth_service.dart';
import 'package:hitech/features/vault/services/vault_crypto_service.dart';
import 'package:hitech/features/vault/state/vault_controller.dart';
import 'package:hitech/models/chat_message.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    debugSignalLinkLauncherOverride = null;
  });

  tearDown(() {
    debugSignalLinkLauncherOverride = null;
  });

  group('SSE Sources Event, Persistence & UI Chips', () {
    test('ProxyAiProvider parses final event: sources and ChatController persists sources in SQLite', () async {
      SharedPreferences.setMockInitialValues({'hitech_proxy_device_token': 'jwt-sources'});

      final ssePayload = [
        'data: {"token":"Latest update confirmed."}\n\n',
        'event: sources\ndata: [{"title":"Reuters","url":"https://www.reuters.com/world"},{"title":"Bad","url":"javascript:alert(1)"}]\n\n',
        'event: done\ndata: [DONE]\n\n',
      ].join();

      final mockClient = MockClient((_) async {
        return http.Response(
          ssePayload,
          200,
          headers: {'content-type': 'text/event-stream'},
        );
      });

      final proxy = ProxyAiProvider(
        baseUrl: 'http://localhost:8000',
        client: mockClient,
      );

      final db = AppDatabase(NativeDatabase.memory());
      final repo = ConversationRepository(db);
      final connCtrl = ConnectivityController(startMonitoring: false);

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          conversationRepositoryProvider.overrideWithValue(repo),
          connectivityProvider.overrideWith((_) => connCtrl),
          aiProviderProvider.overrideWithValue(proxy),
        ],
      );

      final chatCtrl = container.read(chatControllerProvider.notifier);
      await chatCtrl.sendMessage('abhi kya chal raha hai');
      await Future<void>.delayed(const Duration(milliseconds: 60));

      final state = container.read(chatControllerProvider);
      expect(state.messages.length, equals(2));
      expect(state.messages.last.text, equals('Latest update confirmed.'));
      expect(state.messages.last.sources.length, equals(1));
      expect(state.messages.last.sources.first.title, equals('Reuters'));
      expect(state.messages.last.sources.first.url, equals('https://www.reuters.com/world'));

      // Verify persisted cleanly into Drift SQLite
      final savedConv = await repo.getConversation(state.activeConversationId!);
      expect(savedConv, isNotNull);
      expect(savedConv!.messages.last.sources.length, equals(1));
      expect(savedConv.messages.last.sources.first.url, equals('https://www.reuters.com/world'));

      container.dispose();
      await db.close();
    });

    testWidgets('MessageBubble renders Sources chips below bubble and launches safe URL on tap', (tester) async {
      Uri? launchedUri;
      debugSignalLinkLauncherOverride = (uri) async {
        launchedUri = uri;
        return true;
      };

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: MessageBubble(
                message: ChatMessage(
                  id: 's1',
                  role: MessageRole.assistant,
                  text: 'Here is today\'s verified briefing.',
                  createdAt: DateTime(2026, 12, 7),
                  status: MessageStatus.done,
                  sources: const [
                    ChatSource(title: 'Reuters', url: 'https://www.reuters.com/world'),
                    ChatSource(title: 'BBC News', url: 'https://www.bbc.com/news'),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('message_sources_section')), findsOneWidget);
      expect(find.text('Sources'), findsOneWidget);
      expect(find.byKey(const Key('source_chip_0')), findsOneWidget);
      expect(find.byKey(const Key('source_chip_1')), findsOneWidget);

      await tester.tap(find.byKey(const Key('source_chip_0')));
      await tester.pumpAndSettle();

      expect(launchedUri, equals(Uri.parse('https://www.reuters.com/world')));
    });
  });

  group('Privacy Controls: Vault Never Cloud & Allow Cloud AI for Documents OFF Default', () {
    test('Allow cloud AI for documents is OFF by default and blocks cloud calls for attached docs', () async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = ConversationRepository(db);
      final mockAi = MockAiProvider();
      final connCtrl = ConnectivityController(startMonitoring: false);

      var cloudCalled = 0;
      final spyCloudClient = MockClient((req) async {
        cloudCalled++;
        return http.Response(
          'data: {"candidates":[{"content":{"parts":[{"text":"Cloud answer."}]}}]}\n\n',
          200,
        );
      });

      final smartFallback = SmartSovereignFallbackAiProvider(
        geminiApiKey: 'AIzaSyD-SecretTestKey',
        mockAi: mockAi,
        allowCloudForDocumentsChecker: () => false,
      );

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          conversationRepositoryProvider.overrideWithValue(repo),
          connectivityProvider.overrideWith((_) => connCtrl),
          mockAiProvider.overrideWithValue(mockAi),
        ],
      );

      // Default setting must be OFF (false)
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(container.read(settingsControllerProvider).allowCloudAiForDocuments, isFalse);

      // Build an attached document and grounded prompt
      final docCtrl = container.read(documentLibraryProvider.notifier);
      final doc = await docCtrl.uploadBytes(
        name: 'Board_Memo.txt',
        bytes: Uint8List.fromList(utf8.encode('Page 1: Confidential dividend floor is \$18M.')),
      );
      final groundedPrompt = docCtrl.buildGroundedPrompt(
        doc: doc!,
        userPrompt: 'What is the confidential dividend floor?',
      );

      // 1. SmartSovereignFallbackAiProvider blocks cloud when allowCloudForDocuments == false
      final localReply = (await smartFallback.streamReply([
        ChatMessage(
          id: 'doc-1',
          role: MessageRole.user,
          text: groundedPrompt,
          createdAt: DateTime(2026, 12, 7),
          status: MessageStatus.done,
        ),
      ]).toList()).join();
      expect(localReply, contains('18M'));
      expect(localReply, contains('Offline mode: limited answers'));
      expect(cloudCalled, equals(0));

      // 2. ChatController also blocks ProxyAiProvider when allowCloudAiForDocuments is OFF
      final proxyClient = ProxyAiProvider(
        baseUrl: 'https://cloud.hitech.example',
        client: spyCloudClient,
      );
      final chatContainer = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          conversationRepositoryProvider.overrideWithValue(repo),
          connectivityProvider.overrideWith((_) => connCtrl),
          mockAiProvider.overrideWithValue(mockAi),
          aiProviderProvider.overrideWithValue(proxyClient),
        ],
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));

      final chatCtrl = chatContainer.read(chatControllerProvider.notifier);
      await chatCtrl.sendMessage(groundedPrompt);
      var attempts = 0;
      while (chatContainer.read(chatControllerProvider).isBusy && attempts < 100) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        attempts++;
      }

      final chatState = chatContainer.read(chatControllerProvider);
      expect(cloudCalled, equals(0));
      expect(chatState.messages.last.text, contains('18M'));

      chatContainer.dispose();
      container.dispose();
      await db.close();
    });

    testWidgets('SettingsScreen renders Allow cloud AI for documents OFF by default and toggles cleanly', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 2600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = AppDatabase(NativeDatabase.memory());
      final repo = ConversationRepository(db);
      final mockAi = MockAiProvider();
      final auth = VaultAuthService(crypto: VaultCryptoService(), biometricsOverride: false);

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          conversationRepositoryProvider.overrideWithValue(repo),
          aiProviderProvider.overrideWithValue(mockAi),
          mockAiProvider.overrideWithValue(mockAi),
          vaultAuthServiceProvider.overrideWithValue(auth),
          vaultControllerProvider.overrideWith(
            (_) => VaultController(
              auth,
              VaultCryptoService(),
              repo,
              mockAi,
              enableInactivityTimer: false,
            ),
          ),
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

      expect(find.text('Allow cloud AI for documents'), findsOneWidget);
      final toggle = find.byKey(const Key('allow_cloud_ai_for_documents_switch'));
      expect(toggle, findsOneWidget);
      expect(container.read(settingsControllerProvider).allowCloudAiForDocuments, isFalse);

      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(container.read(settingsControllerProvider).allowCloudAiForDocuments, isTrue);

      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      container.dispose();
      await tester.runAsync(() async => await db.close());
    });

    test('VaultAiProvider strictly rejects cloud models and non-local endpoints', () async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = ConversationRepository(db);
      final mockAi = MockAiProvider();
      final keyVault = ApiKeyVaultService(crypto: VaultCryptoService());

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          conversationRepositoryProvider.overrideWithValue(repo),
          mockAiProvider.overrideWithValue(mockAi),
          apiKeyVaultServiceProvider.overrideWithValue(keyVault),
        ],
      );

      await Future<void>.delayed(const Duration(milliseconds: 30));

      // Even with a Gemini key & remote backend configured, default Vault uses MockAiProvider
      await container.read(settingsControllerProvider.notifier).setGeminiApiKey('AIzaSyD-VaultNeverUses');
      await container.read(settingsControllerProvider.notifier).setAiBrain('gemini');
      final defaultVaultAi = container.read(vaultAiProvider);
      expect(defaultVaultAi, isA<MockAiProvider>());
      expect(defaultVaultAi, isNot(isA<ProxyAiProvider>()));
      expect(defaultVaultAi, isNot(isA<GeminiAiProvider>()));
      expect(defaultVaultAi, isNot(isA<PollinationsTextAiProvider>()));

      // Switching aiBrain to ollama uses VaultLocalOnlyAiProvider (never ProxyAiProvider)
      await container.read(settingsControllerProvider.notifier).setAiBrain('ollama');
      final ollamaVaultAi = container.read(vaultAiProvider);
      expect(ollamaVaultAi, isA<VaultLocalOnlyAiProvider>());
      expect(ollamaVaultAi, isNot(isA<ProxyAiProvider>()));

      // Non-loopback remote Ollama URL is blocked by Vault privacy guard
      await keyVault.setOllamaEndpoint('https://remote-cloud-ollama.example.com');
      await expectLater(
        () => ollamaVaultAi.streamReply([
          ChatMessage(
            id: 'v1',
            role: MessageRole.user,
            text: 'My private PIN secret',
            createdAt: DateTime(2026, 12, 7),
            status: MessageStatus.done,
          ),
        ]).toList(),
        throwsA(isA<Exception>()),
      );

      container.dispose();
      await db.close();
    });
  });
}
