import 'dart:convert';
import 'dart:typed_data';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/core/ai/mock_ai_provider.dart';
import 'package:hitech/core/ai/models/ai_provider_config.dart';
import 'package:hitech/core/ai/services/api_key_vault_service.dart';
import 'package:hitech/core/network/backend_health_controller.dart';
import 'package:hitech/core/theme/app_theme.dart';
import 'package:hitech/core/theme/app_theme_id.dart';
import 'package:hitech/core/utils/greeting_helper.dart';
import 'package:hitech/data/database/app_database.dart';
import 'package:hitech/data/database/database_provider.dart';
import 'package:hitech/data/repositories/conversation_repository.dart';
import 'package:hitech/features/briefing/presentation/briefing_screen.dart';
import 'package:hitech/features/chat/presentation/widgets/message_bubble.dart';
import 'package:hitech/features/documents/models/attached_document.dart';
import 'package:hitech/features/documents/models/document_chunk.dart';
import 'package:hitech/features/documents/presentation/documents_screen.dart';
import 'package:hitech/features/documents/presentation/widgets/citation_excerpt_sheet.dart';
import 'package:hitech/features/documents/state/document_controller.dart';
import 'package:hitech/features/documents/state/document_library_controller.dart';
import 'package:hitech/features/onboarding/presentation/onboarding_screen.dart';
import 'package:hitech/features/settings/presentation/ai_status_screen.dart';
import 'package:hitech/features/settings/presentation/settings_screen.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';
import 'package:hitech/features/vault/presentation/vault_screen.dart';
import 'package:hitech/features/vault/services/vault_auth_service.dart';
import 'package:hitech/features/vault/services/vault_crypto_service.dart';
import 'package:hitech/features/vault/state/vault_controller.dart';
import 'package:hitech/features/workflows/presentation/workflows_screen.dart';
import 'package:hitech/features/workflows/state/workflows_controller.dart';
import 'package:hitech/models/chat_message.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('Remaining Sections Polish Verification', () {
    test('GreetingHelper greets warmly by time of day and optional name', () {
      expect(
        GreetingHelper.greetingFor(
          userName: 'Aarav',
          now: DateTime(2026, 5, 10, 9, 0),
        ),
        equals('Good morning, Aarav'),
      );
      expect(
        GreetingHelper.greetingFor(
          userName: 'Aarav',
          now: DateTime(2026, 5, 10, 14, 0),
        ),
        equals('Good afternoon, Aarav'),
      );
      expect(
        GreetingHelper.greetingFor(
          userName: '',
          now: DateTime(2026, 5, 10, 19, 30),
        ),
        equals('Good evening'),
      );
    });

    testWidgets(
        'Dashboard removes fake numbers, shows Demo labels & personalized greeting, no mobile overflow',
        (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = ConversationRepository(db);
      final crypto = VaultCryptoService();
      final auth = VaultAuthService(crypto: crypto, biometricsOverride: false);
      final mockAi = MockAiProvider();

      await tester.binding.setSurfaceSize(const Size(360, 780));
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          conversationRepositoryProvider.overrideWithValue(repo),
          vaultControllerProvider.overrideWith(
            (ref) => VaultController(
              auth,
              crypto,
              repo,
              mockAi,
              enableInactivityTimer: false,
            ),
          ),
        ],
      );

      await tester.runAsync(() async {
        await container.read(settingsControllerProvider.notifier).setUserName('Krish');
      });

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.buildTheme(AppThemeId.auroraMidnight, Brightness.dark),
            home: const Scaffold(body: BriefingScreen()),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 350));

      // No fake numbers or legacy branding
      expect(find.textContaining('99.8%'), findsNothing);
      expect(find.textContaining('System Pulse'), findsNothing);
      expect(find.textContaining('Command Your Intelligence'), findsNothing);

      // Personalized greeting + real Demo tags
      expect(find.textContaining('Krish'), findsWidgets);
      expect(find.text('Demo'), findsWidgets);
      expect(find.textContaining('Demo:'), findsWidgets);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      container.dispose();
      auth.dispose();
      await db.close();
      await tester.binding.setSurfaceSize(null);
    });

    test('DocumentController injects [Page X] markers even for small documents', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      const smallDoc = AttachedDocument(
        id: 'doc-small',
        name: 'Notes.txt',
        extension: 'txt',
        sizeBytes: 120,
        pageCount: 2,
        extractedText: 'Line one. Line two.',
        chunks: [
          DocumentChunk(index: 0, pageNumber: 1, text: 'Line one.', tokenEstimate: 3),
          DocumentChunk(index: 1, pageNumber: 2, text: 'Line two.', tokenEstimate: 3),
        ],
      );
      container.read(activeAttachedDocumentProvider.notifier).state = smallDoc;

      final prompt = container.read(documentControllerProvider).buildDocumentAugmentedPrompt(
            userPrompt: 'What is on page 2?',
            doc: smallDoc,
          );
      expect(prompt, contains('[Page 1]'));
      expect(prompt, contains('[Page 2]'));
      expect(prompt, contains('DOCUMENT GROUNDING INSTRUCTIONS'));
    });

    testWidgets('MessageBubble renders clickable Source Page chips opening CitationExcerptSheet',
        (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = ConversationRepository(db);
      final crypto = VaultCryptoService();
      final auth = VaultAuthService(crypto: crypto, biometricsOverride: false);
      final mockAi = MockAiProvider();

      const sampleDoc = AttachedDocument(
        id: 'doc-cites',
        name: 'Policy_Handbook.pdf',
        extension: 'pdf',
        sizeBytes: 5120,
        pageCount: 3,
        extractedText: 'Page 1 intro\nPage 2 travel reimbursement cap is 15000 INR.',
        chunks: [
          DocumentChunk(index: 0, pageNumber: 1, text: 'Page 1 intro overview.', tokenEstimate: 5),
          DocumentChunk(
            index: 1,
            pageNumber: 2,
            text: 'Travel reimbursement cap is 15,000 INR per trip.',
            tokenEstimate: 10,
          ),
        ],
      );

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          conversationRepositoryProvider.overrideWithValue(repo),
          vaultControllerProvider.overrideWith(
            (ref) => VaultController(
              auth,
              crypto,
              repo,
              mockAi,
              enableInactivityTimer: false,
            ),
          ),
        ],
      );
      container.read(activeAttachedDocumentProvider.notifier).state = sampleDoc;

      final msg = ChatMessage(
        id: 'a-1',
        role: MessageRole.assistant,
        text: 'Travel claims are capped at 15,000 INR [Page 2]. See also [Page 1].',
        createdAt: DateTime.now(),
        status: MessageStatus.done,
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.buildTheme(AppThemeId.auroraMidnight, Brightness.dark),
            home: Scaffold(
              body: SingleChildScrollView(
                child: MessageBubble(message: msg),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('message_document_pages_section')), findsOneWidget);
      expect(find.byKey(const Key('doc_page_chip_2')), findsOneWidget);
      expect(find.byKey(const Key('doc_page_chip_1')), findsOneWidget);

      await tester.tap(find.byKey(const Key('doc_page_chip_2')));
      await tester.pumpAndSettle();

      expect(find.byType(CitationExcerptSheet), findsOneWidget);
      expect(find.textContaining('Travel reimbursement cap is 15,000 INR'), findsOneWidget);
      expect(find.textContaining('Page 2'), findsWidgets);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      container.dispose();
      auth.dispose();
      await db.close();
    });

    testWidgets('DocumentsScreen displays Indexed pill, indexing progress & Retry on error on mobile',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 780));
      final container = ProviderContainer();

      await tester.runAsync(() async {
        await container.read(documentLibraryProvider.notifier).loadSavedDocuments();
        await container.read(documentLibraryProvider.notifier).uploadBytes(
              bytes: Uint8List.fromList(utf8.encode('Page 1 revenue notes\nPage 2 tax notes')),
              name: 'TaxSummary.txt',
              attachToChat: false,
            );
      });

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.buildTheme(AppThemeId.auroraMidnight, Brightness.dark),
            home: const Scaffold(body: DocumentsScreen()),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.textContaining('Indexed · 1p'), findsOneWidget);

      // Simulate empty upload error to verify error + Retry banner renders without overflow
      await tester.runAsync(() async {
        await container.read(documentLibraryProvider.notifier).uploadBytes(
              bytes: Uint8List(0),
              name: 'Empty.txt',
              attachToChat: false,
            );
      });
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Retry'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      container.dispose();
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('WorkflowsScreen renders 3 ready templates and Use Template adds copy cleanly on mobile',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 780));
      final container = ProviderContainer();

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.buildTheme(AppThemeId.auroraMidnight, Brightness.dark),
            home: const Scaffold(body: WorkflowsScreen()),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.byKey(const Key('workflows_ready_templates_heading')), findsOneWidget);
      expect(find.text('Morning brief'), findsNWidgets(2));
      expect(find.text('Forex pre-market check'), findsNWidgets(2));
      expect(find.text('Interview prep'), findsNWidgets(2));

      final beforeCount = container.read(workflowsControllerProvider).workflows.length;
      await tester.tap(find.text('Use Template').first);
      await tester.pump(const Duration(milliseconds: 250));
      expect(container.read(workflowsControllerProvider).workflows.length, beforeCount + 1);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      container.dispose();
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets(
        'AiStatusScreen shows key status, active model, fallback chain, free links, and live test',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 780));
      final db = AppDatabase(NativeDatabase.memory());
      final repo = ConversationRepository(db);

      final mockHttp = MockClient((request) async {
        if (request.url.path == '/health') {
          return http.Response(
            jsonEncode({
              'status': 'ok',
              'provider': 'gemini',
              'chat_model': 'gemini-3.8-flash',
              'available_models': ['gemini-3.8-flash', 'gemini-3.5-flash-lite'],
              'key_present': true,
              'chat_mode': 'live',
              'version': '1.0.0',
            }),
            200,
          );
        }
        if (request.url.path == '/v1/settings/key-status') {
          return http.Response(
            jsonEncode({
              'has_key': true,
              'provider': 'gemini',
              'chat_model': 'gemini-3.8-flash',
            }),
            200,
          );
        }
        if (request.url.path == '/v1/image/providers') {
          return http.Response(
            jsonEncode({
              'providers': [
                {
                  'name': 'gemini',
                  'configured': true,
                  'supports_generate': true,
                  'supports_edit': true,
                  'supports_describe': true,
                },
                {
                  'name': 'cloudflare',
                  'configured': true,
                  'supports_generate': true,
                  'supports_edit': false,
                  'supports_describe': false,
                },
              ],
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          conversationRepositoryProvider.overrideWithValue(repo),
          backendHealthProvider.overrideWith(
            (ref) => BackendHealthController(
              resolveBackendUrl: () => 'http://localhost:8000',
              client: mockHttp,
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.buildTheme(AppThemeId.auroraMidnight, Brightness.dark),
            home: AiStatusScreen(httpClient: mockHttp),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('ai_status_test_connection')));
      await tester.pumpAndSettle();

      expect(find.text('HiTech AI Status'), findsOneWidget);
      expect(find.text('Configured'), findsOneWidget);
      expect(find.text('Live Online'), findsOneWidget);
      expect(find.text('gemini-3.8-flash'), findsOneWidget);
      expect(find.text('Google AI Studio (Free Gemini API Key)'), findsOneWidget);
      expect(find.text('https://aistudio.google.com/apikey'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      container.dispose();
      await db.close();
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('Onboarding saves optional name and Gemini key with 3-step guide on mobile width',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 780));
      final db = AppDatabase(NativeDatabase.memory());
      final repo = ConversationRepository(db);

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          conversationRepositoryProvider.overrideWithValue(repo),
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

      // Enter optional name on Slide 1
      await tester.enterText(find.byKey(const Key('onboarding_name_input')), 'Riya');
      await tester.pumpAndSettle();

      // Advance to Slide 4
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      expect(find.text('Connect Free Gemini AI (Optional)'), findsOneWidget);
      expect(find.byKey(const Key('onboarding_gemini_3step_help')), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('onboarding_gemini_key_input')),
        'AIzaSyOnboardingTestKey123456',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Get Started'));
      await tester.pumpAndSettle();

      final settings = container.read(settingsControllerProvider);
      expect(settings.userName, equals('Riya'));
      expect(settings.geminiApiKey, equals('AIzaSyOnboardingTestKey123456'));
      expect(settings.hasSeenOnboarding, isTrue);
      expect(
        await container.read(apiKeyVaultServiceProvider).getApiKey(AiProviderType.gemini),
        equals('AIzaSyOnboardingTestKey123456'),
      );

      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      container.dispose();
      await db.close();
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('VaultScreen and SettingsScreen render cleanly at 360px mobile width without overflow',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 780));
      final db = AppDatabase(NativeDatabase.memory());
      final repo = ConversationRepository(db);
      final crypto = VaultCryptoService();
      final auth = VaultAuthService(crypto: crypto, biometricsOverride: false);
      final mockAi = MockAiProvider();

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          conversationRepositoryProvider.overrideWithValue(repo),
          vaultControllerProvider.overrideWith(
            (ref) => VaultController(
              auth,
              crypto,
              repo,
              mockAi,
              enableInactivityTimer: false,
            ),
          ),
        ],
      );

      // 1. Vault Lock/Workspace screen on mobile width
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.buildTheme(AppThemeId.auroraMidnight, Brightness.dark),
            home: const Scaffold(body: VaultScreen()),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      // 2. SettingsScreen on mobile width with AI Status CTA
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.buildTheme(AppThemeId.auroraMidnight, Brightness.dark),
            home: const Scaffold(body: SettingsScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('open_ai_status_button')), findsOneWidget);

      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      container.dispose();
      auth.dispose();
      await db.close();
      await tester.binding.setSurfaceSize(null);
    });
  });
}
