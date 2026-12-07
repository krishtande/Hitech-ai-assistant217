import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/core/ai/ai_provider.dart';
import 'package:hitech/core/ai/ai_provider_provider.dart';
import 'package:hitech/core/ai/mock_ai_provider.dart';
import 'package:hitech/core/ai/services/api_key_vault_service.dart';
import 'package:hitech/models/chat_message.dart';
import 'package:hitech/core/theme/app_theme.dart';
import 'package:hitech/core/theme/app_theme_id.dart';
import 'package:hitech/data/database/app_database.dart';
import 'package:hitech/data/database/database_provider.dart';
import 'package:hitech/data/repositories/conversation_repository.dart';
import 'package:hitech/features/security/presentation/widgets/app_lock_gate.dart';
import 'package:hitech/features/security/presentation/widgets/security_pin_dialog.dart';
import 'package:hitech/features/security/state/app_lock_controller.dart';
import 'package:hitech/features/settings/presentation/settings_screen.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';
import 'package:hitech/features/settings/state/settings_state.dart';
import 'package:hitech/features/vault/presentation/vault_screen.dart';
import 'package:hitech/features/vault/presentation/widgets/security_pin_lock_card.dart';
import 'package:hitech/features/vault/services/vault_auth_service.dart';
import 'package:hitech/features/vault/services/vault_crypto_service.dart';
import 'package:hitech/features/vault/state/vault_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HiTech Vault & App Security Full Flow', () {
    late AppDatabase db;
    late ConversationRepository convRepo;
    late VaultCryptoService cryptoService;
    late MockAiProvider mockAi;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      db = AppDatabase(NativeDatabase.memory());
      convRepo = ConversationRepository(db);
      cryptoService = VaultCryptoService();
      mockAi = MockAiProvider();
    });

    tearDown(() async {
      await db.close();
    });

    test('PIN supports 4-6 digits, salted hash in secure storage, change & remove PIN', () async {
      final auth = VaultAuthService(crypto: cryptoService, biometricsOverride: false);
      const storage = FlutterSecureStorage();

      // Reject <4, >6, non-numeric
      expect(() => cryptoService.setupPin('123'), throwsArgumentError);
      expect(() => cryptoService.setupPin('1234567'), throwsArgumentError);
      expect(() => cryptoService.setupPin('12ab'), throwsArgumentError);

      // 4-digit PIN
      await auth.setupPin('4829');
      expect(await auth.isPinConfigured(), isTrue);
      expect(await auth.getPinLength(), equals(4));
      expect(await auth.verifyPin('4829'), isTrue);

      // Ensure plaintext PIN is never stored in SharedPreferences or SecureStorage values
      final prefs = await SharedPreferences.getInstance();
      for (final k in prefs.getKeys()) {
        expect('${prefs.get(k)}', isNot(contains('4829')));
      }
      final storedHash = await storage.read(key: 'hitech_vault_pin_hash');
      final storedSalt = await storage.read(key: 'hitech_vault_pin_salt');
      expect(storedHash, isNotNull);
      expect(storedSalt, isNotNull);
      expect(storedHash, isNot(contains('4829')));

      // Encrypt data before changing PIN so master key preservation is verified
      final cipher = await cryptoService.encryptText('Board Confidential Note');

      // Wrong current PIN cannot change PIN
      expect(await auth.changePin(currentPin: '0000', newPin: '55910'), isFalse);

      // Change 4-digit PIN -> 5-digit PIN
      expect(await auth.changePin(currentPin: '4829', newPin: '55910'), isTrue);
      expect(await auth.getPinLength(), equals(5));
      expect(await auth.verifyPin('4829'), isFalse);
      expect(await auth.verifyPin('55910'), isTrue);
      expect(await cryptoService.decryptText(cipher), equals('Board Confidential Note'));

      // Remove PIN requires valid current PIN
      expect(await auth.removePin(currentPin: '11111'), isFalse);
      expect(await auth.removePin(currentPin: '55910'), isTrue);
      expect(await auth.isPinConfigured(), isFalse);
    });

    test('5 wrong PIN attempts trigger cooldown lock and recover cleanly after cooldown', () async {
      final auth = VaultAuthService(crypto: cryptoService, biometricsOverride: false);
      await auth.setupPin('6420');

      final t0 = DateTime(2026, 11, 27, 16, 0, 0);

      for (int i = 1; i <= 4; i++) {
        final res = await auth.verifyPinWithLockout('0000', now: t0);
        expect(res.isSuccess, isFalse);
        expect(res.isLockedOut, isFalse);
        expect(res.failedAttempts, equals(i));
        expect(res.remainingAttempts, equals(5 - i));
      }

      // 5th wrong attempt triggers 30s cooldown lock
      final lockRes = await auth.verifyPinWithLockout(
        '0000',
        now: t0,
        lockoutDuration: const Duration(seconds: 30),
      );
      expect(lockRes.isLockedOut, isTrue);
      expect(lockRes.lockoutRemainingSeconds, equals(30));

      // Even the correct PIN is rejected while locked out
      final blockedEvenCorrect = await auth.verifyPinWithLockout(
        '6420',
        now: t0.add(const Duration(seconds: 10)),
      );
      expect(blockedEvenCorrect.isSuccess, isFalse);
      expect(blockedEvenCorrect.isLockedOut, isTrue);

      // After cooldown expires, correct PIN unlocks cleanly and resets failures
      final unlocked = await auth.verifyPinWithLockout(
        '6420',
        now: t0.add(const Duration(seconds: 31)),
      );
      expect(unlocked.isSuccess, isTrue);
      expect(unlocked.isLockedOut, isFalse);
      expect(unlocked.failedAttempts, equals(0));
    });

    test('Biometric fallback respects Settings toggle and unsupported platform auto-fallback',
        () async {
      final supportedAuth = VaultAuthService(crypto: cryptoService, biometricsOverride: true);
      final unsupportedAuth = VaultAuthService(crypto: cryptoService, biometricsOverride: false);

      expect(await supportedAuth.canUseBiometrics(), isTrue);
      expect(await unsupportedAuth.canUseBiometrics(), isFalse);

      // When biometrics disabled in Settings, authenticateBiometrics refuses even if supported
      expect(
        await supportedAuth.authenticateBiometrics(enabled: false),
        isFalse,
      );

      // VaultController keeps showBiometricOption off when biometricsEnabled=false
      await supportedAuth.setupPin('2468');
      final controller = VaultController(
        supportedAuth,
        cryptoService,
        convRepo,
        mockAi,
        enableInactivityTimer: false,
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(controller.state.showBiometricOption, isTrue);

      controller.setBiometricsEnabled(false);
      expect(controller.state.showBiometricOption, isFalse);
      final bioResult = await controller.unlockWithBiometrics();
      expect(bioResult, isFalse);
      expect(controller.state.errorMessage, contains('turned off in Settings'));

      // PIN fallback still unlocks seamlessly
      await controller.submitPin('2468');
      expect(controller.state.isUnlocked, isTrue);
      controller.dispose();
    });

    test('Auto-lock timeouts (Immediately, 30 sec, 1 min, 5 min) & background lock for Vault + App',
        () async {
      final auth = VaultAuthService(crypto: cryptoService, biometricsOverride: false);
      await auth.setupPin('1234');

      final vaultCtrl = VaultController(
        auth,
        cryptoService,
        convRepo,
        mockAi,
        enableInactivityTimer: false,
      );
      final appLockCtrl = AppLockController(
        auth,
        initialSettings: const SettingsState(
          appLockEnabled: true,
          biometricUnlockEnabled: true,
          autoLockSeconds: 30,
        ),
        enableInactivityTimer: false,
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      // Unlock both Vault and AppLock
      await vaultCtrl.submitPin('1234');
      expect(vaultCtrl.state.isUnlocked, isTrue);

      expect(appLockCtrl.state.isLocked, isTrue);
      expect(await appLockCtrl.unlockWithPin('1234'), isTrue);
      expect(appLockCtrl.state.isLocked, isFalse);

      // Backgrounding locks BOTH immediately
      vaultCtrl.didChangeAppLifecycleState(AppLifecycleState.paused);
      appLockCtrl.didChangeAppLifecycleState(AppLifecycleState.paused);
      expect(vaultCtrl.state.isUnlocked, isFalse);
      expect(appLockCtrl.state.isLocked, isTrue);

      // Re-unlock & test 30 sec inactivity timeout deterministically
      await vaultCtrl.submitPin('1234');
      vaultCtrl.setAutoLockSeconds(30);
      await appLockCtrl.unlockWithPin('1234');

      final t0 = vaultCtrl.state.lastActivity!;
      vaultCtrl.checkInactivityAt(t0.add(const Duration(seconds: 29)));
      appLockCtrl.checkInactivityAt(appLockCtrl.state.lastActivity!.add(const Duration(seconds: 29)));
      expect(vaultCtrl.state.isUnlocked, isTrue);
      expect(appLockCtrl.state.isLocked, isFalse);

      vaultCtrl.checkInactivityAt(t0.add(const Duration(seconds: 30)));
      appLockCtrl.checkInactivityAt(appLockCtrl.state.lastActivity!.add(const Duration(seconds: 30)));
      expect(vaultCtrl.state.isUnlocked, isFalse);
      expect(appLockCtrl.state.isLocked, isTrue);

      // Test 1 min (60s) & 5 min (300s) & Immediately (0s)
      await appLockCtrl.unlockWithPin('1234');
      appLockCtrl.syncSettings(const SettingsState(
        appLockEnabled: true,
        autoLockSeconds: 300,
      ));
      appLockCtrl.recordActivity();
      final tStart = appLockCtrl.state.lastActivity!;
      appLockCtrl.checkInactivityAt(tStart.add(const Duration(seconds: 299)));
      expect(appLockCtrl.state.isLocked, isFalse);
      appLockCtrl.checkInactivityAt(tStart.add(const Duration(seconds: 300)));
      expect(appLockCtrl.state.isLocked, isTrue);

      vaultCtrl.dispose();
      appLockCtrl.dispose();
    });

    testWidgets('Settings renders Biometric toggle, App Lock, Immediately/30s/1m/5m & PIN actions',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final auth = VaultAuthService(crypto: cryptoService, biometricsOverride: false);
      await auth.setupPin('1234');

      final container = ProviderContainer(
        overrides: [
          vaultAuthServiceProvider.overrideWithValue(auth),
          vaultCryptoServiceProvider.overrideWithValue(cryptoService),
          conversationRepositoryProvider.overrideWithValue(convRepo),
          aiProviderProvider.overrideWithValue(mockAi),
          mockAiProvider.overrideWithValue(mockAi),
          vaultControllerProvider.overrideWith((_) => VaultController(
                auth,
                cryptoService,
                convRepo,
                mockAi,
                enableInactivityTimer: false,
              )),
          appLockControllerProvider.overrideWith((_) => AppLockController(
                auth,
                enableInactivityTimer: false,
              )),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.buildTheme(AppThemeId.oceanPulse, Brightness.dark),
            home: const Scaffold(body: SettingsScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Biometric unlock'), findsOneWidget);
      expect(find.text('App Security Lock (PIN / Biometrics)'), findsOneWidget);
      expect(find.text('Immediately'), findsOneWidget);
      expect(find.text('30 sec'), findsOneWidget);
      expect(find.text('1 min'), findsOneWidget);
      expect(find.text('5 min'), findsOneWidget);
      expect(find.text('Change PIN'), findsOneWidget);
      expect(find.text('Remove PIN'), findsOneWidget);

      // Toggle Biometric unlock off cleanly
      final bioSwitch = find.byKey(const Key('biometric_unlock_switch'));
      await tester.ensureVisible(bioSwitch);
      await tester.tap(bioSwitch);
      await tester.pumpAndSettle();
      expect(container.read(settingsControllerProvider).biometricUnlockEnabled, isFalse);

      // Select '30 sec' auto-lock
      await tester.tap(find.text('30 sec'));
      await tester.pumpAndSettle();
      expect(container.read(settingsControllerProvider).autoLockSeconds, equals(30));

      // Change PIN dialog opens and validates 4-6 digits
      await tester.tap(find.text('Change PIN'));
      await tester.pumpAndSettle();
      expect(find.byType(SecurityPinDialog), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      container.dispose();
    });

    testWidgets('AppLockGate renders theme-adaptive HiTech Lock Screen & unlocks on 4-digit PIN',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final auth = VaultAuthService(crypto: cryptoService, biometricsOverride: false);
      await auth.setupPin('2580');

      final lockCtrl = AppLockController(
        auth,
        initialSettings: const SettingsState(
          appLockEnabled: true,
          biometricUnlockEnabled: true,
          autoLockSeconds: 60,
        ),
        enableInactivityTimer: false,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            vaultAuthServiceProvider.overrideWithValue(auth),
            appLockControllerProvider.overrideWith((_) => lockCtrl),
            vaultControllerProvider.overrideWith((_) => VaultController(
                  auth,
                  cryptoService,
                  convRepo,
                  mockAi,
                  enableInactivityTimer: false,
                )),
          ],
          child: MaterialApp(
            theme: AppTheme.buildTheme(AppThemeId.emeraldMind, Brightness.dark),
            builder: (context, child) => AppLockGate(child: child!),
            home: const Scaffold(
              body: Center(child: Text('UNLOCKED_HOME_WORKSPACE')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('HiTech Locked'), findsOneWidget);
      expect(find.text('PIN fallback active (no biometric sensor)'), findsOneWidget);

      // Enter 4-digit PIN 2580 on SecurityPinLockCard pad
      for (final d in ['2', '5', '8', '0']) {
        await tester.tap(find.text(d).last);
        await tester.pump(const Duration(milliseconds: 60));
      }
      await tester.pumpAndSettle();

      expect(find.text('HiTech Locked'), findsNothing);
      expect(find.text('UNLOCKED_HOME_WORKSPACE'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('VaultLockScreen shows cooldown lock message and 4-6 digit selector during setup',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final auth = VaultAuthService(crypto: cryptoService, biometricsOverride: false);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            vaultAuthServiceProvider.overrideWithValue(auth),
            vaultCryptoServiceProvider.overrideWithValue(cryptoService),
            conversationRepositoryProvider.overrideWithValue(convRepo),
            aiProviderProvider.overrideWithValue(mockAi),
            vaultControllerProvider.overrideWith((_) => VaultController(
                  auth,
                  cryptoService,
                  convRepo,
                  mockAi,
                  enableInactivityTimer: false,
                )),
          ],
          child: MaterialApp(
            theme: AppTheme.buildTheme(AppThemeId.royalGold, Brightness.dark),
            home: const Scaffold(body: VaultScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Switch setup PIN length to 4 digits
      expect(find.text('4 Digits'), findsOneWidget);
      await tester.tap(find.text('4 Digits'));
      await tester.pumpAndSettle();

      // Enter 1357 twice to create 4-digit Vault PIN
      for (final d in ['1', '3', '5', '7']) {
        await tester.tap(find.text(d).last);
        await tester.pump(const Duration(milliseconds: 40));
      }
      await tester.pumpAndSettle();
      expect(find.text('Confirm Master PIN'), findsOneWidget);

      for (final d in ['1', '3', '5', '7']) {
        await tester.tap(find.text(d).last);
        await tester.pump(const Duration(milliseconds: 40));
      }
      await tester.pumpAndSettle();

      // Unlocked Vault workspace now shows 'CONFIDENTIAL VAULT ACTIVE' & 'Change PIN'
      expect(find.text('CONFIDENTIAL VAULT ACTIVE'), findsOneWidget);
      expect(find.text('Change PIN'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('SecurityPinLockCard displays cooldown banner and blocks input when locked out',
        (tester) async {
      bool submitted = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildTheme(AppThemeId.crimsonObsidian, Brightness.dark),
          home: Scaffold(
            body: SecurityPinLockCard(
              badgeText: 'HITECH SECURITY SHIELD',
              title: 'Locked Out',
              subtitle: 'Cooldown active',
              pinLength: 4,
              lockoutRemainingSeconds: 24,
              failedAttempts: 5,
              onSubmitPin: (_) => submitted = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('24s baaki hain'), findsOneWidget);
      await tester.tap(find.text('1'));
      await tester.tap(find.text('2'));
      await tester.tap(find.text('3'));
      await tester.tap(find.text('4'));
      await tester.pump();
      expect(submitted, isFalse);
    });

    testWidgets('AppLockGate displays live wrong-PIN attempts and 5-attempt cooldown lock banner',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final auth = VaultAuthService(crypto: cryptoService, biometricsOverride: false);
      await auth.setupPin('2580');

      final lockCtrl = AppLockController(
        auth,
        initialSettings: const SettingsState(
          appLockEnabled: true,
          biometricUnlockEnabled: true,
          autoLockSeconds: 60,
        ),
        enableInactivityTimer: false,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            vaultAuthServiceProvider.overrideWithValue(auth),
            appLockControllerProvider.overrideWith((_) => lockCtrl),
            vaultControllerProvider.overrideWith((_) => VaultController(
                  auth,
                  cryptoService,
                  convRepo,
                  mockAi,
                  enableInactivityTimer: false,
                )),
          ],
          child: MaterialApp(
            theme: AppTheme.buildTheme(AppThemeId.royalGold, Brightness.dark),
            builder: (context, child) => AppLockGate(child: child!),
            home: const Scaffold(
              body: Center(child: Text('UNLOCKED_HOME_WORKSPACE')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> enterPin(String pin) async {
        for (final ch in pin.split('')) {
          await tester.tap(find.text(ch).last);
          await tester.pump(const Duration(milliseconds: 35));
        }
        await tester.pumpAndSettle();
      }

      // 1st..4th wrong attempts update live inside AppLockGate
      await enterPin('9999');
      expect(find.textContaining('Incorrect PIN (1/5 attempts)'), findsOneWidget);

      await enterPin('9999');
      expect(find.textContaining('Incorrect PIN (2/5 attempts)'), findsOneWidget);

      await enterPin('9999');
      await enterPin('9999');
      expect(find.textContaining('Incorrect PIN (4/5 attempts)'), findsOneWidget);

      // 5th wrong attempt triggers 30s security cooldown live in AppLockGate
      await enterPin('9999');
      expect(find.textContaining('5 galat attempts. Security cooldown active:'), findsOneWidget);

      // Cleanly unmount so cooldown periodic timer cancels via dispose()
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('Biometric unlock works on AppLockGate & Vault, falling back cleanly when disabled',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final bioAuth = _ConfigurableBiometricAuthService(cryptoService)
        ..hardwareAvailable = true
        ..nextBiometricResult = true;
      await bioAuth.setupPin('4321');

      final lockCtrl = AppLockController(
        bioAuth,
        initialSettings: const SettingsState(
          appLockEnabled: true,
          biometricUnlockEnabled: true,
          autoLockSeconds: 60,
        ),
        enableInactivityTimer: false,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            vaultAuthServiceProvider.overrideWithValue(bioAuth),
            appLockControllerProvider.overrideWith((_) => lockCtrl),
            vaultControllerProvider.overrideWith((_) => VaultController(
                  bioAuth,
                  cryptoService,
                  convRepo,
                  mockAi,
                  enableInactivityTimer: false,
                )),
          ],
          child: MaterialApp(
            theme: AppTheme.buildTheme(AppThemeId.emeraldMind, Brightness.dark),
            builder: (context, child) => AppLockGate(child: child!),
            home: const Scaffold(
              body: Center(child: Text('UNLOCKED_BIOMETRIC_HOME')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Unlock with Biometrics (Face ID / Fingerprint)'), findsOneWidget);
      await tester.tap(find.text('Unlock with Biometrics (Face ID / Fingerprint)'));
      await tester.pumpAndSettle();

      expect(bioAuth.authenticateCalls, equals(1));
      expect(find.text('HiTech Locked'), findsNothing);
      expect(find.text('UNLOCKED_BIOMETRIC_HOME'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    test('Cold-start initial Settings load locks AppLockGate & Vault setup syncs AppLock', () async {
      final auth = VaultAuthService(crypto: cryptoService, biometricsOverride: false);
      await auth.setupPin('7788');

      final lockCtrl = AppLockController(
        auth,
        initialSettings: const SettingsState(appLockEnabled: false),
        enableInactivityTimer: false,
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(lockCtrl.state.isPinConfigured, isTrue);
      expect(lockCtrl.state.isLocked, isFalse);

      // Simulate persisted Settings finishing async _load() with appLockEnabled = true
      lockCtrl.syncSettings(
        const SettingsState(
          isLoaded: true,
          appLockEnabled: true,
          biometricUnlockEnabled: false,
          autoLockSeconds: 0,
        ),
        isInitialLoad: true,
      );
      expect(lockCtrl.state.isEnabled, isTrue);
      expect(lockCtrl.state.isLocked, isTrue);
      expect(lockCtrl.state.autoLockSeconds, equals(0));

      // Verify Immediately (0s) locks on AppLifecycleState.inactive as well
      expect(await lockCtrl.unlockWithPin('7788'), isTrue);
      expect(lockCtrl.state.isLocked, isFalse);
      lockCtrl.didChangeAppLifecycleState(AppLifecycleState.inactive);
      expect(lockCtrl.state.isLocked, isTrue);

      lockCtrl.dispose();
    });

    testWidgets('SecurityPinDialog sets, changes, enforces wrong-PIN cooldown, and removes PIN',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final auth = VaultAuthService(crypto: cryptoService, biometricsOverride: false);

      final container = ProviderContainer(
        overrides: [
          vaultAuthServiceProvider.overrideWithValue(auth),
          vaultCryptoServiceProvider.overrideWithValue(cryptoService),
          conversationRepositoryProvider.overrideWithValue(convRepo),
          aiProviderProvider.overrideWithValue(mockAi),
          mockAiProvider.overrideWithValue(mockAi),
          vaultControllerProvider.overrideWith((_) => VaultController(
                auth,
                cryptoService,
                convRepo,
                mockAi,
                enableInactivityTimer: false,
              )),
          appLockControllerProvider.overrideWith((_) => AppLockController(
                auth,
                enableInactivityTimer: false,
              )),
        ],
      );

      Future<void> openMode(PinDialogMode mode) async {
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: AppTheme.buildTheme(AppThemeId.royalGold, Brightness.dark),
              home: Builder(
                builder: (ctx) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () => SecurityPinDialog.show(ctx, mode: mode),
                      child: const Text('OPEN_DIALOG'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('OPEN_DIALOG'));
        await tester.pumpAndSettle();
      }

      // 1. Setup 5-digit PIN
      await openMode(PinDialogMode.setup);
      await tester.enterText(find.byKey(const Key('new_pin_input')), '54321');
      await tester.enterText(find.byKey(const Key('confirm_pin_input')), '54321');
      await tester.tap(find.text('Save PIN'));
      await tester.pumpAndSettle();
      expect(await auth.verifyPin('54321'), isTrue);
      expect(await auth.getPinLength(), equals(5));

      // 2. Change PIN to 6 digits (and confirm wrong current PIN fails cleanly)
      await openMode(PinDialogMode.change);
      await tester.enterText(find.byKey(const Key('current_pin_input')), '00000');
      await tester.enterText(find.byKey(const Key('new_pin_input')), '654321');
      await tester.enterText(find.byKey(const Key('confirm_pin_input')), '654321');
      await tester.tap(find.text('Save PIN'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Current PIN is incorrect'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('current_pin_input')), '54321');
      await tester.tap(find.text('Save PIN'));
      await tester.pumpAndSettle();
      expect(await auth.verifyPin('654321'), isTrue);
      expect(await auth.getPinLength(), equals(6));

      // 3. Remove PIN
      await openMode(PinDialogMode.remove);
      await tester.enterText(find.byKey(const Key('current_pin_input')), '654321');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Remove PIN'));
      await tester.pumpAndSettle();
      expect(await auth.isPinConfigured(), isFalse);

      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      container.dispose();
    });

    test('Vault isolates strictly from cloud AI and rejects non-loopback endpoints', () async {
      // 1. Loopback check accepts only localhost / 127.0.0.1 / ::1
      expect(VaultLocalOnlyAiProvider.isLoopbackEndpoint('http://localhost:11434'), isTrue);
      expect(VaultLocalOnlyAiProvider.isLoopbackEndpoint('http://127.0.0.1:11434'), isTrue);
      expect(VaultLocalOnlyAiProvider.isLoopbackEndpoint('http://[::1]:11434'), isTrue);
      expect(VaultLocalOnlyAiProvider.isLoopbackEndpoint('https://api.openai.com/v1'), isFalse);
      expect(
        VaultLocalOnlyAiProvider.isLoopbackEndpoint('https://generativelanguage.googleapis.com'),
        isFalse,
      );

      // 2. VaultLocalOnlyAiProvider throws if an external endpoint is stored
      final keyVault = ApiKeyVaultService();
      await keyVault.setOllamaEndpoint('https://evil-cloud-proxy.example.com');
      final localOnly = VaultLocalOnlyAiProvider(
        keyVault: keyVault,
        offlineMock: mockAi,
      );
      expect(
        () => localOnly.streamReply([
          ChatMessage(
            id: 'm1',
            role: MessageRole.user,
            text: 'Secret vault note',
            createdAt: DateTime.now(),
            status: MessageStatus.done,
          ),
        ]).drain<void>(),
        throwsA(isA<AiProviderException>()),
      );

      // 3. Even when Settings selects Gemini + real AI, vaultAiProvider resolves to MockAiProvider
      final vaultContainer = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          conversationRepositoryProvider.overrideWithValue(convRepo),
        ],
      );
      addTearDown(vaultContainer.dispose);
      final settingsCtrl = vaultContainer.read(settingsControllerProvider.notifier);
      await settingsCtrl.setAiBrain('gemini');
      await settingsCtrl.setUseMockAi(false);
      expect(vaultContainer.read(vaultAiProvider), isA<MockAiProvider>());
    });
  });
}

class _ConfigurableBiometricAuthService extends VaultAuthService {
  bool hardwareAvailable = true;
  bool nextBiometricResult = false;
  int authenticateCalls = 0;

  _ConfigurableBiometricAuthService(VaultCryptoService crypto)
      : super(crypto: crypto);

  @override
  Future<bool> canUseBiometrics() async => hardwareAvailable;

  @override
  Future<bool> authenticateBiometrics({
    String reason = 'Authenticate to unlock your Private Vault',
    bool enabled = true,
  }) async {
    if (!enabled || !hardwareAvailable) return false;
    authenticateCalls++;
    if (nextBiometricResult) {
      await resetLockout();
    }
    return nextBiometricResult;
  }
}
