import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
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
import 'package:hitech/models/chat_message.dart';
import 'package:hitech/features/chat/state/chat_controller.dart';
import 'package:hitech/features/chat/presentation/widgets/input_bar.dart';
import 'package:hitech/features/chat/presentation/widgets/voice_consultation_dialog.dart';
import 'package:hitech/features/vault/presentation/widgets/vault_lock_screen.dart';
import 'package:hitech/features/vault/services/vault_auth_service.dart';
import 'package:hitech/features/vault/services/vault_crypto_service.dart';
import 'package:hitech/features/chat/presentation/widgets/executive_plan_card.dart';
import 'package:hitech/features/chat/presentation/widgets/focus_timer_dialog.dart';
import 'package:hitech/features/vault/state/vault_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Feature Bug Fixes & Polish Verification', () {
    late AppDatabase db;
    late ConversationRepository convRepo;
    late VaultCryptoService cryptoService;
    late VaultAuthService authService;
    late MockAiProvider ai;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('speech_to_text_windows'),
        (_) async => false,
      );
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('plugin.csdcorp.com/speech_to_text'),
        (_) async => false,
      );
      db = AppDatabase(NativeDatabase.memory());
      convRepo = ConversationRepository(db);
      cryptoService = VaultCryptoService();
      authService = VaultAuthService(crypto: cryptoService, biometricsOverride: false);
      ai = MockAiProvider();
    });

    tearDown(() async {
      await db.close();
    });

    testWidgets('VoiceConsultationDialog displays executive UI and triggers onSend callback', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 1000));
      String? sentText;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  VoiceConsultationDialog.show(
                    context,
                    onSend: (text) => sentText = text,
                  );
                },
                child: const Text('Open Voice'),
              ),
            ),
          ),
        ),
      );

      // Open the dialog
      await tester.tap(find.text('Open Voice'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      // Verify header and transcript title
      expect(find.text('HiTech Voice Consultation'), findsOneWidget);
      expect(find.text('TRANSCRIPT'), findsOneWidget);
      expect(find.text('Voice: Sentinel (Executive)'), findsOneWidget);
      expect(find.byKey(const Key('voice_unsupported_banner')), findsOneWidget);

      // Enter transcript or use command input and tap Send to Chat
      await tester.enterText(
        find.byKey(const Key('voice_transcript_input')),
        'Synthesize liquidity reserves for tomorrow briefing',
      );
      await tester.pump();

      // Tap Send to Chat
      final sendBtn = find.text('Send to Chat');
      await tester.ensureVisible(sendBtn);
      await tester.pump();
      await tester.tap(sendBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(sentText, isNotNull);
      expect(sentText!.isNotEmpty, isTrue);

      // Clean unmount
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('InputBar triggers onAttach and onVoice callbacks when tapped', (tester) async {
      var attachTapped = false;
      var voiceTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: InputBar(
              isBusy: false,
              isStreaming: false,
              onAttach: () => attachTapped = true,
              onVoice: () => voiceTapped = true,
              onSend: (text) {},
            ),
          ),
        ),
      );

      // Tap Attach file icon
      final attachIcon = find.byTooltip('Attach executive document');
      expect(attachIcon, findsOneWidget);
      await tester.tap(attachIcon);
      await tester.pump();
      expect(attachTapped, isTrue);

      // Tap Mic icon
      final voiceIcon = find.byTooltip('Voice consultation (Ctrl+M)');
      expect(voiceIcon, findsOneWidget);
      await tester.tap(voiceIcon);
      await tester.pump();
      expect(voiceTapped, isTrue);
    });

    testWidgets('VaultLockScreen accepts physical keyboard digit keys and backspace', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 2000));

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
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(
              body: VaultLockScreen(),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();

      // Find the Focus widget inside VaultLockScreen
      expect(find.byType(Focus), findsWidgets);
      expect(find.text('Create Master Vault PIN'), findsOneWidget);

      // Simulate typing physical keys 1, 2, 3
      await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
      await tester.pump(const Duration(milliseconds: 50));

      // Verify backspace removes a digit without error
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump(const Duration(milliseconds: 50));

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.binding.setSurfaceSize(null);
    });

    test('MockAiProvider streams Executive Daily Plan and titles it properly', () async {
      final messages = [
        ChatMessage(
          id: 'test-1',
          role: MessageRole.user,
          text: 'Plan my day',
          createdAt: DateTime.now(),
          status: MessageStatus.done,
        ),
      ];

      final title = await ai.generateTitle(messages);
      expect(title, equals('Executive Daily Plan'));

      final chunks = await ai.streamReply(messages).toList();
      final fullResponse = chunks.join();
      expect(fullResponse, contains('Executive Daily Schedule'));
      expect(fullResponse, contains('Strategic Deep Work'));
      expect(fullResponse, contains('Daily Retrospective'));
    });

    test('ChatController end-to-end Plan my day streams successfully without race conditions', () async {
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          conversationRepositoryProvider.overrideWithValue(convRepo),
          aiProviderProvider.overrideWithValue(ai),
        ],
      );
      addTearDown(container.dispose);

      final chatCtrl = container.read(chatControllerProvider.notifier);
      await chatCtrl.sendMessage('Plan my day');

      // Wait for stream to finish
      var attempts = 0;
      while (container.read(chatControllerProvider).isBusy && attempts < 120) {
        await Future.delayed(const Duration(milliseconds: 100));
        attempts++;
      }

      final chatState = container.read(chatControllerProvider);
      expect(chatState.messages.length, equals(2));
      expect(chatState.messages.first.role, equals(MessageRole.user));
      expect(chatState.messages.first.text, equals('Plan my day'));
      expect(chatState.messages.last.role, equals(MessageRole.assistant));
      expect(chatState.messages.last.text, contains('Executive Daily Schedule'));
      expect(chatState.messages.last.text, contains('Strategic Deep Work'));
      expect(chatState.isStreaming, isFalse);
      expect(chatState.isThinking, isFalse);
    });

    testWidgets('ExecutivePlanCard renders interactive checklist and toggles completion', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 1000));

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ExecutivePlanCard(),
              ),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Header and progress verification
      expect(find.text('Interactive Operating Agenda'), findsOneWidget);
      expect(find.text('0 / 5 Done'), findsOneWidget);

      // Tap first task item to complete
      final firstItem = find.text('Review & authorize Q3 Capital Allocation & Liquidity Model');
      expect(firstItem, findsOneWidget);
      await tester.tap(firstItem);
      await tester.pump();

      // Check progress updated
      expect(find.text('1 / 5 Done'), findsOneWidget);

      // Verify action buttons exist
      expect(find.text('Start Focus Block'), findsOneWidget);
      expect(find.text('Sync with Briefing'), findsOneWidget);
      expect(find.text('Pin to Memory'), findsOneWidget);
      expect(find.text('Copy Schedule'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('FocusTimerDialog renders timer and can toggle active countdown', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 1000));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => FocusTimerDialog.show(context, initialMinutes: 25),
                child: const Text('Open Timer'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Timer'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Deep Work Sentinel'), findsOneWidget);
      expect(find.text('25:00'), findsOneWidget);
      expect(find.text('PAUSED'), findsOneWidget);

      // Tap Start Focus
      await tester.tap(find.text('Start Focus'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('ACTIVE FOCUS'), findsOneWidget);

      // Pause timer before closing
      await tester.tap(find.text('Pause Focus'));
      await tester.pump();

      // Dismiss dialog cleanly
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.binding.setSurfaceSize(null);
    });
  });
}

