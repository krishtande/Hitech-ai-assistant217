import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:hitech/core/ai/ai_provider.dart';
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
  }) async* {
    final cleanEndpoint = endpoint.trim().replaceAll(RegExp(r'/$'), '');
    final url = Uri.parse('$cleanEndpoint/api/chat');

    final messages = <Map<String, dynamic>>[
      {
        'role': 'system',
        'content': 'You are HiTech, an ultra-luxury sovereign AI assistant. '
            'Persona: ${persona ?? "Executive Advisor"}. '
            'Be concise, sharp, and structured.',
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
      'options': {
        'temperature': 0.7,
      },
    };

    final request = http.Request('POST', url)
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode(requestBody);

    http.StreamedResponse response;
    try {
      response = await _client.send(request);
    } catch (e) {
      throw AiProviderException('Cannot reach local Ollama daemon at $endpoint: $e', cause: e);
    }

    if (response.statusCode != 200) {
      final errBody = await response.stream.bytesToString();
      throw AiProviderException('Ollama Error (${response.statusCode}): $errBody');
    }

    // Ollama streams line-delimited JSON (NDJSON)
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
        debugPrint('[OllamaProvider] NDJSON parse error: $e');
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
