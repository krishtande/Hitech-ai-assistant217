import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/core/ai/ai_provider.dart';
import 'package:hitech/core/config/app_backend_config.dart';
import 'package:hitech/core/utils/log_redactor.dart';
import 'package:hitech/features/memory/services/memory_service.dart';
import 'package:hitech/models/chat_message.dart';

/// Real AI Provider that communicates with the local/remote HiTech FastAPI proxy.
/// 
/// Guarantees:
/// - Zero API keys stored on device or sent in network requests
/// - Automatic anonymous device registration and token lifecycle
/// - SSE streaming with real-time cancellation support (Stop button)
/// - Memory injection respect (controlled via user settings)
/// - Friendly executive error mapping for offline, 429 backoff, and 5xx conditions
class ProxyAiProvider implements AiProvider {
  final String baseUrl;
  final MemoryService? memoryService;
  final AiProvider? fallbackProvider;
  final bool Function()? useMemoriesChecker;
  final bool Function()? dailyCapChecker;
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

    // Fast-fail briefly if same backend was recently unreachable (4 seconds cooldown)
    if (!forceRefresh &&
        _lastBackendOfflineTime != null &&
        _lastOfflineBaseUrl == _cleanBaseUrl &&
        DateTime.now().difference(_lastBackendOfflineTime!) < const Duration(seconds: 4)) {
      throw const AiProviderException('Operating in sovereign offline mode.');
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
      } else {
        _lastBackendOfflineTime = DateTime.now();
        _lastOfflineBaseUrl = _cleanBaseUrl;
        throw AiProviderException('Device registration failed (HTTP ${response.statusCode})');
      }
    } on http.ClientException catch (e) {
      _lastBackendOfflineTime = DateTime.now();
      _lastOfflineBaseUrl = _cleanBaseUrl;
      throw AiProviderException('Network connection unavailable. Operating in sovereign offline mode.', cause: e);
    } on TimeoutException catch (e) {
      _lastBackendOfflineTime = DateTime.now();
      _lastOfflineBaseUrl = _cleanBaseUrl;
      throw AiProviderException('Device registration timed out.', cause: e);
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
        throw AiProviderException('Network connection unavailable. Operating in sovereign offline mode.', cause: e);
      }
      throw AiProviderException('Authentication failure: $e', cause: e);
    }
  }

  // ---------------------------------------------------------------------------
  // Streaming SSE Reply
  // ---------------------------------------------------------------------------

  @override
  Stream<String> streamReply(
    List<ChatMessage> history, {
    String? persona,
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

      // 3. Fast-fallback when backend is unconfigured or marked Offline/Demo
      if (forceFallback || _cleanBaseUrl.isEmpty) {
        if (fallbackProvider != null && !isCancelled) {
          await _delegateToFallback(controller, history, persona, isCancelled);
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

      // 4. Acquire signed token
      String token;
      try {
        token = await _getOrRegisterToken();
      } catch (e) {
        if (fallbackProvider != null && !isCancelled) {
          debugPrint('[ProxyAiProvider] Backend unavailable, seamlessly falling back to sovereign AI engine: ${redactSecrets('$e')}');
          await _delegateToFallback(controller, history, persona, isCancelled);
          return;
        }
        if (!isCancelled) controller.addError(e);
        await controller.close();
        return;
      }

      if (isCancelled) {
        await controller.close();
        return;
      }

      // 4. Construct request payload
      final streamUrl = Uri.parse('$_cleanBaseUrl/v1/chat/stream');
      final payload = {
        'history': history.map((m) => {
          'id': m.id,
          'role': m.isUser ? 'user' : 'assistant',
          'text': m.text,
          'created_at': m.createdAt.toIso8601String(),
        }).toList(),
        if (persona != null) 'persona': persona,
        'memories': memories,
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

        // Automatically refresh token once if 401 (e.g. backend restarted with new JWT secret)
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

        // Handle HTTP Status Codes with friendly messages
        if (streamedResponse.statusCode == 401) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.remove(_kKeyDeviceToken);
          throw const AiProviderException('Authentication refreshed. Please retry your message.');
        } else if (streamedResponse.statusCode == 429) {
          throw const AiProviderException('HiTech is resting, try again in a minute');
        } else if (streamedResponse.statusCode >= 500) {
          throw AiProviderException('AI service temporarily unavailable (HTTP ${streamedResponse.statusCode}).');
        } else if (streamedResponse.statusCode != 200) {
          final errBody = await streamedResponse.stream.bytesToString();
          throw AiProviderException('Proxy error (${streamedResponse.statusCode}): $errBody');
        }

        // On successful connection, increment daily message count
        onMessageSent?.call();

        // 5. Parse Server-Sent Events stream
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

            if (currentEvent == 'error') {
              if (fallbackProvider != null && !isCancelled) {
                debugPrint('[ProxyAiProvider] Backend emitted error event, delegating to fallback: ${redactSecrets(dataStr)}');
                await _delegateToFallback(controller, history, persona, isCancelled);
                return;
              }
              try {
                final errJson = jsonDecode(dataStr) as Map<String, dynamic>;
                final msg = redactSecrets((errJson['message'] ?? 'An error occurred during generation').toString());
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
        if (fallbackProvider != null && !isCancelled) {
          debugPrint('[ProxyAiProvider] Network client error, falling back: ${redactSecrets('$e')}');
          await _delegateToFallback(controller, history, persona, isCancelled);
          return;
        }
        if (!isCancelled) {
          controller.addError(
            AiProviderException('Connection to AI proxy lost: ${redactSecrets(e.message)}', cause: e),
          );
          await controller.close();
        }
      } on TimeoutException catch (e) {
        if (fallbackProvider != null && !isCancelled) {
          debugPrint('[ProxyAiProvider] Timeout, falling back: ${redactSecrets('$e')}');
          await _delegateToFallback(controller, history, persona, isCancelled);
          return;
        }
        if (!isCancelled) {
          controller.addError(
            const AiProviderException('Generation timed out. Please try again.'),
          );
          await controller.close();
        }
      } catch (e) {
        if (fallbackProvider != null && !isCancelled) {
          debugPrint('[ProxyAiProvider] Exception, falling back: ${redactSecrets('$e')}');
          await _delegateToFallback(controller, history, persona, isCancelled);
          return;
        }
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
                AiProviderException('Network connection unavailable. Operating in sovereign offline mode.', cause: e),
              );
            } else {
              controller.addError(AiProviderException('AI Proxy generation failed: $e', cause: e));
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
    bool isCancelled,
  ) async {
    if (fallbackProvider == null) {
      await controller.close();
      return;
    }
    try {
      final fallbackStream = fallbackProvider!.streamReply(history, persona: persona);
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
  // Title Generation
  // ---------------------------------------------------------------------------

  @override
  Future<String> generateTitle(List<ChatMessage> history) async {
    if (forceFallback || _cleanBaseUrl.isEmpty) {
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
        'history': history.map((m) => {
          'id': m.id,
          'role': m.isUser ? 'user' : 'assistant',
          'text': m.text,
        }).toList(),
      };

      final response = await _client.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(payload),
      ).timeout(const Duration(seconds: 10));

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
}
