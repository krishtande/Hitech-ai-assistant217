import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:hitech/core/ai/ai_provider.dart';
import 'package:hitech/core/ai/models/ai_model_constants.dart';
import 'package:hitech/core/ai/prompts/system_prompt.dart';
import 'package:hitech/core/utils/log_redactor.dart';
import 'package:hitech/models/chat_message.dart';

/// Local Ollama streaming provider for 100% on-device air-gapped LLM inference.
class OllamaAiProvider implements AiProvider {
  final String endpoint;
  final String model;
  final http.Client _client;

  OllamaAiProvider({
    this.endpoint = 'http://localhost:11434',
    this.model = 'llama3',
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
    final cleanEndpoint = endpoint.trim().replaceAll(RegExp(r'/$'), '');
    final url = Uri.parse('$cleanEndpoint/api/chat');
    final prepared = AiSystemPrompt.prepareConversationHistory(history);

    final messages = <Map<String, dynamic>>[
      {
        'role': 'system',
        'content': AiSystemPrompt.build(
          persona: persona,
          earlierSummary: prepared.summary,
          creativeMode: creativeMode,
        ),
      },
      for (final msg in prepared.recent)
        {
          'role': msg.isUser ? 'user' : 'assistant',
          'content': msg.text,
        },
    ];

    final requestBody = {
      'model': model,
      'messages': messages,
      'stream': true,
      'options': {
        'temperature': AiSystemPrompt.resolveTemperature(creativeMode: creativeMode),
        'num_predict': AiModelConstants.maxOutputTokens,
      },
    };

    final request = http.Request('POST', url)
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode(requestBody);

    http.StreamedResponse response;
    try {
      response = await _client.send(request);
    } catch (e) {
      throw AiSystemPrompt.classifyError(e, providerName: 'Local Ollama');
    }

    if (response.statusCode != 200) {
      final errBody = await response.stream.bytesToString();
      throw AiSystemPrompt.classifyError(
        errBody,
        providerName: 'Local Ollama',
        statusCode: response.statusCode,
        responseBody: errBody,
      );
    }

    onMeta?.call(
      ChatReplyMeta(
        modelName: 'Ollama · $model',
        provider: 'ollama',
        isLiveSearch: false,
        isOffline: true,
      ),
    );

    final lines = response.stream.transform(utf8.decoder).transform(const LineSplitter());

    await for (final line in lines) {
      if (line.trim().isEmpty) continue;
      try {
        final data = jsonDecode(line);
        final msg = data['message'];
        final content = msg?['content'] as String?;
        if (content != null && content.isNotEmpty) {
          yield content;
        }
      } catch (e) {
        debugPrint('[OllamaProvider] NDJSON parse error: ${redactSecrets('$e')}');
      }
    }
  }

  @override
  Future<String> generateTitle(List<ChatMessage> history) async {
    final firstUserMsg = history.firstWhere(
      (m) => m.isUser,
      orElse: () => history.first,
    );
    final cleanText = firstUserMsg.text.replaceAll('\n', ' ').trim();

    if (cleanText.isNotEmpty) {
      try {
        final cleanEndpoint = endpoint.trim().replaceAll(RegExp(r'/$'), '');
        final resp = await _client
            .post(
              Uri.parse('$cleanEndpoint/api/chat'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({
                'model': model,
                'stream': false,
                'options': {'temperature': 0.2, 'num_predict': 30},
                'messages': [
                  {
                    'role': 'user',
                    'content':
                        'Generate a crisp 3 to 5 word executive title for this topic. '
                            'Return ONLY plain title text: '
                            '${cleanText.length > 250 ? cleanText.substring(0, 250) : cleanText}',
                  }
                ],
              }),
            )
            .timeout(const Duration(seconds: 8));
        if (resp.statusCode == 200) {
          final data = jsonDecode(resp.body) as Map<String, dynamic>;
          final text = data['message']?['content'] as String?;
          final title = text?.trim().replaceAll(RegExp(r'^[\"\x27]+|[\"\x27]+$'), '').trim();
          if (title != null && title.length >= 2 && title.length <= 60) {
            return title;
          }
        }
      } catch (e) {
        debugPrint('[OllamaProvider] Title fallback triggered: ${redactSecrets('$e')}');
      }
    }

    if (cleanText.length <= 32) return cleanText;
    final words = cleanText.split(' ');
    if (words.length <= 5) return cleanText;
    return '${words.take(5).join(' ')}...';
  }
}
