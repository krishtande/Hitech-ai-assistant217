import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:hitech/core/ai/ai_provider.dart';
import 'package:hitech/core/ai/models/ai_model_constants.dart';
import 'package:hitech/core/ai/prompts/system_prompt.dart';
import 'package:hitech/core/utils/log_redactor.dart';
import 'package:hitech/models/chat_message.dart';

/// Real Anthropic Claude streaming provider using verified Claude Sonnet ID.
class ClaudeAiProvider implements AiProvider {
  final String apiKey;
  final String model;
  final http.Client _client;

  ClaudeAiProvider({
    required this.apiKey,
    this.model = AiModelConstants.claudeDefaultModel,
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
        'Invalid API key (Anthropic Claude): API key is missing.',
      );
    }

    final prepared = AiSystemPrompt.prepareConversationHistory(history);
    final url = Uri.parse('https://api.anthropic.com/v1/messages');

    final messages = <Map<String, dynamic>>[
      for (final msg in prepared.recent)
        {
          'role': msg.isUser ? 'user' : 'assistant',
          'content': msg.text,
        }
    ];

    final systemPrompt = AiSystemPrompt.build(
      persona: persona,
      earlierSummary: prepared.summary,
      creativeMode: creativeMode,
    );

    final requestBody = {
      'model': model,
      'max_tokens': AiModelConstants.maxOutputTokens,
      'temperature': AiSystemPrompt.resolveTemperature(creativeMode: creativeMode),
      'stream': true,
      'system': systemPrompt,
      'messages': messages,
    };

    final request = http.Request('POST', url)
      ..headers['x-api-key'] = apiKey
      ..headers['anthropic-version'] = '2023-06-01'
      ..headers['content-type'] = 'application/json'
      ..body = jsonEncode(requestBody);

    http.StreamedResponse response;
    try {
      response = await _client.send(request);
    } catch (e) {
      throw AiSystemPrompt.classifyError(e, providerName: 'Anthropic Claude');
    }

    if (response.statusCode != 200) {
      final errBody = await response.stream.bytesToString();
      throw AiSystemPrompt.classifyError(
        errBody,
        providerName: 'Anthropic Claude',
        statusCode: response.statusCode,
        responseBody: errBody,
      );
    }

    onMeta?.call(
      ChatReplyMeta(
        modelName: model,
        provider: 'claude',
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
          final type = data['type'] as String?;
          if (type == 'content_block_delta') {
            final delta = data['delta'];
            final text = delta?['text'] as String?;
            if (text != null && text.isNotEmpty) {
              yield text;
            }
          }
        } catch (e) {
          debugPrint('[ClaudeProvider] SSE Chunk decode error: ${redactSecrets('$e')}');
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
              Uri.parse('https://api.anthropic.com/v1/messages'),
              headers: {
                'x-api-key': apiKey,
                'anthropic-version': '2023-06-01',
                'content-type': 'application/json',
              },
              body: jsonEncode({
                'model': model,
                'max_tokens': 30,
                'temperature': 0.2,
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
          final blocks = (jsonDecode(resp.body) as Map<String, dynamic>)['content'] as List?;
          final text = blocks != null && blocks.isNotEmpty
              ? (blocks[0]['text'] as String?)
              : null;
          final title = text?.trim().replaceAll(RegExp(r'^[\"\x27]+|[\"\x27]+$'), '').trim();
          if (title != null && title.length >= 2 && title.length <= 60) {
            return title;
          }
        }
      } catch (e) {
        debugPrint('[ClaudeProvider] Title fallback triggered: ${redactSecrets('$e')}');
      }
    }

    if (cleanText.length <= 32) return cleanText;
    final words = cleanText.split(' ');
    if (words.length <= 5) return cleanText;
    return '${words.take(5).join(' ')}...';
  }
}
