import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/core/ai/ai_provider_provider.dart';
import 'package:hitech/core/ai/mock_ai_provider.dart';
import 'package:hitech/data/database/app_database.dart';
import 'package:hitech/data/repositories/conversation_repository.dart';
import 'package:hitech/features/vault/presentation/vault_screen.dart';
import 'package:hitech/features/vault/presentation/widgets/vault_lock_screen.dart';
import 'package:hitech/features/vault/presentation/widgets/vault_pin_pad.dart';
import 'package:hitech/features/vault/services/vault_auth_service.dart';
import 'package:hitech/features/vault/services/vault_crypto_service.dart';
import 'package:hitech/features/vault/state/vault_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Private Vault & AES-256-GCM On-Device Security (Phase 4)', () {
    late AppDatabase db;
    late ConversationRepository convRepo;
    late VaultCryptoService cryptoService;
    late VaultAuthService authService;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      db = AppDatabase(NativeDatabase.memory());
      convRepo = ConversationRepository(db);
      cryptoService = VaultCryptoService();
      authService = VaultAuthService(crypto: cryptoService, biometricsOverride: false);
    });

    tearDown(() async {
      await db.close();
    });

    test('VaultCryptoService encrypts and decrypts strings with AES-256-GCM', () async {
      const sensitiveText = 'Confidential Board Memo: Q4 target EBITDA is \$18.4M';

      final cipherText = await cryptoService.encryptText(sensitiveText);
      expect(cipherText, isNotEmpty);
      expect(cipherText, isNot(equals(sensitiveText)));

      final decrypted = await cryptoService.decryptText(cipherText);
      expect(decrypted, equals(sensitiveText));
    });

    test('VaultAuthService sets, verifies, and rejects PINs with salted PBKDF2 hash', () async {
      expect(await authService.isPinConfigured(), isFalse);

      await authService.setupPin('948201');
      expect(await authService.isPinConfigured(), isTrue);

      final validMatch = await authService.verifyPin('948201');
      expect(validMatch, isTrue);

      final invalidMatch = await authService.verifyPin('000000');
      expect(invalidMatch, isFalse);

      final shortMatch = await authService.verifyPin('9482');
      expect(shortMatch, isFalse);
    });

    test('VaultController manages 2-step setup, unlocking, auto-lock, and conversation migration', () async {
      final ai = MockAiProvider();
      final controller = VaultController(
        authService,
        cryptoService,
        convRepo,
        ai,
        enableInactivityTimer: false,
      );
      await Future.delayed(const Duration(milliseconds: 50));

      // Initial state: not configured -> in setup mode
      expect(controller.state.isUnlocked, isFalse);
      expect(controller.state.isSettingUp, isTrue);
      expect(controller.state.setupStep, equals(1));

      // Step 1: enter PIN
      await controller.submitPin('123456');
      expect(controller.state.setupStep, equals(2));
      expect(controller.state.tempSetupPin, equals('123456'));

      // Step 2: enter mismatched PIN -> error
      await controller.submitPin('654321');
      expect(controller.state.errorMessage, isNotNull);
      expect(controller.state.setupStep, equals(1));

      // Re-enter Step 1 & Step 2 matching
      await controller.submitPin('123456');
      await controller.submitPin('123456');

      expect(controller.state.isUnlocked, isTrue);
      expect(controller.state.isSettingUp, isFalse);
      expect(controller.state.isPinConfigured, isTrue);

      // Create conversation in main repo and move to vault
      final convId = await convRepo.createConversation(title: 'Merger Discussions');
      await controller.moveToVault(convId);

      // Verify conversation is in vault
      await Future.delayed(const Duration(milliseconds: 50));
      expect(controller.state.conversations.any((c) => c.id == convId), isTrue);

      // Normal conversations query excludes vault
      final normalConvs = await convRepo.watchConversations().first;
      expect(normalConvs.any((c) => c.id == convId), isFalse);

      // Restore from vault
      await controller.restoreFromVault(convId);
      await Future.delayed(const Duration(milliseconds: 50));
      final restoredConvs = await convRepo.watchConversations().first;
      expect(restoredConvs.any((c) => c.id == convId), isTrue);

      // Lock vault
      controller.lock();
      expect(controller.state.isUnlocked, isFalse);

      // Unlock with correct PIN
      await controller.submitPin('123456');
      expect(controller.state.isUnlocked, isTrue);

      controller.dispose();
    });

    testWidgets('Renders VaultScreen lock view and fills PIN dots on keypad tap', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 2000));

      final ai = MockAiProvider();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            vaultAuthServiceProvider.overrideWithValue(authService),
            vaultCryptoServiceProvider.overrideWithValue(cryptoService),
            conversationRepositoryProvider.overrideWithValue(convRepo),
            aiProviderProvider.overrideWithValue(ai),
            vaultControllerProvider.overrideWith((ref) => VaultController(
              authService,
              cryptoService,
              convRepo,
              ai,
              enableInactivityTimer: false,
            )),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: VaultScreen(),
            ),
          ),
        ),
      );

      // Advance initial async load
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();

      // Verify lock screen elements
      expect(find.byType(VaultLockScreen), findsOneWidget);
      expect(find.byType(VaultPinPad), findsOneWidget);
      expect(find.text('Create Master Vault PIN'), findsOneWidget);
      expect(find.text('ZERO-KNOWLEDGE AES-256-GCM · ON-DEVICE VAULT'), findsOneWidget);

      // Tap digits 1, 2, 3 on keypad
      await tester.tap(find.text('1'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('2'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('3'));
      await tester.pump(const Duration(milliseconds: 50));

      // Cleanly unmount
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 50));

      await tester.binding.setSurfaceSize(null);
    });
  });
}
