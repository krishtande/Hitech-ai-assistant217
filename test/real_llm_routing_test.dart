import 'dart:convert';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hitech/core/ai/ai_provider.dart';
import 'package:hitech/core/ai/ai_provider_provider.dart';
import 'package:hitech/core/ai/composite_ai_provider_manager.dart';
import 'package:hitech/core/ai/mock_ai_provider.dart';
import 'package:hitech/core/ai/models/ai_model_constants.dart';
import 'package:hitech/core/ai/models/ai_provider_config.dart';
import 'package:hitech/core/ai/prompts/system_prompt.dart';
import 'package:hitech/core/ai/providers/gemini_ai_provider.dart';
import 'package:hitech/core/ai/providers/pollinations_text_ai_provider.dart';
import 'package:hitech/core/ai/proxy_ai_provider.dart';
import 'package:hitech/core/ai/services/api_key_vault_service.dart';
import 'package:hitech/core/network/connectivity_controller.dart';
import 'package:hitech/data/database/app_database.dart';
import 'package:hitech/data/database/database_provider.dart';
import 'package:hitech/data/repositories/conversation_repository.dart';
import 'package:hitech/features/chat/presentation/chat_error_card.dart';
import 'package:hitech/features/chat/presentation/widgets/message_bubble.dart';
import 'package:hitech/features/chat/state/chat_controller.dart';
import 'package:hitech/features/vault/services/vault_crypto_service.dart';
import 'package:hitech/models/chat_message.dart';

ChatMessage _msg(String id, MessageRole role, String text) {
  return ChatMessage(
    id: id,
    role: role,
    text: text,
    createdAt: DateTime(2026, 12, 6, 18, 0),
    status: MessageStatus.done,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('Shared System Prompt, History Windowing & Temperature Rules', () {
    test('AiSystemPrompt injects IST time and enforces language/honesty rules', () {
      // 2026-12-06 20:00 UTC -> 2026-12-07 01:30 AM IST
      final prompt = AiSystemPrompt.build(
        persona: 'Executive Advisor',
        nowUtc: DateTime.utc(2026, 12, 6, 20, 0),
      );

      expect(prompt, contains('07 December 2026'));
      expect(prompt, contains('IST (Asia/Kolkata, UTC+05:30)'));
      expect(prompt, contains('Hindi'));
      expect(prompt, contains('Hinglish'));
      expect(prompt, contains('NEVER invent'));
      expect(prompt, contains('complete, runnable code'));
      expect(prompt, contains('clarifying question'));

      expect(AiSystemPrompt.resolveTemperature(creativeMode: false), equals(0.4));
      expect(AiSystemPrompt.resolveTemperature(creativeMode: true), equals(0.8));
      expect(AiModelConstants.maxOutputTokens, equals(4096));
    });

    test('prepareConversationHistory preserves last 30 turns and summarizes older turns', () {
      final history = List.generate(
        38,
        (i) => _msg(
          'm$i',
          i.isEven ? MessageRole.user : MessageRole.assistant,
          'Message turn $i content',
        ),
      );

      final prepared = AiSystemPrompt.prepareConversationHistory(history);
      expect(prepared.recent.length, equals(30));
      expect(prepared.recent.first.text, equals('Message turn 8 content'));
      expect(prepared.summary, isNotNull);
      expect(prepared.summary, contains('Message turn 0 content'));
      expect(prepared.summary, contains('Message turn 7 content'));
    });

    test('GeminiAiProvider sends temp 0.4/0.8, 4096 tokens, 30 turns, and uses TITLE_MODEL', () async {
      final recordedRequests = <Map<String, dynamic>>[];
      final requestedTitleUrls = <String>[];

      final client = MockClient((req) async {
        if (req.url.path.contains(':generateContent')) {
          requestedTitleUrls.add(req.url.toString());
          return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {'text': 'Macro Inflation Strategy'}
                    ]
                  }
                }
              ]
            }),
            200,
          );
        }
        recordedRequests.add(jsonDecode(req.body) as Map<String, dynamic>);
        return http.Response(
          'data: {"candidates":[{"content":{"parts":[{"text":"CPI explanation ok."}]}}]}\n\n',
          200,
        );
      });

      final provider = GeminiAiProvider(apiKey: 'AIzaSyD-TestKey', client: client);
      final history = List.generate(
        34,
        (i) => _msg('g$i', i.isEven ? MessageRole.user : MessageRole.assistant, 'Turn $i'),
      );

      final factual = (await provider.streamReply(history, creativeMode: false).toList()).join();
      expect(factual, equals('CPI explanation ok.'));

      final creative = (await provider.streamReply(history, creativeMode: true).toList()).join();
      expect(creative, equals('CPI explanation ok.'));

      expect(recordedRequests[0]['generationConfig']['temperature'], equals(0.4));
      expect(recordedRequests[0]['generationConfig']['maxOutputTokens'], equals(4096));
      expect((recordedRequests[0]['contents'] as List).length, equals(30));
      final sysText = recordedRequests[0]['systemInstruction']['parts'][0]['text'] as String;
      expect(sysText, contains('Summary of Earlier Conversation Turns'));
      expect(sysText, contains('Turn 0'));

      expect(recordedRequests[1]['generationConfig']['temperature'], equals(0.8));

      final title = await provider.generateTitle([_msg('t1', MessageRole.user, 'CPI kya hai?')]);
      expect(title, equals('Macro Inflation Strategy'));
      expect(requestedTitleUrls.single, contains(AiModelConstants.geminiTitleModel));
    });
  });

  group('Real LLM Title Generation & Classified Error Propagation', () {
    test('CompositeAiProviderManager uses real LLM for generateTitle and surfaces 401/429 errors', () async {
      final keyVault = ApiKeyVaultService(crypto: VaultCryptoService());
      await keyVault.setActiveProvider(AiProviderType.gemini);
      await keyVault.storeApiKey(AiProviderType.gemini, 'AIzaSyD-KeyTest');

      // 1. Real LLM title generation via Gemini TITLE_MODEL
      final titleClient = MockClient((req) async {
        expect(req.url.toString(), contains(AiModelConstants.geminiTitleModel));
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': 'Gold Market Briefing'}
                  ]
                }
              }
            ]
          }),
          200,
        );
      });

      final titleManager = CompositeAiProviderManager(keyVault: keyVault, client: titleClient);
      final generated = await titleManager.generateTitle([
        _msg('1', MessageRole.user, 'Explain current COMEX gold movement in India'),
      ]);
      expect(generated, equals('Gold Market Briefing'));

      // 2. 429 Rate Limit error must surface instead of falling back silently to Mock
      final rateLimitClient = MockClient((_) async => http.Response('{"error":{"message":"Quota exceeded"}}', 429));
      final rlManager = CompositeAiProviderManager(keyVault: keyVault, client: rateLimitClient);
      await expectLater(
        () => rlManager.streamReply([_msg('2', MessageRole.user, 'Hello')]).toList(),
        throwsA(isA<AiProviderException>().having((e) => e.message.toLowerCase(), 'message', contains('rate limit'))),
      );

      // 3. 401 Invalid key error must surface clearly
      final badKeyClient = MockClient((_) async => http.Response('{"error":{"message":"API_KEY_INVALID"}}', 401));
      final badKeyManager = CompositeAiProviderManager(keyVault: keyVault, client: badKeyClient);
      await expectLater(
        () => badKeyManager.streamReply([_msg('3', MessageRole.user, 'Hello')]).toList(),
        throwsA(isA<AiProviderException>().having((e) => e.message.toLowerCase(), 'message', contains('invalid api key'))),
      );
    });

    test('ProxyAiProvider propagates SSE error events instead of silently switching to Mock', () async {
      SharedPreferences.setMockInitialValues({'hitech_proxy_device_token': 'tok-123'});

      final mockClient = MockClient((req) async {
        return http.Response(
          'event: error\ndata: {"code":"INVALID_API_KEY","message":"Invalid API key (Google Gemini)"}\n\n',
          200,
          headers: {'content-type': 'text/event-stream'},
        );
      });

      final proxy = ProxyAiProvider(
        baseUrl: 'http://localhost:8000',
        fallbackProvider: MockAiProvider(),
        client: mockClient,
      );

      await expectLater(
        () => proxy.streamReply([_msg('1', MessageRole.user, 'Explain CPI')]).toList(),
        throwsA(isA<AiProviderException>().having((e) => e.message, 'message', contains('Invalid API key'))),
      );
    });
  });

  group('Offline Fallback Badge & No Canned Tables', () {
    test('Pollinations and MockAiProvider prepend Offline mode badge and avoid canned market tables', () async {
      final polyClient = MockClient((_) async {
        return http.Response(
          'data: {"choices":[{"delta":{"content":"Zero-key live answer"}}]}\n\n',
          200,
        );
      });
      final poly = PollinationsTextAiProvider(client: polyClient);
      final polyReply = (await poly.streamReply([_msg('p1', MessageRole.user, 'Explain CPI')]).toList()).join();
      expect(polyReply, startsWith(AiSystemPrompt.offlineModeBadge));
      expect(polyReply, contains('Zero-key live answer'));

      final mock = MockAiProvider();
      final mockMarket = (await mock.streamReply([_msg('m1', MessageRole.user, 'Gold price kya hai?')]).toList()).join();
      expect(mockMarket, startsWith(AiSystemPrompt.offlineModeBadge));
      expect(mockMarket, isNot(contains('~\$4,007')));
      expect(mockMarket.toLowerCase(), contains('offline mode'));

      // Exact math in offline mode calculates 2+2*3 = 8
      final mathAns = (await mock.streamReply([_msg('m2', MessageRole.user, '2+2*3')]).toList()).join();
      expect(mathAns, startsWith(AiSystemPrompt.offlineModeBadge));
      expect(mathAns, contains('8'));
    });

    testWidgets('MessageBubble renders visible Offline mode badge widget', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: MessageBubble(
                message: _msg(
                  'b1',
                  MessageRole.assistant,
                  '${AiSystemPrompt.offlineModeBadge}\n\nHere is the limited answer.',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('offline_limited_answers_badge')), findsOneWidget);
      expect(find.text('Offline mode: limited answers'), findsOneWidget);
      expect(find.text('Here is the limited answer.'), findsOneWidget);
    });

    test('ChatController preserves real rate limit error and recovers on regenerate()', () async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = ConversationRepository(db);
      var attempts = 0;

      final flakyAi = _ScriptedErrorAiProvider(() {
        attempts++;
        if (attempts == 1) {
          throw const AiProviderException('Rate limit reached (Google Gemini): quota exceeded.');
        }
        return 'Recovered real LLM answer.';
      });

      final connCtrl = ConnectivityController(startMonitoring: false);
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          conversationRepositoryProvider.overrideWithValue(repo),
          connectivityProvider.overrideWith((_) => connCtrl),
          aiProviderProvider.overrideWithValue(flakyAi),
        ],
      );

      final chatCtrl = container.read(chatControllerProvider.notifier);
      await chatCtrl.sendMessage('CPI ka matlab kya hota hai');
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final errState = container.read(chatControllerProvider);
      expect(errState.error, contains('Rate limit reached'));

      await chatCtrl.regenerate();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final recovered = container.read(chatControllerProvider);
      expect(recovered.error, isNull);
      expect(recovered.messages.last.text, equals('Recovered real LLM answer.'));

      container.dispose();
      await db.close();
    });

    testWidgets('ChatErrorCard displays real reason and triggers Retry callback on tap', (tester) async {
      var retryCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChatErrorCard(
              message: 'Rate limit reached (Google Gemini): quota exceeded.',
              onRetry: () => retryCount++,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Rate limit reached'), findsOneWidget);
      expect(find.text('Rate limit reached (Google Gemini): quota exceeded.'), findsOneWidget);
      expect(find.byKey(const Key('chat_error_retry_button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('chat_error_retry_button')));
      await tester.pumpAndSettle();
      expect(retryCount, equals(1));
    });
  });
}

class _ScriptedErrorAiProvider implements AiProvider {
  final String Function() _responder;
  _ScriptedErrorAiProvider(this._responder);

  @override
  Future<String> generateTitle(List<ChatMessage> history) async => 'Test Chat';

  @override
  Stream<String> streamReply(
    List<ChatMessage> history, {
    String? persona,
    bool creativeMode = false,
    void Function(List<ChatSource>)? onSources,
    void Function(ChatReplyMeta)? onMeta,
  }) async* {
    yield _responder();
  }
}
