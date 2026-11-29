import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:hitech/core/ai/ai_provider.dart';
import 'package:hitech/features/documents/state/document_library_controller.dart';
import 'package:hitech/models/chat_message.dart';

/// Zero-key OpenAI-compatible AI provider backed by Pollinations Text AI.
///
/// Works natively across Web (CORS enabled), Desktop, and Mobile even when the
/// user has not yet configured a personal Gemini / Claude / OpenAI key.
class PollinationsTextAiProvider implements AiProvider {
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
  }) async* {
    final trimmedHistory = history.length > 14
        ? history.sublist(history.length - 14)
        : history;

    final systemPrompt =
        'You are HiTech, a sovereign, intelligent executive AI assistant. '
        'Active Persona: ${persona ?? "Executive Advisor"}. '
        'You speak fluently in English, Hindi, and Hinglish (Hindi written in Roman script). '
        'Always match the user\'s language cleanly. Give accurate, truthful, direct, well-structured '
        'Markdown answers with practical code examples when asked. If you are unsure about live real-time '
        'facts after your knowledge cutoff, clearly state what is known rather than fabricating details.';

    final messages = <Map<String, String>>[
      {'role': 'system', 'content': systemPrompt},
      for (final msg in trimmedHistory)
        if (msg.text.trim().isNotEmpty)
          {
            'role': msg.role == MessageRole.user ? 'user' : 'assistant',
            'content': msg.text.trim(),
          },
    ];

    // 1. Try true SSE streaming first
    bool yieldedAnyContent = false;
    try {
      final req = http.Request('POST', Uri.parse(_endpoint))
        ..headers['Content-Type'] = 'application/json'
        ..headers['Accept'] = 'text/event-stream'
        ..body = jsonEncode({
          'model': model,
          'stream': true,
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
            // Strictly stream user-facing content; skip internal reasoning tokens
            final content = delta?['content'] as String?;
            if (content != null && content.isNotEmpty) {
              yieldedAnyContent = true;
              yield content;
            }
          } catch (_) {
            // Skip malformed SSE line
          }
        }

        if (yieldedAnyContent) {
          return;
        }
      }
    } catch (_) {
      if (yieldedAnyContent) rethrow;
    }

    // 2. Fallback: Non-streaming JSON request
    final resp = await _client
        .post(
          Uri.parse(_endpoint),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'model': model,
            'stream': false,
            'messages': messages,
          }),
        )
        .timeout(const Duration(seconds: 25));

    if (resp.statusCode != 200) {
      throw AiProviderException(
        'Pollinations Text AI returned HTTP ${resp.statusCode}',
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
      throw const AiProviderException('Empty response from AI provider');
    }

    final words = content.split(' ');
    for (int i = 0; i < words.length; i++) {
      yield i == words.length - 1 ? words[i] : '${words[i]} ';
      await Future.delayed(const Duration(milliseconds: 12));
    }
  }

  @override
  Future<String> generateTitle(List<ChatMessage> history) async {
    final firstUser =
        history.where((m) => m.role == MessageRole.user).firstOrNull?.text ??
            'Conversation';
    final docName = DocumentLibraryController.extractDocumentNameFromPrompt(firstUser);
    final query = DocumentLibraryController.extractUserQueryFromPrompt(firstUser);
    final clean = (docName != null ? '$docName: $query' : query).trim();
    final words = clean.split(RegExp(r'\s+'));
    return words.length <= 5 ? clean : '${words.take(5).join(' ')}...';
  }
}
