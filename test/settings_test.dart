import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/core/ai/ai_provider_provider.dart';
import 'package:hitech/core/ai/mock_ai_provider.dart';
import 'package:hitech/core/ai/models/ai_provider_config.dart';
import 'package:hitech/core/ai/services/api_key_vault_service.dart';
import 'package:hitech/core/theme/theme_provider.dart';
import 'package:hitech/data/database/app_database.dart';
import 'package:hitech/data/repositories/conversation_repository.dart';
import 'package:hitech/features/settings/presentation/settings_screen.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';
import 'package:hitech/features/vault/services/vault_auth_service.dart';
import 'package:hitech/features/vault/services/vault_crypto_service.dart';
import 'package:hitech/features/vault/state/vault_controller.dart';
import 'package:drift/native.dart';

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
    await db.close();
  });

  group('Full Executive Settings (Phase 4 Module E)', () {
    test('SettingsController manages preferences, persistence, and AI error toggle', () async {
      final container = ProviderContainer(
        overrides: [
          conversationRepositoryProvider.overrideWithValue(repo),
          mockAiProvider.overrideWithValue(mockAi),
          aiProviderProvider.overrideWithValue(mockAi),
          vaultControllerProvider.overrideWith((ref) => VaultController(
                VaultAuthService(crypto: VaultCryptoService(), biometricsOverride: false),
                VaultCryptoService(),
                repo,
                mockAi,
                enableInactivityTimer: false,
              )),
        ],
      );

      final controller = container.read(settingsControllerProvider.notifier);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final initialState = container.read(settingsControllerProvider);
      expect(initialState.language, equals('auto'));
      expect(initialState.selectedVoice, equals('Aura'));
      expect(initialState.selectedPersona, equals('Executive Advisor'));
      expect(initialState.simulateAiError, isFalse);

      // Change language
      await controller.setLanguage('hi');
      expect(container.read(settingsControllerProvider).language, equals('hi'));

      // Change voice & speech rate
      await controller.setSelectedVoice('Orion');
      await controller.setSpeechRate(1.25);
      expect(container.read(settingsControllerProvider).selectedVoice, equals('Orion'));
      expect(container.read(settingsControllerProvider).speechRate, equals(1.25));

      // Change persona
      await controller.setSelectedPersona('Tech Strategist');
      expect(container.read(settingsControllerProvider).selectedPersona, equals('Tech Strategist'));

      // Toggle simulate error
      await controller.toggleSimulateAiError(true);
      expect(container.read(settingsControllerProvider).simulateAiError, isTrue);
      expect(mockAi.forceError, isTrue);

      // Change auto-lock
      await controller.setAutoLockMinutes(5);
      expect(container.read(settingsControllerProvider).autoLockMinutes, equals(5));

      // API key persists encrypted in ApiKeyVaultService, never plaintext SharedPreferences
      await controller.setGeminiApiKey('AIzaSyD-SecretVaultTest12345');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('hitech_gemini_api_key'), isNull);
      expect(
        await container.read(apiKeyVaultServiceProvider).getApiKey(AiProviderType.gemini),
        equals('AIzaSyD-SecretVaultTest12345'),
      );

      // Export JSON string
      final jsonOutput = await controller.exportDataAsJsonString();
      expect(jsonOutput, contains('HiTech Executive Assistant'));
      expect(jsonOutput, contains('conversations'));

      container.dispose();
    });

    test('SettingsController migrates legacy plaintext Gemini key into encrypted vault', () async {
      SharedPreferences.setMockInitialValues({'hitech_gemini_api_key': 'AIzaSyD-LegacyMigrated99'});
      final container = ProviderContainer(
        overrides: [
          conversationRepositoryProvider.overrideWithValue(repo),
          mockAiProvider.overrideWithValue(mockAi),
          aiProviderProvider.overrideWithValue(mockAi),
          vaultControllerProvider.overrideWith((ref) => VaultController(
                VaultAuthService(crypto: VaultCryptoService(), biometricsOverride: false),
                VaultCryptoService(),
                repo,
                mockAi,
                enableInactivityTimer: false,
              )),
        ],
      );

      container.read(settingsControllerProvider);
      await Future<void>.delayed(const Duration(milliseconds: 60));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('hitech_gemini_api_key'), isNull);
      expect(container.read(settingsControllerProvider).geminiApiKey, equals('AIzaSyD-LegacyMigrated99'));
      expect(
        await container.read(apiKeyVaultServiceProvider).getApiKey(AiProviderType.gemini),
        equals('AIzaSyD-LegacyMigrated99'),
      );

      container.dispose();
    });

    testWidgets('SettingsScreen renders all executive modules and handles interactions',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 2200));

      final container = ProviderContainer(
        overrides: [
          conversationRepositoryProvider.overrideWithValue(repo),
          mockAiProvider.overrideWithValue(mockAi),
          aiProviderProvider.overrideWithValue(mockAi),
          vaultControllerProvider.overrideWith((ref) => VaultController(
                VaultAuthService(crypto: VaultCryptoService(), biometricsOverride: false),
                VaultCryptoService(),
                repo,
                mockAi,
                enableInactivityTimer: false,
              )),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              body: SettingsScreen(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verify sections
      expect(find.text('Aesthetic Theme & Atmosphere'), findsOneWidget);
      expect(find.text('Language & Executive Localization'), findsOneWidget);
      expect(find.text('Neural Voice Synthesis'), findsOneWidget);
      expect(find.text('Executive Persona & Tone'), findsOneWidget);
      expect(find.text('Autonomous Workflows & Routines'), findsOneWidget);
      expect(find.text('Data Sovereignty & Security'), findsOneWidget);
      expect(find.text('Developer & System Diagnostics'), findsOneWidget);

      // Theme toggle tap
      expect(find.text('Light'), findsOneWidget);
      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();
      expect(container.read(themeModeProvider), equals(ThemeMode.light));

      // Language pill tap
      final hindiPill = find.text('हिन्दी (Hindi)');
      expect(hindiPill, findsOneWidget);
      await tester.ensureVisible(hindiPill);
      await tester.pumpAndSettle();
      await tester.tap(hindiPill);
      await tester.pumpAndSettle();
      expect(container.read(settingsControllerProvider).language, equals('hi'));

      // Voice test button
      final testVoiceBtn = find.text('Test Voice Audio Sample');
      expect(testVoiceBtn, findsOneWidget);
      await tester.ensureVisible(testVoiceBtn);
      await tester.pumpAndSettle();
      await tester.tap(testVoiceBtn);
      await tester.pump();
      expect(find.textContaining('Sample speech playing'), findsOneWidget);

      // Persona tap
      expect(find.text('Concise Operator'), findsOneWidget);
      await tester.tap(find.text('Concise Operator'));
      await tester.pumpAndSettle();
      expect(container.read(settingsControllerProvider).selectedPersona, equals('Concise Operator'));

      // Export JSON tap
      final exportBtn = find.text('Export Data (JSON)');
      expect(exportBtn, findsOneWidget);
      await tester.ensureVisible(exportBtn);
      await tester.pumpAndSettle();
      await tester.tap(exportBtn);
      await tester.pumpAndSettle();

      // Dialog appears
      expect(find.text('Exported Data (JSON)'), findsOneWidget);
      expect(find.text('Copy JSON'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      // AI Error simulation switch
      final errorSwitch = find.byKey(const Key('simulate_ai_error_switch'));
      await tester.ensureVisible(errorSwitch);
      await tester.pumpAndSettle();
      await tester.tap(errorSwitch);
      await tester.pumpAndSettle();
      expect(container.read(settingsControllerProvider).simulateAiError, isTrue);

      // Clean up focus/timers
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();

      container.dispose();
      await tester.binding.setSurfaceSize(null);
    });
  });
}
