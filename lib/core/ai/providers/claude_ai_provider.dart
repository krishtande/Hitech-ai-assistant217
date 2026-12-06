import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:hitech/core/ai/ai_provider.dart';
import 'package:hitech/core/ai/models/ai_model_constants.dart';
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
  }) async* {
    if (apiKey.isEmpty) {
      throw const AiProviderException('Anthropic API Key is missing');
    }

    final url = Uri.parse('https://api.anthropic.com/v1/messages');

    final messages = <Map<String, dynamic>>[];
    for (final msg in history) {
      messages.add({
        'role': msg.isUser ? 'user' : 'assistant',
        'content': msg.text,
      });
    }

    final systemPrompt = 'You are HiTech, a sovereign executive AI assistant. '
        'Persona: ${persona ?? "Executive Advisor"}. '
        'Provide rigorous, bottom-line-up-front (BLUF) strategic answers. '
        'Avoid filler or disclaimers; deliver executive clarity.';

    final requestBody = {
      'model': model,
      'max_tokens': 2048,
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
      throw AiProviderException('Failed to connect to Anthropic Claude: $e', cause: e);
    }

    if (response.statusCode != 200) {
      final errBody = await response.stream.bytesToString();
      throw AiProviderException('Anthropic API Error (${response.statusCode}): $errBody');
    }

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
          debugPrint('[ClaudeProvider] SSE Chunk decode error: $e');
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
    if (cleanText.length <= 32) return cleanText;

    final words = cleanText.split(' ');
    if (words.length <= 5) return cleanText;
    return '${words.take(5).join(' ')}...';
  }
}
