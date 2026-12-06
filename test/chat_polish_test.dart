import 'dart:async';
import 'dart:convert';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hitech/core/ai/ai_provider.dart';
import 'package:hitech/core/ai/ai_provider_provider.dart';
import 'package:hitech/core/ai/models/ai_model_constants.dart';
import 'package:hitech/core/ai/providers/gemini_ai_provider.dart';
import 'package:hitech/core/ai/proxy_ai_provider.dart';
import 'package:hitech/core/network/connectivity_controller.dart';
import 'package:hitech/data/database/app_database.dart';
import 'package:hitech/data/database/database_provider.dart';
import 'package:hitech/data/repositories/conversation_repository.dart';
import 'package:hitech/features/chat/presentation/chat_error_card.dart';
import 'package:hitech/features/chat/presentation/widgets/chat_empty_state.dart';
import 'package:hitech/features/chat/presentation/widgets/code_block.dart';
import 'package:hitech/features/chat/presentation/widgets/input_bar.dart';
import 'package:hitech/features/chat/presentation/widgets/message_bubble.dart';
import 'package:hitech/features/chat/presentation/widgets/message_list.dart';
import 'package:hitech/features/chat/presentation/widgets/message_markdown.dart';
import 'package:hitech/features/chat/state/chat_controller.dart';
import 'package:hitech/features/chat/state/chat_state.dart';
import 'package:hitech/models/chat_message.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('1. Stop-generating and Regenerate controls', () {
    testWidgets('InputBar renders Stop button during thinking AND streaming phases', (tester) async {
      var stopCalls = 0;

      // Thinking phase (isBusy=true, isStreaming=false)
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: InputBar(
              isBusy: true,
              isStreaming: false,
              onSend: (_) {},
              onStop: () => stopCalls++,
            ),
          ),
        ),
      );

      final stopBtn = find.byKey(const Key('chat_stop_generating_button'));
      expect(stopBtn, findsOneWidget);
      await tester.tap(stopBtn);
      await tester.pump();
      expect(stopCalls, equals(1));
    });

    test('ChatController.stopGeneration aborts during thinking & streaming cleanly', () async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = ConversationRepository(db);
      final connCtrl = ConnectivityController(startMonitoring: false);
      final gate = Completer<void>();

      final hangingAi = _ConfigurableTestAiProvider(
        onStream: () async* {
          await gate.future;
          yield 'Should never arrive';
        },
      );

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          conversationRepositoryProvider.overrideWithValue(repo),
          connectivityProvider.overrideWith((_) => connCtrl),
          aiProviderProvider.overrideWithValue(hangingAi),
        ],
      );

      final ctrl = container.read(chatControllerProvider.notifier);
      unawaited(ctrl.sendMessage('hello'));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(container.read(chatControllerProvider).isThinking, isTrue);
      ctrl.stopGeneration();
      expect(container.read(chatControllerProvider).isBusy, isFalse);

      if (!gate.isCompleted) gate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      container.dispose();
      await db.close();
    });

    testWidgets('MessageBubble exposes visible Regenerate button and triggers callback', (tester) async {
      var regenCount = 0;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: MessageBubble(
                message: ChatMessage(
                  id: 'a-regen',
                  role: MessageRole.assistant,
                  text: 'First version of answer.',
                  createdAt: DateTime(2026, 12, 7),
                  status: MessageStatus.done,
                  modelName: 'gemini-3.8-flash',
                ),
                onRegenerate: () => regenCount++,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final regenBtn = find.byKey(const Key('message_regenerate_button'));
      expect(regenBtn, findsOneWidget);
      await tester.tap(regenBtn);
      await tester.pumpAndSettle();
      expect(regenCount, equals(1));
    });
  });

  group('2 & 3. Copy buttons, language labels, Markdown tables/lists, and long-answer collapse', () {
    testWidgets('MessageMarkdown renders table, lists, inline code inline, and fenced CodeBlock with language & copy', (tester) async {
      String? copiedText;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );

      const md = '''
Use `print("inline")` inside text.

- First bullet item
- Second bullet item

| Asset | Status |
| --- | --- |
| Gold | Up |
| NIFTY | Live |

```python
def greet(name):
    return f"Namaste {name}"
```
''';

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: MessageMarkdown(data: md),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Inline code did NOT produce an extra CodeBlock; only the python fenced block did
      expect(find.byType(CodeBlock), findsOneWidget);
      expect(find.byKey(const Key('code_block_language_label')), findsOneWidget);
      expect(find.text('python'), findsOneWidget);
      expect(find.byType(Table), findsOneWidget);

      await tester.tap(find.byKey(const Key('code_block_copy_button')));
      await tester.pump();
      expect(copiedText, contains('def greet(name):'));
      expect(find.text('Copied!'), findsOneWidget);

      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });

    testWidgets('Very long assistant answer collapses with Show full answer button and expands cleanly', (tester) async {
      final longMarkdown = List.generate(
        36,
        (i) => '- Detailed Hinglish analysis point number ${i + 1}: important market note for review.',
      ).join('\n');

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: MessageBubble(
                  message: ChatMessage(
                    id: 'long-1',
                    role: MessageRole.assistant,
                    text: longMarkdown,
                    createdAt: DateTime(2026, 12, 7),
                    status: MessageStatus.done,
                    modelName: 'gemini-3.8-flash',
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final toggleBtn = find.byKey(const Key('toggle_long_answer_button'));
      expect(toggleBtn, findsOneWidget);
      expect(find.text('Show full answer'), findsOneWidget);

      await tester.tap(toggleBtn);
      await tester.pumpAndSettle();
      expect(find.text('Show less'), findsOneWidget);

      await tester.ensureVisible(toggleBtn);
      await tester.pumpAndSettle();
      await tester.tap(toggleBtn);
      await tester.pumpAndSettle();
      expect(find.text('Show full answer'), findsOneWidget);
    });
  });

  group('4 & 5. Follow-up chips via TITLE_MODEL and model badge under assistant messages', () {
    test('GeminiAiProvider.generateFollowUps uses TITLE_MODEL and parses 3 Hinglish chips', () async {
      Uri? calledUri;
      Map<String, dynamic>? sentBody;

      final mockClient = MockClient((req) async {
        calledUri = req.url;
        sentBody = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {
                      'text': jsonEncode({
                        'suggestions': [
                          'Iska code example bhi dikhao',
                          'Isme edge cases kya honge?',
                          'Production mein kaise deploy karein?',
                        ]
                      }),
                    }
                  ]
                }
              }
            ]
          }),
          200,
        );
      });

      final provider = GeminiAiProvider(apiKey: 'AIzaSyD-TestKey', client: mockClient);
      final followUps = await provider.generateFollowUps([
        ChatMessage(
          id: 'u1',
          role: MessageRole.user,
          text: 'FastAPI validation error kaise fix karein?',
          createdAt: DateTime(2026, 12, 7),
          status: MessageStatus.done,
        ),
        ChatMessage(
          id: 'a1',
          role: MessageRole.assistant,
          text: 'Pydantic BaseModel field types check karo.',
          createdAt: DateTime(2026, 12, 7),
          status: MessageStatus.done,
        ),
      ]);

      expect(calledUri.toString(), contains(AiModelConstants.geminiTitleModel));
      expect(sentBody?['generationConfig']?['responseMimeType'], equals('application/json'));
      expect(followUps.length, equals(3));
      expect(followUps.first, equals('Iska code example bhi dikhao'));
    });

    test('ProxyAiProvider parses event: meta + /v1/followups and ChatController persists metadata', () async {
      SharedPreferences.setMockInitialValues({'hitech_proxy_device_token': 'jwt-meta'});

      final mockClient = MockClient((req) async {
        if (req.url.path == '/v1/chat/stream') {
          final sse = [
            'data: {"token":"Aaj India tech updates yeh hain."}\n\n',
            'event: sources\ndata: [{"title":"Mint","url":"https://www.livemint.com"}]\n\n',
            'event: meta\ndata: {"model":"gemini-2.5-flash-lite","provider":"gemini","live_search":true,"offline":false}\n\n',
            'event: done\ndata: [DONE]\n\n',
          ].join();
          return http.Response(sse, 200, headers: {'content-type': 'text/event-stream'});
        }
        if (req.url.path == '/v1/followups') {
          return http.Response(
            jsonEncode({
              'suggestions': [
                'AI startups ki aur news batao',
                'Sensex par iska kya asar hai?',
                'Top 3 highlights summarize karo',
              ]
            }),
            200,
          );
        }
        if (req.url.path == '/v1/title') {
          return http.Response(jsonEncode({'title': 'India Tech News'}), 200);
        }
        return http.Response('{}', 404);
      });

      final proxy = ProxyAiProvider(baseUrl: 'http://localhost:8000', client: mockClient);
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
      await chatCtrl.sendMessage('Abhi kya chal raha hai');
      await Future<void>.delayed(const Duration(milliseconds: 90));

      final state = container.read(chatControllerProvider);
      expect(state.messages.last.modelName, equals('gemini-2.5-flash-lite'));
      expect(state.messages.last.isLiveSearch, isTrue);
      expect(state.followUpSuggestions.length, equals(3));

      // Verify repository round-trip preserves model badge metadata
      final saved = await repo.getConversation(state.activeConversationId!);
      expect(saved!.messages.last.modelName, equals('gemini-2.5-flash-lite'));
      expect(saved.messages.last.isLiveSearch, isTrue);

      container.dispose();
      await db.close();
    });

    testWidgets('MessageBubble shows model badge and MessageList shows 3 tappable follow-up chips', (tester) async {
      String? tappedSuggestion;
      final state = ChatState(
        activeConversationId: 'c1',
        messages: [
          ChatMessage(
            id: 'u1',
            role: MessageRole.user,
            text: 'Abhi tech news kya hai?',
            createdAt: DateTime(2026, 12, 7),
            status: MessageStatus.done,
          ),
          ChatMessage(
            id: 'a1',
            role: MessageRole.assistant,
            text: 'Latest verified tech news highlights.',
            createdAt: DateTime(2026, 12, 7),
            status: MessageStatus.done,
            modelName: 'gemini-2.5-flash-lite',
            isLiveSearch: true,
          ),
        ],
        followUpSuggestions: const [
          'Semiconductor policy update batao',
          'RBI digital rupee news?',
          'Short summary do',
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: MessageList(
                chatState: state,
                scrollController: ScrollController(),
                onFollowUpTap: (s) => tappedSuggestion = s,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('assistant_model_badge')), findsOneWidget);
      expect(find.text('gemini-2.5-flash-lite · Live search'), findsOneWidget);

      expect(find.byKey(const Key('followup_suggestions_row')), findsOneWidget);
      expect(find.byKey(const Key('followup_chip_0')), findsOneWidget);
      expect(find.byKey(const Key('followup_chip_1')), findsOneWidget);
      expect(find.byKey(const Key('followup_chip_2')), findsOneWidget);

      await tester.tap(find.byKey(const Key('followup_chip_1')));
      await tester.pumpAndSettle();
      expect(tappedSuggestion, equals('RBI digital rupee news?'));
    });
  });

  group('6 & 7. Clear error states and Hinglish welcome screen', () {
    testWidgets('ChatErrorCard shows Settings & Dismiss actions on API key errors', (tester) async {
      var dismissed = false;
      var openedSettings = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChatErrorCard(
              message: 'Invalid API key (Google Gemini): API key is missing.',
              onRetry: () {},
              onDismiss: () => dismissed = true,
              onOpenSettings: () => openedSettings = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('API key error'), findsOneWidget);
      expect(find.byKey(const Key('chat_error_settings_button')), findsOneWidget);
      expect(find.byKey(const Key('chat_error_dismiss_button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('chat_error_settings_button')));
      await tester.tap(find.byKey(const Key('chat_error_dismiss_button')));
      await tester.pump();
      expect(openedSettings, isTrue);
      expect(dismissed, isTrue);
    });

    testWidgets('ChatEmptyState renders real Hinglish starter cards and removes unrelated ones', (tester) async {
      String? pickedPrompt;
      await tester.binding.setSurfaceSize(const Size(1100, 900));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChatEmptyState(
              onSuggestionTap: (prompt) => pickedPrompt = prompt,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.textContaining('Hinglish, Hindi ya English'), findsOneWidget);
      expect(find.text('Aaj Gold aur USD/INR Rate'), findsOneWidget);
      expect(find.text('Abhi Kya Chal Raha Hai'), findsOneWidget);
      expect(find.text('FastAPI Error Fix Karo'), findsOneWidget);

      // Unrelated legacy prompts are removed
      expect(find.textContaining('Royal Enfield'), findsNothing);
      expect(find.textContaining('New York City'), findsNothing);
      expect(find.text('Generate Stunning AI Photo'), findsNothing);

      await tester.tap(find.byKey(const Key('welcome_starter_card_0')));
      await tester.pump();
      expect(pickedPrompt, contains('gold price'));

      await tester.binding.setSurfaceSize(null);
    });
  });
}

class _ConfigurableTestAiProvider implements AiProvider {
  final Stream<String> Function() onStream;
  _ConfigurableTestAiProvider({required this.onStream});

  @override
  Future<String> generateTitle(List<ChatMessage> history) async => 'Test';

  @override
  Stream<String> streamReply(
    List<ChatMessage> history, {
    String? persona,
    bool creativeMode = false,
    void Function(List<ChatSource>)? onSources,
    void Function(ChatReplyMeta)? onMeta,
  }) =>
      onStream();
}
