import 'dart:convert';
import 'dart:typed_data';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/core/ai/ai_provider.dart';
import 'package:hitech/core/theme/app_theme.dart';
import 'package:hitech/data/database/app_database.dart';
import 'package:hitech/data/repositories/conversation_repository.dart';
import 'package:hitech/features/chat/presentation/widgets/message_markdown.dart';
import 'package:hitech/features/chat/services/chat_image_intent.dart';
import 'package:hitech/features/chat/state/chat_controller.dart';
import 'package:hitech/features/image_studio/services/image_studio_api_client.dart';
import 'package:hitech/models/chat_message.dart';
import 'package:hitech/models/conversation.dart';

// Minimal 1x1 transparent PNG
const String _kTinyPngBase64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aK1QAAAAASUVORK5CYII=';

class _InMemoryConvRepo extends ConversationRepository {
  _InMemoryConvRepo() : super(AppDatabase(NativeDatabase.memory()));

  @override
  Future<String> createConversation({String? title}) async => 'conv-inline-img';

  @override
  Future<void> saveMessage(String conversationId, ChatMessage message) async {}

  @override
  Future<void> updateTitle(String conversationId, String title) async {}

  @override
  Future<Conversation?> getConversation(String id) async => null;

  @override
  Stream<List<Conversation>> watchConversations() => const Stream.empty();
}

class _UnusedAiProvider implements AiProvider {
  @override
  Future<String> generateTitle(List<ChatMessage> history) async => 'Generated Image';

  @override
  Stream<String> streamReply(
    List<ChatMessage> history, {
    String? persona,
    bool creativeMode = false,
    void Function(List<ChatSource> sources)? onSources,
    void Function(ChatReplyMeta meta)? onMeta,
  }) =>
      const Stream.empty();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('ChatImageIntentDetector routes creation requests and skips explanations', () {
    expect(ChatImageIntentDetector.isImageGenerationRequest('ek sher ki image banao'), isTrue);
    expect(ChatImageIntentDetector.isImageGenerationRequest('photo generate Royal Enfield beach'), isTrue);
    expect(ChatImageIntentDetector.isImageGenerationRequest('generate an anime portrait'), isTrue);
    expect(ChatImageIntentDetector.isImageGenerationRequest('tasveer bana do'), isTrue);

    expect(ChatImageIntentDetector.isImageGenerationRequest('image compression kya hota hai'), isFalse);
    expect(ChatImageIntentDetector.isImageGenerationRequest('how to generate pdf in flutter'), isFalse);
    expect(ChatImageIntentDetector.isImageGenerationRequest('CPI ka matlab kya hota hai'), isFalse);
    expect(ChatImageIntentDetector.isImageGenerationRequest('/image neon car'), isFalse);

    expect(ChatImageIntentDetector.detectStyle('anime landscape banao'), 'anime');
    expect(ChatImageIntentDetector.detectAspect('cinematic 16:9 image banao'), '16:9');
  });

  test('ChatController.generateInlineImage routes to /v1/image/generate and embeds inline image instead of text',
      () async {
    final mockClient = MockClient((req) async {
      expect(req.url.path, '/v1/image/generate');
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      expect(body['prompt'], 'ek sher ki image banao');
      return http.Response(
        jsonEncode({
          'status': 'ok',
          'images': [_kTinyPngBase64],
          'mime_type': 'image/png',
          'seed': 77,
          'provider': 'gemini',
          'model': 'gemini-3.1-flash-lite-image',
          'original_prompt': 'ek sher ki image banao',
          'final_prompt': 'A majestic Bengal lion standing in misty Himalayan forest...',
          'negative_prompt': 'blurry, extra fingers, deformed, watermark, text artifacts',
          'is_mock': false,
          'latency_ms': 180,
          'quota_remaining': 49,
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final apiClient = ImageStudioApiClient(baseUrl: 'http://127.0.0.1:8000', client: mockClient);
    final repo = _InMemoryConvRepo();
    final container = ProviderContainer(
      overrides: [
        conversationRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);

    final ref = container.read(Provider((r) => r));
    final ctrl = ChatController(repo, ref, _UnusedAiProvider(), apiClient);
    addTearDown(ctrl.dispose);

    await ctrl.generateInlineImage(
      userText: 'ek sher ki image banao',
      prompt: 'ek sher ki image banao',
    );

    expect(ctrl.state.messages.length, 2);
    final assistant = ctrl.state.messages.last;
    expect(assistant.role, MessageRole.assistant);
    expect(assistant.status, MessageStatus.done);
    expect(assistant.text, startsWith('![ek sher ki image banao](data:image/png;base64,'));
    expect(assistant.modelName, 'gemini · gemini-3.1-flash-lite-image');
  });

  test('ChatController.generateInlineImage surfaces clear error when /v1/image/generate fails (no fake image)',
      () async {
    final failClient = MockClient((req) async {
      return http.Response(
        jsonEncode({
          'status': 'error',
          'code': 'IMAGE_GENERATION_FAILED',
          'message': 'All providers unavailable',
          'detail': 'All providers unavailable',
        }),
        503,
      );
    });

    final apiClient = ImageStudioApiClient(baseUrl: 'http://127.0.0.1:8000', client: failClient);
    final repo = _InMemoryConvRepo();
    final container = ProviderContainer(
      overrides: [
        conversationRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);

    final ref = container.read(Provider((r) => r));
    final ctrl = ChatController(repo, ref, _UnusedAiProvider(), apiClient);
    addTearDown(ctrl.dispose);

    await ctrl.generateInlineImage(
      userText: 'photo generate temple',
      prompt: 'photo generate temple',
    );

    final errMsg = ctrl.state.messages.last;
    expect(errMsg.status, MessageStatus.error);
    expect(errMsg.text, contains('IMAGE_GENERATION_FAILED'));
    expect(errMsg.text, isNot(contains('data:image/')));
  });

  testWidgets('MessageMarkdown renders data:image base64 inline via Image.memory', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: const Scaffold(
          body: MessageMarkdown(
            data: '![Test Image](data:image/png;base64,$_kTinyPngBase64)',
          ),
        ),
      ),
    );
    await tester.pump();

    final imageFinder = find.byType(Image);
    expect(imageFinder, findsOneWidget);
    final imgWidget = tester.widget<Image>(imageFinder);
    expect(imgWidget.image, isA<MemoryImage>());
    expect((imgWidget.image as MemoryImage).bytes, equals(Uint8List.fromList(base64Decode(_kTinyPngBase64))));
  });
}
