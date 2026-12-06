import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:hitech/core/ai/ai_provider.dart';
import 'package:hitech/core/ai/models/ai_model_constants.dart';
import 'package:hitech/core/ai/prompts/system_prompt.dart';
import 'package:hitech/core/utils/log_redactor.dart';
import 'package:hitech/models/chat_message.dart';

/// Real OpenAI streaming provider using GPT-4o / GPT-4o-mini.
class OpenAiProvider implements AiProvider {
  final String apiKey;
  final String model;
  final http.Client _client;

  OpenAiProvider({
    required this.apiKey,
    this.model = 'gpt-4o',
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
    if (apiKey.isEmpty) {
      throw const AiProviderException(
        'Invalid API key (OpenAI): API key is missing.',
      );
    }

    final prepared = AiSystemPrompt.prepareConversationHistory(history);
    final url = Uri.parse('https://api.openai.com/v1/chat/completions');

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
      'temperature': AiSystemPrompt.resolveTemperature(creativeMode: creativeMode),
      'max_tokens': AiModelConstants.maxOutputTokens,
    };

    final request = http.Request('POST', url)
      ..headers['Authorization'] = 'Bearer $apiKey'
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode(requestBody);

    http.StreamedResponse response;
    try {
      response = await _client.send(request);
    } catch (e) {
      throw AiSystemPrompt.classifyError(e, providerName: 'OpenAI');
    }

    if (response.statusCode != 200) {
      final errBody = await response.stream.bytesToString();
      throw AiSystemPrompt.classifyError(
        errBody,
        providerName: 'OpenAI',
        statusCode: response.statusCode,
        responseBody: errBody,
      );
    }

    onMeta?.call(
      ChatReplyMeta(
        modelName: model,
        provider: 'openai',
        isLiveSearch: false,
        isOffline: false,
      ),
    );

    final lines = response.stream.transform(utf8.decoder).transform(const LineSplitter());

    await for (final line in lines) {
      if (line.startsWith('data: ')) {
        final jsonStr = line.substring(6).trim();
        if (jsonStr.isEmpty || jsonStr == '[DONE]') continue;

        try {
          final data = jsonDecode(jsonStr);
          final choices = data['choices'] as List?;
          if (choices != null && choices.isNotEmpty) {
            final delta = choices[0]['delta'];
            final content = delta?['content'] as String?;
            if (content != null && content.isNotEmpty) {
              yield content;
            }
          }
        } catch (e) {
          debugPrint('[OpenAiProvider] SSE Chunk decode error: ${redactSecrets('$e')}');
        }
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

    if (apiKey.trim().isNotEmpty && cleanText.isNotEmpty) {
      try {
        final resp = await _client
            .post(
              Uri.parse('https://api.openai.com/v1/chat/completions'),
              headers: {
                'Authorization': 'Bearer $apiKey',
                'Content-Type': 'application/json',
              },
              body: jsonEncode({
                'model': model,
                'temperature': 0.2,
                'max_tokens': 30,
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
            .timeout(const Duration(seconds: 10));
        if (resp.statusCode == 200) {
          final choices = (jsonDecode(resp.body) as Map<String, dynamic>)['choices'] as List?;
          final text = choices != null && choices.isNotEmpty
              ? (choices[0]['message']?['content'] as String?)
              : null;
          final title = text?.trim().replaceAll(RegExp(r'^[\"\x27]+|[\"\x27]+$'), '').trim();
          if (title != null && title.length >= 2 && title.length <= 60) {
            return title;
          }
        }
      } catch (e) {
        debugPrint('[OpenAiProvider] Title fallback triggered: ${redactSecrets('$e')}');
      }
    }

    if (cleanText.length <= 32) return cleanText;
    final words = cleanText.split(' ');
    if (words.length <= 5) return cleanText;
    return '${words.take(5).join(' ')}...';
  }
}
