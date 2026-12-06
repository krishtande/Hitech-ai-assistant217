import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/core/ai/ai_provider.dart';
import 'package:hitech/core/ai/composite_ai_provider_manager.dart';
import 'package:hitech/core/ai/mock_ai_provider.dart';
import 'package:hitech/core/ai/models/ai_model_constants.dart';
import 'package:hitech/core/ai/models/ai_provider_config.dart';
import 'package:hitech/core/ai/providers/claude_ai_provider.dart';
import 'package:hitech/core/ai/providers/gemini_ai_provider.dart';
import 'package:hitech/core/ai/providers/ollama_ai_provider.dart';
import 'package:hitech/core/ai/providers/openai_ai_provider.dart';
import 'package:hitech/core/ai/services/api_key_vault_service.dart';
import 'package:hitech/core/ai/services/local_knowledge_engine.dart';
import 'package:hitech/core/config/app_backend_config.dart';
import 'package:hitech/core/utils/log_redactor.dart';
import 'package:hitech/features/briefing/data/briefing_repository.dart';
import 'package:hitech/features/vault/services/vault_crypto_service.dart';
import 'package:hitech/models/chat_message.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 7: AI Providers & Secure Key Vault Tests', () {
    late ApiKeyVaultService keyVault;
    late VaultCryptoService cryptoService;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      cryptoService = VaultCryptoService();
      keyVault = ApiKeyVaultService(crypto: cryptoService);
    });

    test('ApiKeyVaultService encrypts and decrypts provider keys on-device', () async {
      const rawClaudeKey = 'sk-ant-api03-abcdef1234567890';
      const rawGeminiKey = 'AIzaSyD-TestKey1234567890';
      const rawOpenAiKey = 'sk-proj-TestOpenAiKey1234567890';

      // Initially no keys
      expect(await keyVault.hasApiKey(AiProviderType.claude), isFalse);
      expect(await keyVault.hasApiKey(AiProviderType.gemini), isFalse);
      expect(await keyVault.hasApiKey(AiProviderType.openai), isFalse);

      // Store keys
      await keyVault.storeApiKey(AiProviderType.claude, rawClaudeKey);
      await keyVault.storeApiKey(AiProviderType.gemini, rawGeminiKey);
      await keyVault.storeApiKey(AiProviderType.openai, rawOpenAiKey);

      expect(await keyVault.hasApiKey(AiProviderType.claude), isTrue);
      expect(await keyVault.getApiKey(AiProviderType.claude), equals(rawClaudeKey));
      expect(await keyVault.getApiKey(AiProviderType.gemini), equals(rawGeminiKey));
      expect(await keyVault.getApiKey(AiProviderType.openai), equals(rawOpenAiKey));

      // Remove key
      await keyVault.removeApiKey(AiProviderType.claude);
      expect(await keyVault.hasApiKey(AiProviderType.claude), isFalse);
      expect(await keyVault.getApiKey(AiProviderType.claude), isNull);
    });

    test('ApiKeyVaultService manages active provider and custom endpoints', () async {
      expect(await keyVault.getActiveProvider(), equals(AiProviderType.mock));

      await keyVault.setActiveProvider(AiProviderType.ollama);
      expect(await keyVault.getActiveProvider(), equals(AiProviderType.ollama));

      await keyVault.setOllamaEndpoint('http://192.168.1.100:11434');
      expect(await keyVault.getOllamaEndpoint(), equals('http://192.168.1.100:11434'));

      await keyVault.setModelName(AiProviderType.ollama, 'mistral-7b');
      expect(await keyVault.getModelName(AiProviderType.ollama), equals('mistral-7b'));
    });

    test('CompositeAiProviderManager falls back to Mock engine when key is missing', () async {
      await keyVault.setActiveProvider(AiProviderType.claude);
      // No key set for Claude

      final manager = CompositeAiProviderManager(keyVault: keyVault);
      final history = [
        ChatMessage(
          id: 'test-1',
          role: MessageRole.user,
          text: 'What is the priority for today?',
          createdAt: DateTime.now(),
          status: MessageStatus.done,
        )
      ];

      final chunks = <String>[];
      await for (final chunk in manager.streamReply(history)) {
        chunks.add(chunk);
      }

      final fullResponse = chunks.join();
      expect(fullResponse, isNotEmpty);
      // Mock engine returns executive response
      expect(fullResponse.length, greaterThan(20));
    });

    test('CompositeAiProviderManager surfaces classified network error instead of silent fallback', () async {
      await keyVault.setActiveProvider(AiProviderType.openai);
      await keyVault.storeApiKey(AiProviderType.openai, 'sk-test-key');

      // Create a mock client that throws a network exception
      final failingClient = MockClient((request) async {
        throw http.ClientException('Connection refused by peer');
      });

      final manager = CompositeAiProviderManager(
        keyVault: keyVault,
        client: failingClient,
      );

      final history = [
        ChatMessage(
          id: 'test-2',
          role: MessageRole.user,
          text: 'Synthesize risk posture',
          createdAt: DateTime.now(),
          status: MessageStatus.done,
        )
      ];

      await expectLater(
        () => manager.streamReply(history).toList(),
        throwsA(
          isA<AiProviderException>().having(
            (e) => e.message.toLowerCase(),
            'message',
            contains('network error'),
          ),
        ),
      );
    });

    test('GeminiAiProvider streams SSE chunks properly', () async {
      final sseBody = [
        'data: {"candidates":[{"content":{"parts":[{"text":"Executive "}]}}]}\n\n',
        'data: {"candidates":[{"content":{"parts":[{"text":"Summary: "}]}}]}\n\n',
        'data: {"candidates":[{"content":{"parts":[{"text":"Q4 expansion approved."}]}}]}\n\n',
      ].join();

      final mockClient = MockClient((request) async {
        expect(request.url.host, contains('googleapis.com'));
        expect(request.url.queryParameters.containsKey('key'), isFalse);
        expect(request.headers['x-goog-api-key'], equals('AIzaSyD-TestKey'));
        return http.Response(sseBody, 200);
      });

      final provider = GeminiAiProvider(
        apiKey: 'AIzaSyD-TestKey',
        client: mockClient,
      );

      final history = [
        ChatMessage(
          id: 'm1',
          role: MessageRole.user,
          text: 'Status update',
          createdAt: DateTime.now(),
          status: MessageStatus.done,
        )
      ];

      final chunks = await provider.streamReply(history).toList();
      expect(chunks.join(), equals('Executive Summary: Q4 expansion approved.'));
    });

    test('GeminiAiProvider auto-falls back along shared fallback chain when 404 is returned', () async {
      final requestedUrls = <String>[];
      const sseBody = 'data: {"candidates":[{"content":{"parts":[{"text":"Active fallback stream ok."}]}}]}\n\n';

      final mockClient = MockClient((request) async {
        requestedUrls.add(request.url.toString());
        if (request.url.path.contains('gemini-3.8-flash') ||
            request.url.path.contains('gemini-3.6-flash') ||
            request.url.path.contains('gemini-3.5-flash-lite')) {
          return http.Response(
            '{"error":{"message":"model is not found for API version v1beta"}}',
            404,
          );
        }
        return http.Response(sseBody, 200);
      });

      final provider = GeminiAiProvider(
        apiKey: 'AIzaSyD-TestKey',
        client: mockClient,
      );

      final history = [
        ChatMessage(
          id: 'm1',
          role: MessageRole.user,
          text: 'Test fallback',
          createdAt: DateTime.now(),
          status: MessageStatus.done,
        )
      ];

      final chunks = await provider.streamReply(history).toList();
      expect(chunks.join(), equals('Active fallback stream ok.'));
      expect(requestedUrls.length, equals(4));
      expect(requestedUrls[0], contains(AiModelConstants.geminiChatModel));
      expect(requestedUrls[1], contains('gemini-3.6-flash'));
      expect(requestedUrls[2], contains('gemini-3.5-flash-lite'));
      expect(requestedUrls[3], contains('gemini-2.5-flash-lite'));
      expect(AiProviderType.gemini.defaultModel, equals(AiModelConstants.geminiChatModel));
      expect(AiProviderType.claude.defaultModel, equals(AiModelConstants.claudeDefaultModel));
      expect(GeminiAiProvider.fallbackModels, equals(AiModelConstants.geminiChatModelFallbacks));
    });

    test('ClaudeAiProvider streams SSE message chunks properly', () async {
      final sseBody = [
        'data: {"type":"content_block_delta","delta":{"type":"text_delta","text":"Capital "}}\n\n',
        'data: {"type":"content_block_delta","delta":{"type":"text_delta","text":"allocation verified."}}\n\n',
        'data: [DONE]\n\n',
      ].join();

      final mockClient = MockClient((request) async {
        expect(request.headers['x-api-key'], equals('sk-ant-test'));
        return http.Response(sseBody, 200);
      });

      final provider = ClaudeAiProvider(
        apiKey: 'sk-ant-test',
        client: mockClient,
      );

      final history = [
        ChatMessage(
          id: 'm1',
          role: MessageRole.user,
          text: 'Verify budget',
          createdAt: DateTime.now(),
          status: MessageStatus.done,
        )
      ];

      final chunks = await provider.streamReply(history).toList();
      expect(chunks.join(), equals('Capital allocation verified.'));
    });

    test('OpenAiProvider streams SSE completion chunks properly', () async {
      final sseBody = [
        'data: {"choices":[{"delta":{"content":"Global "}}]}\n\n',
        'data: {"choices":[{"delta":{"content":"macro position secured."}}]}\n\n',
        'data: [DONE]\n\n',
      ].join();

      final mockClient = MockClient((request) async {
        expect(request.headers['Authorization'], equals('Bearer sk-proj-test'));
        return http.Response(sseBody, 200);
      });

      final provider = OpenAiProvider(
        apiKey: 'sk-proj-test',
        client: mockClient,
      );

      final history = [
        ChatMessage(
          id: 'm1',
          role: MessageRole.user,
          text: 'Macro outlook',
          createdAt: DateTime.now(),
          status: MessageStatus.done,
        )
      ];

      final chunks = await provider.streamReply(history).toList();
      expect(chunks.join(), equals('Global macro position secured.'));
    });

    test('OllamaAiProvider streams NDJSON lines properly', () async {
      final ndjsonBody = [
        '{"model":"llama3","message":{"role":"assistant","content":"Air-gapped "}}\n',
        '{"model":"llama3","message":{"role":"assistant","content":"sovereignty confirmed."}}\n',
      ].join();

      final mockClient = MockClient((request) async {
        expect(request.url.path, equals('/api/chat'));
        return http.Response(ndjsonBody, 200);
      });

      final provider = OllamaAiProvider(
        endpoint: 'http://localhost:11434',
        client: mockClient,
      );

      final history = [
        ChatMessage(
          id: 'm1',
          role: MessageRole.user,
          text: 'Local status',
          createdAt: DateTime.now(),
          status: MessageStatus.done,
        )
      ];

      final chunks = await provider.streamReply(history).toList();
      expect(chunks.join(), equals('Air-gapped sovereignty confirmed.'));
    });

    test('BriefingRepository: fetchLiveBriefing returns structured data with offline safety', () async {
      final repo = BriefingRepository();
      final digest = await repo.fetchLiveBriefing();

      expect(digest.markets.length, greaterThanOrEqualTo(4));
      expect(digest.agenda.length, greaterThanOrEqualTo(3));
      expect(digest.signals.length, greaterThanOrEqualTo(3));
    });

    test('LocalKnowledgeEngine provides accurate factual answers across diverse topics', () {
      final parisAns = LocalKnowledgeEngine.findAnswer('capital of france');
      expect(parisAns, isNotNull);
      expect(parisAns, contains('Paris'));
      expect(parisAns, contains('Seine River'));

      final waterAns = LocalKnowledgeEngine.findAnswer('pani ka formula');
      expect(waterAns, isNotNull);
      expect(waterAns, contains('H₂O'));

      final delhiAns = LocalKnowledgeEngine.findAnswer('bharat ki rajdhani');
      expect(delhiAns, isNotNull);
      expect(delhiAns, contains('New Delhi'));

      final teaAns = LocalKnowledgeEngine.findAnswer('chai kaise banaye');
      expect(teaAns, isNotNull);
      expect(teaAns, contains('Masala Chai'));

      final photosynthesisAns = LocalKnowledgeEngine.findAnswer('photosynthesis kya hai');
      expect(photosynthesisAns, isNotNull);
      expect(photosynthesisAns, contains('Chlorophyll'));

      // Intent-specific synthesis tests: verify distinct structure, NOT a single repeated canned response
      final whoAns = LocalKnowledgeEngine.synthesizeDynamicAnswer('Who is Satya Nadella?');
      expect(whoAns, contains('Profile'));

      final howAns = LocalKnowledgeEngine.synthesizeDynamicAnswer('How to build a mechanical keyboard?');
      expect(howAns, contains('Step-by-Step'));

      final diffAns = LocalKnowledgeEngine.synthesizeDynamicAnswer('Difference between SQL and NoSQL');
      expect(diffAns, contains('Comparative'));

      // Verify that responses to different questions are genuinely different
      expect(whoAns, isNot(equals(howAns)));
      expect(howAns, isNot(equals(diffAns)));
    });

    test('MockAiProvider produces dynamic, distinct, non-boilerplate answers for diverse questions', () async {
      final mock = MockAiProvider();

      final history1 = <ChatMessage>[
        ChatMessage(id: '1', role: MessageRole.user, text: 'What is the capital of France?', createdAt: DateTime.now(), status: MessageStatus.done)
      ];
      final history2 = <ChatMessage>[
        ChatMessage(id: '2', role: MessageRole.user, text: '25 + 75 calculate karo', createdAt: DateTime.now(), status: MessageStatus.done)
      ];
      final history3 = <ChatMessage>[
        ChatMessage(id: '3', role: MessageRole.user, text: 'chai kaise banaye', createdAt: DateTime.now(), status: MessageStatus.done)
      ];

      final ans1 = (await mock.streamReply(history1).toList()).join();
      final ans2 = (await mock.streamReply(history2).toList()).join();
      final ans3 = (await mock.streamReply(history3).toList()).join();

      expect(ans1, contains('Paris'));
      expect(ans2, contains('100'));
      expect(ans3, contains('Chai'));

      // Ensure every question produces an independent and unique response!
      expect(ans1, isNot(equals(ans2)));
      expect(ans2, isNot(equals(ans3)));
      expect(ans1, isNot(equals(ans3)));
    });

    test('Security helpers redact credentials and validate backend transport URLs', () {
      const sample =
          'Error calling https://api.example.com?alt=sse&key=AIzaSySecret123456 '
          'with Bearer eyJhbGciOiJIUzI1NiJ9.payload.sig and sk-proj-abcd1234567890';
      final cleaned = redactSecrets(sample);
      expect(cleaned, isNot(contains('AIzaSySecret123456')));
      expect(cleaned, isNot(contains('eyJhbGciOiJIUzI1NiJ9')));
      expect(cleaned, isNot(contains('sk-proj-abcd1234567890')));
      expect(cleaned, contains('[REDACTED]'));

      expect(AppBackendConfig.isSecureForSecrets('https://api.hitech.example'), isTrue);
      expect(AppBackendConfig.isSecureForSecrets('http://localhost:8000'), isTrue);
      expect(AppBackendConfig.isSecureForSecrets('http://127.0.0.1:8000'), isTrue);
      expect(AppBackendConfig.isSecureForSecrets('http://192.168.1.50:8000'), isFalse);
      expect(AppBackendConfig.isSecureForSecrets('http://example.com'), isFalse);
    });
  });
}

