import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:hitech/core/ai/ai_provider.dart';
import 'package:hitech/core/ai/models/ai_model_constants.dart';
import 'package:hitech/core/utils/log_redactor.dart';
import 'package:hitech/features/documents/state/document_library_controller.dart';
import 'package:hitech/models/chat_message.dart';

/// Real Google Gemini streaming provider using shared model & generation constants.
class GeminiAiProvider implements AiProvider {
  static const List<String> _fallbackModels =
      AiModelConstants.geminiChatModelFallbacks;

  static List<String> get fallbackModels => _fallbackModels;

  final String apiKey;
  final String model;
  final http.Client _client;

  GeminiAiProvider({
    required this.apiKey,
    this.model = AiModelConstants.geminiChatModel,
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
        ? 'You are HiTech, an executive sovereign AI assistant. Persona: $persona. '
            'Be concise, decisive, and adopt a bottom-line-up-front (BLUF) presentation style. '
            'You speak fluently in English, Hindi, and Hinglish (Hindi written in Roman script). Match user tone.'
        : 'You are HiTech, a sovereign, high-intelligence executive AI assistant. '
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
        'temperature': AiModelConstants.geminiTemperature,
        'maxOutputTokens': AiModelConstants.geminiMaxOutputTokens,
      },
    };

    final candidateModels = <String>{
      if (model.isNotEmpty && !model.contains('1.5')) model,
      ..._fallbackModels,
    }.toList();

    http.StreamedResponse? response;
    String lastError = 'Gemini API request failed';

    for (final activeModel in candidateModels) {
      final url = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$activeModel:streamGenerateContent?alt=sse',
      );
      final request = http.Request('POST', url)
        ..headers['Content-Type'] = 'application/json'
        ..headers['x-goog-api-key'] = apiKey
        ..body = jsonEncode(requestBody);

      http.StreamedResponse candidateResponse;
      try {
        candidateResponse = await _client.send(request);
      } catch (e) {
        throw AiProviderException(
          'Failed to connect to Google Gemini: ${redactSecrets('$e')}',
          cause: e,
        );
      }

      if (candidateResponse.statusCode == 200) {
        response = candidateResponse;
        break;
      }

      final errBody = await candidateResponse.stream.bytesToString();
      lastError = 'Gemini API Error (${candidateResponse.statusCode})';
      try {
        final errJson = jsonDecode(errBody) as Map<String, dynamic>;
        final errObj = errJson['error'];
        if (errObj is Map && errObj['message'] != null) {
          lastError = errObj['message'] as String;
        }
      } catch (_) {}

      // If model retired / not found on v1beta (404), try next candidate model automatically
      final isModelMissing = candidateResponse.statusCode == 404 ||
          lastError.toLowerCase().contains('is not found') ||
          lastError.toLowerCase().contains('not supported for generatecontent');
      if (!isModelMissing) {
        throw AiProviderException(lastError);
      }
    }

    if (response == null) {
      throw AiProviderException(lastError);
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
          debugPrint('[GeminiProvider] SSE Chunk decode error: ${redactSecrets('$e')}');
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

    final rawText = firstUserMsg.text;
    final docName = DocumentLibraryController.extractDocumentNameFromPrompt(rawText);
    final extractedQuery = DocumentLibraryController.extractUserQueryFromPrompt(rawText);
    final cleanText = (docName != null ? '$docName: $extractedQuery' : extractedQuery)
        .replaceAll('\n', ' ')
        .trim();
    if (cleanText.length <= 32) return cleanText;

    final words = cleanText.split(' ');
    if (words.length <= 5) return cleanText;
    return '${words.take(5).join(' ')}...';
  }
}
