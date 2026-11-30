import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hitech/core/ai/ai_provider_provider.dart';
import 'package:hitech/core/ai/mock_ai_provider.dart';
import 'package:hitech/data/database/app_database.dart';
import 'package:hitech/data/repositories/conversation_repository.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';
import 'package:hitech/features/shell/presentation/widgets/desktop_sidebar.dart';
import 'package:hitech/features/shell/presentation/widgets/desktop_title_bar.dart';
import 'package:hitech/features/shell/presentation/widgets/shortcuts_cheat_sheet_dialog.dart';
import 'package:hitech/features/vault/services/vault_auth_service.dart';
import 'package:hitech/features/vault/services/vault_crypto_service.dart';
import 'package:hitech/features/vault/state/vault_controller.dart';
import 'package:hitech/data/database/database_provider.dart';
import 'package:hitech/shared/widgets/ambient_glow_background.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late ConversationRepository repo;
  late MockAiProvider mockAi;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    SharedPreferences.setMockInitialValues({});
    db = AppDatabase(NativeDatabase.memory());
    repo = ConversationRepository(db);
    mockAi = MockAiProvider();
  });

  tearDown(() async {
    await db.close();
  });

  group('Phase 5: Desktop Sidebar State & Resizing', () {
    test('desktopSidebarWidthProvider defaults to 270.0 and updates within bounds', () {
      final container = ProviderContainer();
      expect(container.read(desktopSidebarWidthProvider), equals(270.0));

      container.read(desktopSidebarWidthProvider.notifier).state = 320.0;
      expect(container.read(desktopSidebarWidthProvider), equals(320.0));
    });

    test('desktopSidebarCollapsedProvider defaults to false and toggles rail mode', () {
      final container = ProviderContainer();
      expect(container.read(desktopSidebarCollapsedProvider), isFalse);

      container.read(desktopSidebarCollapsedProvider.notifier).state = true;
      expect(container.read(desktopSidebarCollapsedProvider), isTrue);
    });
  });

  group('Phase 5: SettingsController Desktop & Animation Integration', () {
    test('closeToTray, launchAtStartup, and ambientGlow toggles update state and persist', () async {
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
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

      expect(container.read(settingsControllerProvider).closeToTray, isFalse);
      expect(container.read(settingsControllerProvider).launchAtStartup, isFalse);
      expect(container.read(settingsControllerProvider).ambientGlowEnabled, isTrue);

      await controller.setCloseToTray(true);
      expect(container.read(settingsControllerProvider).closeToTray, isTrue);

      await controller.setLaunchAtStartup(true);
      expect(container.read(settingsControllerProvider).launchAtStartup, isTrue);

      await controller.setQuickAskHotkey('Option + Space');
      expect(container.read(settingsControllerProvider).quickAskHotkey, equals('Option + Space'));

      await controller.toggleAmbientGlow(false);
      expect(container.read(settingsControllerProvider).ambientGlowEnabled, isFalse);
    });
  });

  group('Phase 5: Stress-Test Virtualization Data Generator', () {
    test('generateStressTestMessages seeds exactly 2,000 messages in Drift SQLite', () async {
      final convId = await repo.generateStressTestMessages(count: 2000);
      expect(convId, isNotEmpty);

      final conv = await repo.getConversation(convId);
      expect(conv, isNotNull);
      expect(conv!.messages.length, equals(2000));
      expect(conv.messages.first.text, contains('#1'));
      expect(conv.messages.last.text, contains('#2000'));
    });
  });

  group('Phase 5: Desktop Widgets & Dialogs Rendering', () {
    testWidgets('ShortcutsCheatSheetDialog renders all shortcut items', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: ShortcutsCheatSheetDialog(),
            ),
          ),
        ),
      );

      expect(find.text('Desktop Keyboard Shortcuts'), findsOneWidget);
      expect(find.text('New Conversation'), findsOneWidget);
      expect(find.text('Toggle Sidebar'), findsOneWidget);
      expect(find.text('Lock Private Vault'), findsOneWidget);
    });

    testWidgets('AmbientGlowBackground renders child and handles animation without crashing', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: AmbientGlowBackground(
                child: Text('Glow Content'),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Glow Content'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Glow Content'), findsOneWidget);
    });

    testWidgets('DesktopTitleBar returns safely when built in test environment', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: DesktopTitleBar(),
            ),
          ),
        ),
      );

      expect(find.byType(DesktopTitleBar), findsOneWidget);
    });
  });
}
