import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/core/ai/ai_provider.dart';
import 'package:hitech/core/ai/prompts/followup_helper.dart';
import 'package:hitech/core/ai/prompts/system_prompt.dart';
import 'package:hitech/core/config/app_backend_config.dart';
import 'package:hitech/core/utils/external_link_opener.dart';
import 'package:hitech/core/utils/log_redactor.dart';
import 'package:hitech/features/documents/state/document_library_controller.dart';
import 'package:hitech/features/memory/services/memory_service.dart';
import 'package:hitech/models/chat_message.dart';

/// Real AI Provider that communicates with the local/remote HiTech FastAPI proxy.
///
/// Guarantees:
/// - Zero API keys stored on device or sent in network requests
/// - Automatic anonymous device registration and token lifecycle
/// - SSE streaming with real-time cancellation support (Stop button)
/// - Surfaces real stream errors (rate limit, invalid key, network) for Retry
/// - Delegates to [fallbackProvider] only when URL is empty or explicit offline/demo mode is active
class ProxyAiProvider implements AiProvider, FollowUpGenerator {
  final String baseUrl;
  final MemoryService? memoryService;
  final AiProvider? fallbackProvider;
  final bool Function()? useMemoriesChecker;
  final bool Function()? dailyCapChecker;
  final bool Function()? allowCloudForDocumentsChecker;
  final VoidCallback? onMessageSent;
  final bool forceFallback;
  final http.Client _client;

  static const String _kKeyDeviceToken = 'hitech_proxy_device_token';
  static const String _kKeyDeviceId = 'hitech_proxy_device_id';
  static DateTime? _lastBackendOfflineTime;
  static String? _lastOfflineBaseUrl;

  ProxyAiProvider({
    this.baseUrl = 'http://localhost:8000',
    this.memoryService,
    this.fallbackProvider,
    this.useMemoriesChecker,
    this.dailyCapChecker,
    this.allowCloudForDocumentsChecker,
    this.onMessageSent,
    this.forceFallback = false,
    http.Client? client,
  }) : _client = client ?? http.Client();

  String get _cleanBaseUrl {
    final trimmed = baseUrl.trim();
    if (trimmed.isEmpty) return '';
    return AppBackendConfig.normalizeAndValidateUrl(trimmed) ?? '';
  }

  // ---------------------------------------------------------------------------
  // Device Token Lifecycle
  // ---------------------------------------------------------------------------

  Future<String> _getOrRegisterToken({bool forceRefresh = false}) async {
    final prefs = await SharedPreferences.getInstance();
    if (forceRefresh) {
      await prefs.remove(_kKeyDeviceToken);
    } else {
      final cachedToken = prefs.getString(_kKeyDeviceToken);
      if (cachedToken != null && cachedToken.isNotEmpty) {
        return cachedToken;
      }
    }

    if (!forceRefresh &&
        _lastBackendOfflineTime != null &&
        _lastOfflineBaseUrl == _cleanBaseUrl &&
        DateTime.now().difference(_lastBackendOfflineTime!) < const Duration(seconds: 4)) {
      throw const AiProviderException(
        'Network connection unavailable (sovereign offline mode). Check connection and retry.',
      );
    }

    final cachedDeviceId = prefs.getString(_kKeyDeviceId);
    final registerUrl = Uri.parse('$_cleanBaseUrl/v1/auth/register');

    final isLocal = _cleanBaseUrl.contains('localhost') || _cleanBaseUrl.contains('127.0.0.1');
    final timeoutDuration = isLocal ? const Duration(milliseconds: 1500) : const Duration(seconds: 6);

    try {
      final response = await _client.post(
        registerUrl,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'device_id': cachedDeviceId}),
      ).timeout(timeoutDuration);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final token = data['token'] as String;
        final deviceId = data['device_id'] as String;

        await prefs.setString(_kKeyDeviceToken, token);
        await prefs.setString(_kKeyDeviceId, deviceId);
        _lastBackendOfflineTime = null;
        _lastOfflineBaseUrl = null;
        return token;
      } else if (response.statusCode == 502 ||
          response.statusCode == 503 ||
          response.statusCode == 504) {
        _lastBackendOfflineTime = DateTime.now();
        _lastOfflineBaseUrl = _cleanBaseUrl;
        throw AiProviderException(
          'Server is waking up (HTTP ${response.statusCode}) — cold starts can take 30–60s. Please wait a moment and retry.',
        );
      } else {
        _lastBackendOfflineTime = DateTime.now();
        _lastOfflineBaseUrl = _cleanBaseUrl;
        throw AiProviderException(
          'Backend authentication failed (HTTP ${response.statusCode}). Please retry.',
        );
      }
    } on http.ClientException catch (e) {
      _lastBackendOfflineTime = DateTime.now();
      _lastOfflineBaseUrl = _cleanBaseUrl;
      throw AiProviderException(
        'Network connection unavailable (sovereign offline mode): ${redactSecrets(e.message)}',
        cause: e,
      );
    } on TimeoutException catch (e) {
      _lastBackendOfflineTime = DateTime.now();
      _lastOfflineBaseUrl = _cleanBaseUrl;
      throw AiProviderException(
        isLocal
            ? 'Network timeout reaching backend server. Please retry.'
            : 'Server is waking up — cold starts can take 30–60s. Please wait a moment and retry.',
        cause: e,
      );
    } catch (e) {
      _lastBackendOfflineTime = DateTime.now();
      _lastOfflineBaseUrl = _cleanBaseUrl;
      if (e is AiProviderException) rethrow;
      final str = e.toString();
      if (str.contains('Failed to fetch') ||
          str.contains('ClientException') ||
          str.contains('Connection refused') ||
          str.contains('SocketException') ||
          str.contains('Failed host lookup')) {
        throw AiProviderException(
          'Network connection unavailable. Operating in sovereign offline mode.',
          cause: e,
        );
      }
      throw AiProviderException('Authentication failure: ${redactSecrets(str)}', cause: e);
    }
  }

  // ---------------------------------------------------------------------------
  // Streaming SSE Reply
  // ---------------------------------------------------------------------------

  @override
  Stream<String> streamReply(
    List<ChatMessage> history, {
    String? persona,
    bool creativeMode = false,
    void Function(List<ChatSource>)? onSources,
    void Function(ChatReplyMeta)? onMeta,
  }) {
    late StreamController<String> controller;
    bool isCancelled = false;

    controller = StreamController<String>(
      onCancel: () {
        isCancelled = true;
      },
    );

    Future<void>(() async {
      // 1. Quota guard check
      if (dailyCapChecker != null && !dailyCapChecker!()) {
        controller.addError(
          const AiProviderException('Daily message cap reached. You can adjust this limit in Settings.'),
        );
        await controller.close();
        return;
      }

      // 2. Memory context retrieval
      final memories = <String>[];
      final allowMemories = useMemoriesChecker == null || useMemoriesChecker!();
      if (allowMemories && memoryService != null) {
        try {
          final lastUser = history.where((m) => m.isUser).lastOrNull?.text ?? '';
          if (lastUser.isNotEmpty) {
            final relevant = await memoryService!.getRelevant(lastUser);
            memories.addAll(relevant.take(3).map((m) => m.text));
          }
        } catch (_) {}
      }

      // 3. Privacy guard: keep grounded document queries off cloud unless opted in
      final lastUserText = history.where((m) => m.isUser).lastOrNull?.text ?? '';
      final blockDocCloud = DocumentLibraryController.isGroundedPrompt(lastUserText) &&
          !(allowCloudForDocumentsChecker?.call() ?? false);

      // 4. Explicit offline fallback when backend is unconfigured, offlineDemo, or doc cloud disabled
      if (blockDocCloud || forceFallback || _cleanBaseUrl.isEmpty) {
        if (fallbackProvider != null && !isCancelled) {
          await _delegateToFallback(
            controller,
            history,
            persona,
            creativeMode,
            onSources,
            onMeta,
            isCancelled,
          );
          return;
        }
        if (!isCancelled) {
          controller.addError(
            const AiProviderException(
              'Backend URL not configured. Operating in Offline/Demo mode.',
            ),
          );
          await controller.close();
        }
        return;
      }

      // 4. Acquire signed token (surface network/auth error on live backend instead of silently switching)
      String token;
      try {
        token = await _getOrRegisterToken();
      } catch (e) {
        if (!isCancelled) {
          controller.addError(
            e is AiProviderException
                ? e
                : AiSystemPrompt.classifyError(e, providerName: 'HiTech Backend'),
          );
          await controller.close();
        }
        return;
      }

      if (isCancelled) {
        await controller.close();
        return;
      }

      // Send up to backend schema limit (100 msgs); backend summarizes turns older than 30.
      final outboundHistory = history.length > 100
          ? history.sublist(history.length - 100)
          : history;

      final streamUrl = Uri.parse('$_cleanBaseUrl/v1/chat/stream');
      final payload = {
        'history': outboundHistory
            .map((m) => {
                  'id': m.id,
                  'role': m.isUser ? 'user' : 'assistant',
                  'text': m.text,
                  'created_at': m.createdAt.toIso8601String(),
                })
            .toList(),
        if (persona != null) 'persona': persona,
        'memories': memories,
        'mode': creativeMode ? 'creative' : 'factual',
      };

      http.Request buildRequest(String authToken) {
        return http.Request('POST', streamUrl)
          ..headers['Content-Type'] = 'application/json'
          ..headers['Authorization'] = 'Bearer $authToken'
          ..headers['Accept'] = 'text/event-stream'
          ..body = jsonEncode(payload);
      }

      try {
        var streamedResponse = await _client.send(buildRequest(token)).timeout(
          const Duration(seconds: 45),
        );

        if (isCancelled) {
          await controller.close();
          return;
        }

        // Automatically refresh device JWT once if 401
        if (streamedResponse.statusCode == 401) {
          token = await _getOrRegisterToken(forceRefresh: true);
          if (isCancelled) {
            await controller.close();
            return;
          }
          streamedResponse = await _client.send(buildRequest(token)).timeout(
            const Duration(seconds: 45),
          );
        }

        if (streamedResponse.statusCode == 401) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.remove(_kKeyDeviceToken);
          throw const AiProviderException('Authentication expired or invalid key. Please retry.');
        } else if (streamedResponse.statusCode == 429) {
          throw const AiProviderException(
            'Rate limit reached (429): HiTech is resting, try again in a minute',
          );
        } else if (streamedResponse.statusCode == 502 ||
            streamedResponse.statusCode == 503 ||
            streamedResponse.statusCode == 504) {
          throw AiProviderException(
            'Server is waking up (HTTP ${streamedResponse.statusCode}) — cold starts can take 30–60s. Please wait a moment and retry.',
          );
        } else if (streamedResponse.statusCode >= 500) {
          final errBody = await streamedResponse.stream.bytesToString();
          throw AiProviderException(
            'Backend error (HTTP ${streamedResponse.statusCode}): ${redactSecrets(errBody)}',
          );
        } else if (streamedResponse.statusCode != 200) {
          final errBody = await streamedResponse.stream.bytesToString();
          throw AiSystemPrompt.classifyError(
            errBody,
            providerName: 'HiTech Backend',
            statusCode: streamedResponse.statusCode,
            responseBody: errBody,
          );
        }

        onMessageSent?.call();

        // 5. Parse Server-Sent Events stream — surface errors explicitly instead of switching engines
        final lines = streamedResponse.stream
            .transform(utf8.decoder)
            .transform(const LineSplitter());

        String currentEvent = 'message';

        await for (final line in lines) {
          if (isCancelled) break;
          final trimmed = line.trim();
          if (trimmed.isEmpty) {
            currentEvent = 'message';
            continue;
          }

          if (trimmed.startsWith('event: ')) {
            currentEvent = trimmed.substring(7).trim();
            continue;
          }

          if (trimmed.startsWith('data: ')) {
            final dataStr = trimmed.substring(6).trim();

            if (dataStr == '[DONE]') {
              break;
            }

            if (currentEvent == 'meta') {
              try {
                final decoded = jsonDecode(dataStr);
                if (decoded is Map) {
                  final parsedMeta =
                      ChatReplyMeta.fromJson(Map<String, dynamic>.from(decoded));
                  if (parsedMeta.modelName.isNotEmpty ||
                      parsedMeta.isLiveSearch ||
                      parsedMeta.isOffline) {
                    onMeta?.call(parsedMeta);
                  }
                }
              } catch (e) {
                debugPrint('[ProxyAiProvider] SSE meta parse error: ${redactSecrets('$e')}');
              }
              continue;
            }

            if (currentEvent == 'sources') {
              try {
                final decoded = jsonDecode(dataStr);
                if (decoded is List) {
                  final parsedSources = decoded
                      .whereType<Map>()
                      .map((item) => ChatSource.fromJson(Map<String, dynamic>.from(item)))
                      .where((src) => isSafeHttpUrl(src.url))
                      .toList(growable: false);
                  if (parsedSources.isNotEmpty) {
                    onSources?.call(parsedSources);
                  }
                }
              } catch (e) {
                debugPrint('[ProxyAiProvider] SSE sources parse error: ${redactSecrets('$e')}');
              }
              continue;
            }

            if (currentEvent == 'error') {
              try {
                final errJson = jsonDecode(dataStr) as Map<String, dynamic>;
                final msg = redactSecrets(
                  (errJson['message'] ?? 'Stream failed on backend server').toString(),
                );
                controller.addError(AiProviderException(msg));
              } catch (_) {
                controller.addError(AiProviderException(redactSecrets(dataStr)));
              }
              break;
            }

            try {
              final json = jsonDecode(dataStr) as Map<String, dynamic>;
              final tokenChunk = json['token'] as String?;
              if (tokenChunk != null && tokenChunk.isNotEmpty) {
                controller.add(tokenChunk);
              }
            } catch (e) {
              debugPrint('[ProxyAiProvider] SSE chunk parse error: ${redactSecrets('$e')}');
            }
          }
        }

        if (!isCancelled) {
          await controller.close();
        }
      } on http.ClientException catch (e) {
        if (!isCancelled) {
          controller.addError(
            AiProviderException(
              'Network connection lost to AI proxy: ${redactSecrets(e.message)}',
              cause: e,
            ),
          );
          await controller.close();
        }
      } on TimeoutException {
        if (!isCancelled) {
          controller.addError(
            const AiProviderException('Network timeout waiting for stream response. Please retry.'),
          );
          await controller.close();
        }
      } catch (e) {
        if (!isCancelled) {
          if (e is AiProviderException) {
            controller.addError(e);
          } else {
            final str = e.toString();
            if (str.contains('Failed to fetch') ||
                str.contains('ClientException') ||
                str.contains('Connection refused') ||
                str.contains('SocketException') ||
                str.contains('Failed host lookup')) {
              controller.addError(
                AiProviderException(
                  'Network connection unavailable (sovereign offline mode): ${redactSecrets(str)}',
                  cause: e,
                ),
              );
            } else {
              controller.addError(
                AiProviderException('AI Proxy generation failed: ${redactSecrets(str)}', cause: e),
              );
            }
          }
          await controller.close();
        }
      }
    });

    return controller.stream;
  }

  Future<void> _delegateToFallback(
    StreamController<String> controller,
    List<ChatMessage> history,
    String? persona,
    bool creativeMode,
    void Function(List<ChatSource>)? onSources,
    void Function(ChatReplyMeta)? onMeta,
    bool isCancelled,
  ) async {
    if (fallbackProvider == null) {
      await controller.close();
      return;
    }
    try {
      final fallbackStream = fallbackProvider!.streamReply(
        history,
        persona: persona,
        creativeMode: creativeMode,
        onSources: onSources,
        onMeta: onMeta,
      );
      await for (final chunk in fallbackStream) {
        if (isCancelled) break;
        controller.add(chunk);
      }
    } catch (e) {
      if (!isCancelled) controller.addError(e);
    } finally {
      await controller.close();
    }
  }

  // ---------------------------------------------------------------------------
  // Title Generation (Backend /v1/title -> Real fallback LLM -> Local heuristic)
  // ---------------------------------------------------------------------------

  @override
  Future<String> generateTitle(List<ChatMessage> history) async {
    final firstUserText = history.where((m) => m.isUser).firstOrNull?.text ?? '';
    final blockDocCloud = DocumentLibraryController.isGroundedPrompt(firstUserText) &&
        !(allowCloudForDocumentsChecker?.call() ?? false);

    if (blockDocCloud || forceFallback || _cleanBaseUrl.isEmpty) {
      if (fallbackProvider != null) {
        try {
          return await fallbackProvider!.generateTitle(history);
        } catch (_) {}
      }
      return _localHeuristicTitle(history);
    }

    try {
      final token = await _getOrRegisterToken();
      final url = Uri.parse('$_cleanBaseUrl/v1/title');

      final payload = {
        'history': history
            .map((m) {
              // Never transmit full document body to /v1/title
              var text = m.text;
              if (DocumentLibraryController.isGroundedPrompt(text)) {
                final docName = DocumentLibraryController.extractDocumentNameFromPrompt(text);
                final q = DocumentLibraryController.extractUserQueryFromPrompt(text);
                text = docName != null ? '$docName: $q' : q;
              }
              return {
                'id': m.id,
                'role': m.isUser ? 'user' : 'assistant',
                'text': text,
              };
            })
            .toList(),
      };

      final response = await _client
          .post(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final title = data['title'] as String?;
        if (title != null && title.isNotEmpty) {
          return title.trim();
        }
      }
    } catch (e) {
      debugPrint('[ProxyAiProvider] Title generation fallback: ${redactSecrets('$e')}');
      if (fallbackProvider != null) {
        try {
          return await fallbackProvider!.generateTitle(history);
        } catch (_) {}
      }
    }

    return _localHeuristicTitle(history);
  }

  String _localHeuristicTitle(List<ChatMessage> history) {
    final firstUser = history.firstWhere((m) => m.isUser, orElse: () => history.first);
    final words = firstUser.text.trim().split(' ');
    return words.length <= 4 ? words.join(' ') : '${words.take(4).join(' ')}...';
  }

  @override
  Future<List<String>> generateFollowUps(
    List<ChatMessage> history, {
    String? languageCode,
  }) async {
    final lastUserText = history.where((m) => m.isUser).lastOrNull?.text ?? '';
    final blockDocCloud = DocumentLibraryController.isGroundedPrompt(lastUserText) &&
        !(allowCloudForDocumentsChecker?.call() ?? false);

    if (blockDocCloud || forceFallback || _cleanBaseUrl.isEmpty) {
      if (fallbackProvider case final FollowUpGenerator gen) {
        try {
          final res = await gen.generateFollowUps(history, languageCode: languageCode);
          if (res.isNotEmpty) return res;
        } catch (_) {}
      }
      final promptSpec = FollowUpHelper.buildPrompt(history, languageCode: languageCode);
      return FollowUpHelper.fallbackForLanguage(promptSpec.detectedLang);
    }

    try {
      final token = await _getOrRegisterToken();
      final url = Uri.parse('$_cleanBaseUrl/v1/followups');

      final outboundHistory = history.length > 6
          ? history.sublist(history.length - 6)
          : history;
      final payload = {
        'history': outboundHistory
            .map((m) {
              var text = FollowUpHelper.extractCompactUserText(m.text);
              if (text.length > 1000) text = text.substring(0, 1000);
              return {
                'id': m.id,
                'role': m.isUser ? 'user' : 'assistant',
                'text': text.isEmpty ? 'Follow up' : text,
              };
            })
            .toList(),
        if (languageCode != null && languageCode.trim().isNotEmpty)
          'language': languageCode.trim(),
      };

      final response = await _client
          .post(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final rawSuggestions = data['suggestions'] as List<dynamic>? ?? const [];
        final parsed = rawSuggestions
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .take(3)
            .toList(growable: false);
        if (parsed.isNotEmpty) {
          final lang = FollowUpHelper.detectLanguage(lastUserText, languageCode: languageCode);
          return FollowUpHelper.ensureThree(parsed, lang);
        }
      }
    } catch (e) {
      debugPrint('[ProxyAiProvider] Follow-ups fallback: ${redactSecrets('$e')}');
      if (fallbackProvider case final FollowUpGenerator gen) {
        try {
          final res = await gen.generateFollowUps(history, languageCode: languageCode);
          if (res.isNotEmpty) return res;
        } catch (_) {}
      }
    }

    final promptSpec = FollowUpHelper.buildPrompt(history, languageCode: languageCode);
    return FollowUpHelper.fallbackForLanguage(promptSpec.detectedLang);
  }
}
