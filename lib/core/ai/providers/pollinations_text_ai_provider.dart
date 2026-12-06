import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:hitech/core/ai/ai_provider.dart';
import 'package:hitech/core/ai/models/ai_model_constants.dart';
import 'package:hitech/core/ai/prompts/followup_helper.dart';
import 'package:hitech/core/ai/prompts/system_prompt.dart';
import 'package:hitech/features/documents/state/document_library_controller.dart';
import 'package:hitech/models/chat_message.dart';

/// Zero-key OpenAI-compatible AI provider backed by Pollinations Text AI.
///
/// Kept strictly as an explicit zero-key / offline fallback engine and always
/// prefixes responses with `'Offline mode: limited answers'`.
class PollinationsTextAiProvider implements AiProvider, FollowUpGenerator {
  final String model;
  final http.Client _client;

  static const String _endpoint = 'https://text.pollinations.ai/openai';

  PollinationsTextAiProvider({
    this.model = 'openai-fast',
    http.Client? client,
  }) : _client = client ?? http.Client();

  @override
  Stream<String> streamReply(
    List<ChatMessage> history, {
    String? persona,
    bool creativeMode = false,
    void Function(List<ChatSource>)? onSources,
    void Function(ChatReplyMeta)? onMeta,
  }) async* {
    final prepared = AiSystemPrompt.prepareConversationHistory(history);
    final systemPrompt = AiSystemPrompt.build(
      persona: persona,
      earlierSummary: prepared.summary,
      creativeMode: creativeMode,
    );
    final temperature = AiSystemPrompt.resolveTemperature(creativeMode: creativeMode);

    final messages = <Map<String, String>>[
      {'role': 'system', 'content': systemPrompt},
      for (final msg in prepared.recent)
        if (msg.text.trim().isNotEmpty)
          {
            'role': msg.role == MessageRole.user ? 'user' : 'assistant',
            'content': msg.text.trim(),
          },
    ];

    // 1. Try true SSE streaming first
    bool yieldedAnyContent = false;
    bool badgeSent = false;
    try {
      final req = http.Request('POST', Uri.parse(_endpoint))
        ..headers['Content-Type'] = 'application/json'
        ..headers['Accept'] = 'text/event-stream'
        ..body = jsonEncode({
          'model': model,
          'stream': true,
          'temperature': temperature,
          'max_tokens': AiModelConstants.maxOutputTokens,
          'messages': messages,
        });

      final streamedResp = await _client.send(req).timeout(
        const Duration(seconds: 30),
      );

      if (streamedResp.statusCode == 200) {
        final lines = streamedResp.stream
            .transform(utf8.decoder)
            .transform(const LineSplitter());

        await for (final line in lines) {
          final trimmed = line.trim();
          if (!trimmed.startsWith('data:')) continue;
          final dataStr = trimmed.substring(5).trim();
          if (dataStr == '[DONE]' || dataStr.isEmpty) continue;

          try {
            final data = jsonDecode(dataStr) as Map<String, dynamic>;
            final choices = data['choices'] as List<dynamic>?;
            if (choices == null || choices.isEmpty) continue;
            final delta = choices.first['delta'] as Map<String, dynamic>?;
            final content = delta?['content'] as String?;
            if (content != null && content.isNotEmpty) {
              if (!badgeSent) {
                badgeSent = true;
                onMeta?.call(
                  ChatReplyMeta(
                    modelName: 'Pollinations ($model)',
                    provider: 'pollinations',
                    isLiveSearch: false,
                    isOffline: true,
                  ),
                );
                yield '${AiSystemPrompt.offlineModeBadge}\n\n';
              }
              yieldedAnyContent = true;
              yield content;
            }
          } catch (_) {}
        }

        if (yieldedAnyContent) {
          return;
        }
      }
    } catch (_) {
      if (yieldedAnyContent) rethrow;
    }

    // 2. Non-streaming fallback request
    http.Response resp;
    try {
      resp = await _client
          .post(
            Uri.parse(_endpoint),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'model': model,
              'stream': false,
              'temperature': temperature,
              'max_tokens': AiModelConstants.maxOutputTokens,
              'messages': messages,
            }),
          )
          .timeout(const Duration(seconds: 25));
    } catch (e) {
      throw AiSystemPrompt.classifyError(e, providerName: 'Pollinations Fallback AI');
    }

    if (resp.statusCode != 200) {
      throw AiSystemPrompt.classifyError(
        resp.body,
        providerName: 'Pollinations Fallback AI',
        statusCode: resp.statusCode,
        responseBody: resp.body,
      );
    }

    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    final choices = decoded['choices'] as List<dynamic>?;
    final firstChoice = (choices != null && choices.isNotEmpty)
        ? choices.first as Map<String, dynamic>?
        : null;
    final msgMap = firstChoice?['message'] as Map<String, dynamic>?;
    final content = msgMap?['content'] as String?;

    if (content == null || content.trim().isEmpty) {
      throw const AiProviderException('Empty response from fallback AI provider.');
    }

    onMeta?.call(
      ChatReplyMeta(
        modelName: 'Pollinations ($model)',
        provider: 'pollinations',
        isLiveSearch: false,
        isOffline: true,
      ),
    );
    yield '${AiSystemPrompt.offlineModeBadge}\n\n';
    yield content;
  }

  @override
  Future<String> generateTitle(List<ChatMessage> history) async {
    final firstUser =
        history.where((m) => m.role == MessageRole.user).firstOrNull?.text ??
            'Conversation';
    final docName = DocumentLibraryController.extractDocumentNameFromPrompt(firstUser);
    final query = DocumentLibraryController.extractUserQueryFromPrompt(firstUser);
    final clean = (docName != null ? '$docName: $query' : query).trim();

    if (clean.isNotEmpty) {
      try {
        final resp = await _client
            .post(
              Uri.parse(_endpoint),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({
                'model': model,
                'stream': false,
                'temperature': 0.2,
                'max_tokens': 30,
                'messages': [
                  {
                    'role': 'user',
                    'content':
                        'Generate a crisp 3 to 5 word title for this message. '
                            'Return ONLY plain text: '
                            '${clean.length > 250 ? clean.substring(0, 250) : clean}',
                  }
                ],
              }),
            )
            .timeout(const Duration(seconds: 8));
        if (resp.statusCode == 200) {
          final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
          final choices = decoded['choices'] as List<dynamic>?;
          final text = (choices != null && choices.isNotEmpty)
              ? (choices.first['message']?['content'] as String?)
              : null;
          final title = text?.trim().replaceAll(RegExp(r'^[\"\x27]+|[\"\x27]+$'), '').trim();
          if (title != null && title.length >= 2 && title.length <= 60) {
            return title;
          }
        }
      } catch (_) {}
    }

    final words = clean.split(RegExp(r'\s+'));
    return words.length <= 5 ? clean : '${words.take(5).join(' ')}...';
  }

  @override
  Future<List<String>> generateFollowUps(
    List<ChatMessage> history, {
    String? languageCode,
  }) async {
    final promptSpec = FollowUpHelper.buildPrompt(
      history,
      languageCode: languageCode,
    );
    try {
      final resp = await _client
          .post(
            Uri.parse(_endpoint),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'model': model,
              'stream': false,
              'temperature': 0.4,
              'max_tokens': 160,
              'messages': [
                {'role': 'user', 'content': promptSpec.prompt}
              ],
            }),
          )
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
        final choices = decoded['choices'] as List<dynamic>?;
        final text = (choices != null && choices.isNotEmpty)
            ? (choices.first['message']?['content'] as String?)
            : null;
        final parsed = FollowUpHelper.parseSuggestions(text ?? '');
        if (parsed.isNotEmpty) {
          return FollowUpHelper.ensureThree(parsed, promptSpec.detectedLang);
        }
      }
    } catch (_) {}
    return FollowUpHelper.fallbackForLanguage(promptSpec.detectedLang);
  }
}
