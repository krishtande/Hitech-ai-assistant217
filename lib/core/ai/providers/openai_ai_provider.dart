import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:hitech/core/ai/ai_provider.dart';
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
  }) async* {
    if (apiKey.isEmpty) {
      throw const AiProviderException('OpenAI API Key is missing');
    }

    final url = Uri.parse('https://api.openai.com/v1/chat/completions');

    final messages = <Map<String, dynamic>>[
      {
        'role': 'system',
        'content': 'You are HiTech, a sovereign executive luxury AI assistant. '
            'Persona: ${persona ?? "Executive Advisor"}. '
            'Be concise, structured, and prioritize high-signal strategic insights.',
      }
    ];

    for (final msg in history) {
      messages.add({
        'role': msg.isUser ? 'user' : 'assistant',
        'content': msg.text,
      });
    }

    final requestBody = {
      'model': model,
      'messages': messages,
      'stream': true,
      'temperature': 0.7,
      'max_tokens': 2048,
    };

    final request = http.Request('POST', url)
      ..headers['Authorization'] = 'Bearer $apiKey'
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode(requestBody);

    http.StreamedResponse response;
    try {
      response = await _client.send(request);
    } catch (e) {
      throw AiProviderException('Failed to connect to OpenAI: $e', cause: e);
    }

    if (response.statusCode != 200) {
      final errBody = await response.stream.bytesToString();
      throw AiProviderException('OpenAI API Error (${response.statusCode}): $errBody');
    }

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
          debugPrint('[OpenAiProvider] SSE Chunk decode error: $e');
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
