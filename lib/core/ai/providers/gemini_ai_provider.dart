import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:hitech/core/ai/ai_provider.dart';
import 'package:hitech/models/chat_message.dart';

/// Real Google Gemini streaming provider using Gemini 1.5 Pro / Flash.
class GeminiAiProvider implements AiProvider {
  final String apiKey;
  final String model;
  final http.Client _client;

  GeminiAiProvider({
    required this.apiKey,
    this.model = 'gemini-1.5-flash',
    http.Client? client,
  }) : _client = client ?? http.Client();

  @override
  Stream<String> streamReply(
    List<ChatMessage> history, {
    String? persona,
  }) async* {
    if (apiKey.isEmpty) {
      throw const AiProviderException('Google Gemini API Key is missing');
    }

    final url = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/$model:streamGenerateContent?alt=sse&key=$apiKey',
    );

    // Build contents
    final contents = <Map<String, dynamic>>[];
    for (final msg in history) {
      final role = msg.isUser ? 'user' : 'model';
      contents.add({
        'role': role,
        'parts': [{'text': msg.text}],
      });
    }

    final systemText = persona != null && persona.isNotEmpty
        ? 'You are HiTech, an executive sovereign luxury AI assistant. Persona: $persona. '
            'Be concise, decisive, and adopt a bottom-line-up-front (BLUF) presentation style. '
            'You speak fluently in English, Hindi, and Hinglish (Hindi written in Roman script). Match user tone.'
        : 'You are HiTech, a sovereign, high-intelligence executive luxury AI assistant. '
            'You speak fluently in English, Hindi, and Hinglish (Hindi written in Roman/Latin script). '
            'Always match the language and tone of the user. '
            'Provide direct, accurate, structured, and helpful answers using clean Markdown formatting, code snippets, and bullet points. '
            'If the user writes in Hindi or Hinglish, reply naturally and warmly in Hinglish/Hindi. Never give robotic boilerplate.';

    final systemInstruction = {
      'parts': [
        {'text': systemText}
      ]
    };

    final requestBody = {
      'contents': contents,
      'systemInstruction': systemInstruction,
      'generationConfig': {
        'temperature': 0.7,
        'maxOutputTokens': 2048,
      },
    };

    final request = http.Request('POST', url)
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode(requestBody);

    http.StreamedResponse response;
    try {
      response = await _client.send(request);
    } catch (e) {
      throw AiProviderException('Failed to connect to Google Gemini: $e', cause: e);
    }

    if (response.statusCode != 200) {
      final errBody = await response.stream.bytesToString();
      String friendlyMessage = 'Gemini API Error (${response.statusCode})';
      try {
        final errJson = jsonDecode(errBody) as Map<String, dynamic>;
        final errObj = errJson['error'];
        if (errObj is Map && errObj['message'] != null) {
          friendlyMessage = errObj['message'] as String;
        }
      } catch (_) {}
      throw AiProviderException(friendlyMessage);
    }

    // Stream SSE data chunks
    final lines = response.stream.transform(utf8.decoder).transform(const LineSplitter());

    await for (final line in lines) {
      if (line.startsWith('data: ')) {
        final jsonStr = line.substring(6).trim();
        if (jsonStr.isEmpty) continue;

        try {
          final data = jsonDecode(jsonStr);
          final candidates = data['candidates'] as List?;
          if (candidates != null && candidates.isNotEmpty) {
            final content = candidates[0]['content'];
            final parts = content?['parts'] as List?;
            if (parts != null && parts.isNotEmpty) {
              for (final part in parts) {
                final text = part['text'] as String?;
                if (text != null && text.isNotEmpty) {
                  yield text;
                }
              }
            }
          }
        } catch (e) {
          debugPrint('[GeminiProvider] SSE Chunk decode error: $e');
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
