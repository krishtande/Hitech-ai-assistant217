import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/core/ai/ai_provider.dart';
import 'package:hitech/core/ai/proxy_ai_provider.dart';
import 'package:hitech/models/chat_message.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 7: ProxyAiProvider Client Verification', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({
        'hitech_proxy_device_token': 'fake_jwt_token_123',
      });
    });

    test('ProxyAiProvider parses SSE streaming tokens accurately', () async {
      final sseStreamData = [
        'data: {"token": "Strategic "}\n\n',
        'data: {"token": "portfolio "}\n\n',
        'data: {"token": "secured."}\n\n',
        'event: done\ndata: [DONE]\n\n',
      ].join();

      final mockClient = MockClient((request) async {
        expect(request.url.path, equals('/v1/chat/stream'));
        expect(request.headers['Authorization'], equals('Bearer fake_jwt_token_123'));
        expect(request.headers['Accept'], equals('text/event-stream'));
        return http.Response(sseStreamData, 200, headers: {'content-type': 'text/event-stream'});
      });

      final provider = ProxyAiProvider(
        baseUrl: 'http://localhost:8000',
        client: mockClient,
      );

      final history = [
        ChatMessage(
          id: 'msg-1',
          role: MessageRole.user,
          text: 'Review portfolio',
          createdAt: DateTime.now(),
          status: MessageStatus.done,
        )
      ];

      final chunks = await provider.streamReply(history).toList();
      expect(chunks.join(), equals('Strategic portfolio secured.'));
    });

    test('ProxyAiProvider maps HTTP 429 quota exhaustion to friendly message', () async {
      final mockClient = MockClient((request) async {
        return http.Response('Rate limit exceeded', 429);
      });

      final provider = ProxyAiProvider(
        baseUrl: 'http://localhost:8000',
        client: mockClient,
      );

      final history = [
        ChatMessage(
          id: 'msg-2',
          role: MessageRole.user,
          text: 'Intense computation query',
          createdAt: DateTime.now(),
          status: MessageStatus.done,
        )
      ];

      expect(
        () => provider.streamReply(history).toList(),
        throwsA(isA<AiProviderException>().having(
          (e) => e.message,
          'message',
          contains('HiTech is resting, try again in a minute'),
        )),
      );
    });

    test('ProxyAiProvider maps offline network drop to sovereign offline notice', () async {
      final mockClient = MockClient((request) async {
        throw const SocketException('Failed host lookup');
      });

      final provider = ProxyAiProvider(
        baseUrl: 'http://localhost:8000',
        client: mockClient,
      );

      final history = [
        ChatMessage(
          id: 'msg-3',
          role: MessageRole.user,
          text: 'Status',
          createdAt: DateTime.now(),
          status: MessageStatus.done,
        )
      ];

      expect(
        () => provider.streamReply(history).toList(),
        throwsA(isA<AiProviderException>().having(
          (e) => e.message,
          'message',
          contains('sovereign offline mode'),
        )),
      );
    });

    test('ProxyAiProvider halts immediately when daily message cap is reached', () async {
      final mockClient = MockClient((request) async {
        fail('Should not make any HTTP requests when daily cap is exceeded');
      });

      final provider = ProxyAiProvider(
        baseUrl: 'http://localhost:8000',
        client: mockClient,
        dailyCapChecker: () => false, // Cap reached
      );

      final history = [
        ChatMessage(
          id: 'msg-4',
          role: MessageRole.user,
          text: 'Quota test',
          createdAt: DateTime.now(),
          status: MessageStatus.done,
        )
      ];

      expect(
        () => provider.streamReply(history).toList(),
        throwsA(isA<AiProviderException>().having(
          (e) => e.message,
          'message',
          contains('Daily message cap reached'),
        )),
      );
    });

    test('ProxyAiProvider generates short conversation title via /v1/title', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.path, equals('/v1/title'));
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['history'], isNotEmpty);
        return http.Response(jsonEncode({'title': 'Private Debt Synthesis'}), 200);
      });

      final provider = ProxyAiProvider(
        baseUrl: 'http://localhost:8000',
        client: mockClient,
      );

      final history = [
        ChatMessage(
          id: 'msg-5',
          role: MessageRole.user,
          text: 'Assess private debt allocation for next quarter',
          createdAt: DateTime.now(),
          status: MessageStatus.done,
        )
      ];

      final title = await provider.generateTitle(history);
      expect(title, equals('Private Debt Synthesis'));
    });
  });
}
