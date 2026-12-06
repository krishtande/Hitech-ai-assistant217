import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:hitech/core/ai/ai_provider.dart';
import 'package:hitech/core/ai/models/ai_model_constants.dart';
import 'package:hitech/core/ai/prompts/followup_helper.dart';
import 'package:hitech/core/ai/prompts/system_prompt.dart';
import 'package:hitech/core/utils/log_redactor.dart';
import 'package:hitech/features/documents/state/document_library_controller.dart';
import 'package:hitech/models/chat_message.dart';

/// Real Google Gemini streaming provider using shared model & generation constants.
class GeminiAiProvider implements AiProvider, FollowUpGenerator {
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
    bool creativeMode = false,
    void Function(List<ChatSource>)? onSources,
    void Function(ChatReplyMeta)? onMeta,
  }) async* {
    if (apiKey.isEmpty) {
      throw const AiProviderException(
        'Invalid API key (Google Gemini): API key is missing.',
      );
    }

    final prepared = AiSystemPrompt.prepareConversationHistory(history);
    final contents = <Map<String, dynamic>>[];
    for (final msg in prepared.recent) {
      final role = msg.isUser ? 'user' : 'model';
      contents.add({
        'role': role,
        'parts': [{'text': msg.text}],
      });
    }

    final systemText = AiSystemPrompt.build(
      persona: persona,
      earlierSummary: prepared.summary,
      creativeMode: creativeMode,
    );

    final requestBody = {
      'contents': contents,
      'systemInstruction': {
        'parts': [
          {'text': systemText}
        ]
      },
      'generationConfig': {
        'temperature': AiSystemPrompt.resolveTemperature(creativeMode: creativeMode),
        'maxOutputTokens': AiModelConstants.maxOutputTokens,
      },
    };

    final candidateModels = <String>{
      if (model.isNotEmpty && !model.contains('1.5')) model,
      ..._fallbackModels,
    }.toList();

    http.StreamedResponse? response;
    String? selectedModel;
    AiProviderException? lastError;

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
        throw AiSystemPrompt.classifyError(e, providerName: 'Google Gemini');
      }

      if (candidateResponse.statusCode == 200) {
        response = candidateResponse;
        selectedModel = activeModel;
        break;
      }

      final errBody = await candidateResponse.stream.bytesToString();
      var detail = 'Gemini API Error (${candidateResponse.statusCode})';
      try {
        final errJson = jsonDecode(errBody) as Map<String, dynamic>;
        final errObj = errJson['error'];
        if (errObj is Map && errObj['message'] != null) {
          detail = errObj['message'] as String;
        }
      } catch (_) {
        if (errBody.trim().isNotEmpty) {
          detail = errBody.trim();
        }
      }

      lastError = AiSystemPrompt.classifyError(
        detail,
        providerName: 'Google Gemini',
        statusCode: candidateResponse.statusCode,
        responseBody: detail,
      );

      final isModelMissing = candidateResponse.statusCode == 404 ||
          detail.toLowerCase().contains('is not found') ||
          detail.toLowerCase().contains('not supported for generatecontent');
      if (!isModelMissing) {
        throw lastError;
      }
    }

    if (response == null) {
      throw lastError ?? const AiProviderException('Google Gemini request failed.');
    }

    onMeta?.call(
      ChatReplyMeta(
        modelName: selectedModel ?? AiModelConstants.geminiChatModel,
        provider: 'gemini',
        isLiveSearch: false,
        isOffline: false,
      ),
    );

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
    final cleanInput = (docName != null ? '$docName: $extractedQuery' : extractedQuery)
        .replaceAll('\n', ' ')
        .trim();

    if (apiKey.trim().isNotEmpty && cleanInput.isNotEmpty) {
      final candidateModels = <String>{
        AiModelConstants.geminiTitleModel,
        if (model.isNotEmpty) model,
        ..._fallbackModels,
      }.toList();

      final prompt =
          'Generate a crisp, concise 3 to 5 word title for this user message. '
          'Return ONLY the plain title with no quotes, punctuation, or explanation: '
          '${cleanInput.length > 250 ? cleanInput.substring(0, 250) : cleanInput}';

      for (final activeModel in candidateModels) {
        try {
          final url = Uri.parse(
            'https://generativelanguage.googleapis.com/v1beta/models/$activeModel:generateContent',
          );
          final resp = await _client
              .post(
                url,
                headers: {
                  'Content-Type': 'application/json',
                  'x-goog-api-key': apiKey,
                },
                body: jsonEncode({
                  'contents': [
                    {
                      'role': 'user',
                      'parts': [
                        {'text': prompt}
                      ],
                    }
                  ],
                  'generationConfig': {
                    'temperature': 0.2,
                    'maxOutputTokens': 30,
                  },
                }),
              )
              .timeout(const Duration(seconds: 10));

          if (resp.statusCode == 200) {
            final data = jsonDecode(resp.body) as Map<String, dynamic>;
            final candidates = data['candidates'] as List?;
            final text = candidates != null && candidates.isNotEmpty
                ? ((candidates[0]['content']?['parts'] as List?)?.first?['text'] as String?)
                : null;
            final title = text?.trim().replaceAll(RegExp(r'^[\"\x27]+|[\"\x27]+$'), '').trim();
            if (title != null && title.length >= 2 && title.length <= 60) {
              return title;
            }
          } else if (resp.statusCode != 404) {
            break;
          }
        } catch (e) {
          debugPrint('[GeminiProvider] Title generation failed on $activeModel: ${redactSecrets('$e')}');
          break;
        }
      }
    }

    if (cleanInput.length <= 32) return cleanInput;
    final words = cleanInput.split(RegExp(r'\s+'));
    if (words.length <= 5) return cleanInput;
    return '${words.take(5).join(' ')}...';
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

    if (apiKey.trim().isNotEmpty) {
      final candidateModels = <String>{
        AiModelConstants.geminiTitleModel,
        if (model.isNotEmpty) model,
        ..._fallbackModels,
      }.toList();

      for (final activeModel in candidateModels) {
        try {
          final url = Uri.parse(
            'https://generativelanguage.googleapis.com/v1beta/models/$activeModel:generateContent',
          );
          final resp = await _client
              .post(
                url,
                headers: {
                  'Content-Type': 'application/json',
                  'x-goog-api-key': apiKey,
                },
                body: jsonEncode({
                  'contents': [
                    {
                      'role': 'user',
                      'parts': [
                        {'text': promptSpec.prompt}
                      ],
                    }
                  ],
                  'generationConfig': {
                    'temperature': 0.4,
                    'maxOutputTokens': 180,
                    'responseMimeType': 'application/json',
                  },
                }),
              )
              .timeout(const Duration(seconds: 10));

          if (resp.statusCode == 200) {
            final data = jsonDecode(resp.body) as Map<String, dynamic>;
            final candidates = data['candidates'] as List?;
            final text = candidates != null && candidates.isNotEmpty
                ? ((candidates[0]['content']?['parts'] as List?)?.first?['text']
                    as String?)
                : null;
            final parsed = FollowUpHelper.parseSuggestions(text ?? '');
            if (parsed.isNotEmpty) {
              return FollowUpHelper.ensureThree(parsed, promptSpec.detectedLang);
            }
          } else if (resp.statusCode != 404) {
            break;
          }
        } catch (e) {
          debugPrint('[GeminiProvider] Follow-up generation failed on $activeModel: ${redactSecrets('$e')}');
          break;
        }
      }
    }

    return FollowUpHelper.fallbackForLanguage(promptSpec.detectedLang);
  }
}
