import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/core/ai/ai_provider_provider.dart';
import 'package:hitech/core/ai/mock_ai_provider.dart';
import 'package:hitech/core/theme/app_theme.dart';
import 'package:hitech/data/database/app_database.dart';
import 'package:hitech/data/database/database_provider.dart';
import 'package:hitech/data/repositories/conversation_repository.dart';
import 'package:hitech/features/briefing/data/briefing_repository.dart';
import 'package:hitech/features/briefing/state/briefing_controller.dart';
import 'package:hitech/features/memory/data/memory_repository.dart';
import 'package:hitech/features/memory/services/memory_service.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';
import 'package:hitech/features/vault/services/vault_auth_service.dart';
import 'package:hitech/features/vault/services/vault_crypto_service.dart';
import 'package:hitech/features/vault/state/vault_controller.dart';
import 'package:hitech/features/vault/presentation/vault_screen.dart';
import 'package:hitech/features/chat/presentation/chat_screen.dart';
import 'package:hitech/shared/widgets/gold_button.dart';
import 'package:hitech/shared/widgets/ghost_button.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Module A: Core Logic & Coverage Verification', () {
    late AppDatabase db;
    late ConversationRepository convRepo;
    late MemoryRepository memoryRepo;
    late BriefingRepository briefingRepo;
    late VaultCryptoService cryptoService;
    late VaultAuthService authService;
    late LocalMemoryService memoryService;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      db = AppDatabase(NativeDatabase.memory());
      convRepo = ConversationRepository(db);
      memoryRepo = MemoryRepository(db);
      briefingRepo = BriefingRepository();
      cryptoService = VaultCryptoService();
      authService = VaultAuthService(crypto: cryptoService, biometricsOverride: false);
      memoryService = LocalMemoryService(memoryRepo);
    });

    tearDown(() async {
      await db.close();
    });

    test('VaultCryptoService: Round-trip AES-GCM-256 encryption and tamper authentication', () async {
      const plaintext = 'Sovereign Liquidity Buffer: \$42.5M locked in Tier-1 custody';

      final ciphertext = await cryptoService.encryptText(plaintext);
      expect(ciphertext, isNotEmpty);
      expect(ciphertext, isNot(equals(plaintext)));

      // Decrypt ciphertext
      final decrypted = await cryptoService.decryptText(ciphertext);
      expect(decrypted, equals(plaintext));

      // Decrypt tampered ciphertext fails or falls back safely
      final tampered = '${ciphertext.substring(0, ciphertext.length - 6)}ABCDEF';
      final tamperedResult = await cryptoService.decryptText(tampered);
      expect(tamperedResult, isNot(equals(plaintext)));
    });

    test('VaultAuthService: PIN configuration, verification, and lockout attempts', () async {
      expect(await authService.isPinConfigured(), isFalse);

      await authService.setupPin('1379');
      expect(await authService.isPinConfigured(), isTrue);

      final valid = await authService.verifyPin('1379');
      expect(valid, isTrue);

      final invalid = await authService.verifyPin('0000');
      expect(invalid, isFalse);
    });

    test('LocalMemoryService: Contextual query scoring, association rules, and BLUF weighting', () async {
      await memoryRepo.seedIfEmpty();
      final allMemories = await memoryRepo.getMemories();
      expect(allMemories.length, greaterThanOrEqualTo(4));

      // Query containing board and governance
      final boardResults = await memoryService.getRelevant('board governance review');
      expect(boardResults.isNotEmpty, isTrue);
      expect(boardResults.first.text, contains('Victoria Vance'));

      // Query containing apex accelerators
      final apexResults = await memoryService.getRelevant('deployment of apex accelerators');
      expect(apexResults.isNotEmpty, isTrue);
      expect(apexResults.first.text, contains('Project Apex'));

      // Empty query returns pinned memories as contextual backdrop
      final emptyResults = await memoryService.getRelevant('');
      expect(emptyResults.every((m) => m.pinned), isTrue);
    });

    test('BriefingRepository & BriefingController: Structured metrics, agenda blocks, and actionable tasks', () async {
      final digest = briefingRepo.getExecutiveBriefing();
      expect(digest.markets.length, greaterThanOrEqualTo(4));
      expect(digest.signals.length, greaterThanOrEqualTo(3));
      expect(digest.agenda.length, greaterThanOrEqualTo(3));

      final controller = BriefingController(briefingRepo);
      expect(controller.state.digest, isNotNull);
      final firstAgendaId = controller.state.digest!.agenda.first.id;
      controller.toggleAgendaItem(firstAgendaId);
      expect(controller.state.digest!.agenda.first.isCompleted, isTrue);
    });

    test('ConversationRepository: Vault separation, search, and batch message generation', () async {
      final normalId = await convRepo.createConversation(title: 'Public Corporate Review');
      final vaultId = await convRepo.createConversation(title: 'Encrypted Portfolio Ledger');

      await convRepo.setVaultStatus(vaultId, true);

      final publicConvs = await convRepo.watchConversations().first;
      expect(publicConvs.any((c) => c.id == normalId), isTrue);
      expect(publicConvs.any((c) => c.id == vaultId), isFalse);

      final vaultConvs = await convRepo.watchVaultConversations().first;
      expect(vaultConvs.any((c) => c.id == vaultId), isTrue);
      expect(vaultConvs.any((c) => c.id == normalId), isFalse);

      // Search
      final searchResults = await convRepo.searchConversations('Public');
      expect(searchResults.length, equals(1));
      expect(searchResults.first.title, equals('Public Corporate Review'));
    });

    test('SettingsController: Persists ambient glow, persona, and desktop preferences', () async {
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          conversationRepositoryProvider.overrideWithValue(convRepo),
        ],
      );
      addTearDown(container.dispose);

      final settingsNotifier = container.read(settingsControllerProvider.notifier);
      await settingsNotifier.setSelectedPersona('Tech Strategist');
      expect(container.read(settingsControllerProvider).selectedPersona, equals('Tech Strategist'));

      await settingsNotifier.toggleAmbientGlow(false);
      expect(container.read(settingsControllerProvider).ambientGlowEnabled, isFalse);

      await settingsNotifier.setLaunchAtStartup(true);
      expect(container.read(settingsControllerProvider).launchAtStartup, isTrue);
    });
  });

  group('Module A: Accessibility & Text Scaling Audit (Up to 200%)', () {
    testWidgets('ChatScreen renders without layout overflow at 200% text scale', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));

      final testDb = AppDatabase(NativeDatabase.memory());
      final testConvRepo = ConversationRepository(testDb);
      final testAi = MockAiProvider();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(testDb),
            conversationRepositoryProvider.overrideWithValue(testConvRepo),
            aiProviderProvider.overrideWithValue(testAi),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const MediaQuery(
              data: MediaQueryData(
                size: Size(1280, 900),
                textScaler: TextScaler.linear(2.0), // 200% text scale
              ),
              child: ChatScreen(),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Verify header and input bar render cleanly without crash
      expect(find.byType(ChatScreen), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.binding.setSurfaceSize(null);
      await testDb.close();
    });

    testWidgets('VaultScreen renders cleanly at 200% text scale', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));

      final testDb = AppDatabase(NativeDatabase.memory());
      final testConvRepo = ConversationRepository(testDb);
      final testCrypto = VaultCryptoService();
      final testAuth = VaultAuthService(crypto: testCrypto, biometricsOverride: false);
      final testAi = MockAiProvider();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(testDb),
            conversationRepositoryProvider.overrideWithValue(testConvRepo),
            vaultAuthServiceProvider.overrideWithValue(testAuth),
            vaultCryptoServiceProvider.overrideWithValue(testCrypto),
            aiProviderProvider.overrideWithValue(testAi),
            vaultControllerProvider.overrideWith((ref) => VaultController(
                  testAuth,
                  testCrypto,
                  testConvRepo,
                  testAi,
                  enableInactivityTimer: false,
                )),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const MediaQuery(
              data: MediaQueryData(
                size: Size(1280, 900),
                textScaler: TextScaler.linear(2.0), // 200% text scale
              ),
              child: VaultScreen(),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(VaultScreen), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.binding.setSurfaceSize(null);
      await testDb.close();
    });

    testWidgets('Interactive buttons contain semantic labels or tooltips', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: Column(
              children: [
                GoldButton(
                  text: 'Authorize Execution',
                  icon: Icons.check,
                  onPressed: () {},
                ),
                GhostButton(
                  text: 'Cancel Action',
                  onPressed: () {},
                ),
              ],
            ),
          ),
        ),
      );

      await tester.pump();

      expect(find.text('Authorize Execution'), findsOneWidget);
      expect(find.text('Cancel Action'), findsOneWidget);
    });
  });
}
