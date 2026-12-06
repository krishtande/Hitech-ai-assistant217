import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:hitech/core/ai/ai_provider.dart';
import 'package:hitech/core/ai/mock_ai_provider.dart';
import 'package:hitech/core/ai/models/ai_provider_config.dart';
import 'package:hitech/core/ai/prompts/system_prompt.dart';
import 'package:hitech/core/ai/providers/claude_ai_provider.dart';
import 'package:hitech/core/ai/providers/gemini_ai_provider.dart';
import 'package:hitech/core/ai/providers/ollama_ai_provider.dart';
import 'package:hitech/core/ai/providers/openai_ai_provider.dart';
import 'package:hitech/core/ai/services/api_key_vault_service.dart';
import 'package:hitech/core/utils/log_redactor.dart';
import 'package:hitech/features/memory/services/memory_service.dart';
import 'package:hitech/models/chat_message.dart';

/// Central composite AI provider orchestrator.
///
/// Dispatches requests to the active configured provider (Gemini, Claude,
/// OpenAI, Ollama). Surfaces real stream errors (rate limit, invalid key, network)
/// for Retry instead of silently switching engines, and uses [MockAiProvider]
/// only when mock mode is selected or no credentials are configured.
class CompositeAiProviderManager implements AiProvider, FollowUpGenerator {
  final ApiKeyVaultService _keyVault;
  final MockAiProvider _mockProvider;
  final http.Client _client;

  CompositeAiProviderManager({
    required ApiKeyVaultService keyVault,
    MemoryService? memoryService,
    MockAiProvider? mockProvider,
    http.Client? client,
  })  : _keyVault = keyVault,
        _client = client ?? http.Client(),
        _mockProvider = mockProvider ?? MockAiProvider(memoryService: memoryService);

  MockAiProvider get mockProvider => _mockProvider;

  AiProvider? _buildLiveProvider(AiProviderConfig config) {
    switch (config.type) {
      case AiProviderType.gemini:
        if (config.apiKey != null && config.apiKey!.isNotEmpty) {
          return GeminiAiProvider(
            apiKey: config.apiKey!,
            model: config.modelName,
            client: _client,
          );
        }
        return null;
      case AiProviderType.claude:
        if (config.apiKey != null && config.apiKey!.isNotEmpty) {
          return ClaudeAiProvider(
            apiKey: config.apiKey!,
            model: config.modelName,
            client: _client,
          );
        }
        return null;
      case AiProviderType.openai:
        if (config.apiKey != null && config.apiKey!.isNotEmpty) {
          return OpenAiProvider(
            apiKey: config.apiKey!,
            model: config.modelName,
            client: _client,
          );
        }
        return null;
      case AiProviderType.ollama:
        return OllamaAiProvider(
          endpoint: config.endpointUrl.isNotEmpty
              ? config.endpointUrl
              : 'http://localhost:11434',
          model: config.modelName,
          client: _client,
        );
      case AiProviderType.mock:
        return null;
    }
  }

  // ---------------------------------------------------------------------------
  // Stream Reply
  // ---------------------------------------------------------------------------

  @override
  Stream<String> streamReply(
    List<ChatMessage> history, {
    String? persona,
    bool creativeMode = false,
    void Function(List<ChatSource>)? onSources,
    void Function(ChatReplyMeta)? onMeta,
  }) async* {
    AiProviderConfig config;
    try {
      config = await _keyVault.resolveCurrentConfig();
    } catch (_) {
      config = const AiProviderConfig(type: AiProviderType.mock, modelName: 'mock');
    }

    final activeProvider = _buildLiveProvider(config);

    // Explicit offline/mock fallback only when mock is chosen or no key is configured
    if (activeProvider == null) {
      debugPrint(
        '[CompositeAi] Using explicit offline fallback for ${config.type.name}.',
      );
      yield* _mockProvider.streamReply(
        history,
        persona: persona,
        creativeMode: creativeMode,
        onSources: onSources,
        onMeta: onMeta,
      );
      return;
    }

    // Stream directly from active live provider; propagate classified error reasons
    // instead of silently switching engines.
    try {
      await for (final chunk in activeProvider.streamReply(
        history,
        persona: persona,
        creativeMode: creativeMode,
        onSources: onSources,
        onMeta: onMeta,
      )) {
        yield chunk;
      }
    } on AiProviderException {
      rethrow;
    } catch (e) {
      debugPrint(
        '[CompositeAi] Error streaming from ${config.type.name}: ${redactSecrets('$e')}',
      );
      throw AiSystemPrompt.classifyError(
        e,
        providerName: config.type.displayName,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Title Generation (Real LLM primary, Mock last fallback only)
  // ---------------------------------------------------------------------------

  @override
  Future<String> generateTitle(List<ChatMessage> history) async {
    try {
      final config = await _keyVault.resolveCurrentConfig();
      final activeProvider = _buildLiveProvider(config);
      if (activeProvider != null) {
        final title = await activeProvider.generateTitle(history);
        if (title.trim().isNotEmpty) {
          return title.trim();
        }
      }
    } catch (e) {
      debugPrint(
        '[CompositeAi] Real LLM title generation failed, using mock fallback: ${redactSecrets('$e')}',
      );
    }
    return _mockProvider.generateTitle(history);
  }

  @override
  Future<List<String>> generateFollowUps(
    List<ChatMessage> history, {
    String? languageCode,
  }) async {
    try {
      final config = await _keyVault.resolveCurrentConfig();
      final activeProvider = _buildLiveProvider(config);
      if (activeProvider case final FollowUpGenerator gen) {
        final items = await gen.generateFollowUps(history, languageCode: languageCode);
        if (items.isNotEmpty) return items;
      }
    } catch (_) {}
    return _mockProvider.generateFollowUps(history, languageCode: languageCode);
  }

  // ---------------------------------------------------------------------------
  // Ping Connection Probe
  // ---------------------------------------------------------------------------

  /// Probes API connectivity for the selected provider with a lightweight prompt.
  Future<({bool success, String message, int latencyMs})> testConnection(
    AiProviderType type, {
    String? customKey,
    String? customEndpoint,
    String? customModel,
  }) async {
    final stopwatch = Stopwatch()..start();
    final testHistory = [
      ChatMessage(
        id: 'test-ping',
        role: MessageRole.user,
        text: 'Ping. Respond with single word "Active".',
        createdAt: DateTime.now(),
        status: MessageStatus.done,
      )
    ];

    try {
      AiProvider provider;
      switch (type) {
        case AiProviderType.gemini:
          final key = customKey ?? await _keyVault.getApiKey(type);
          if (key == null || key.isEmpty) {
            return (success: false, message: 'Gemini API Key is missing', latencyMs: 0);
          }
          provider = GeminiAiProvider(
            apiKey: key,
            model: customModel ?? type.defaultModel,
            client: _client,
          );
          break;

        case AiProviderType.claude:
          final key = customKey ?? await _keyVault.getApiKey(type);
          if (key == null || key.isEmpty) {
            return (success: false, message: 'Claude API Key is missing', latencyMs: 0);
          }
          provider = ClaudeAiProvider(
            apiKey: key,
            model: customModel ?? type.defaultModel,
            client: _client,
          );
          break;

        case AiProviderType.openai:
          final key = customKey ?? await _keyVault.getApiKey(type);
          if (key == null || key.isEmpty) {
            return (success: false, message: 'OpenAI API Key is missing', latencyMs: 0);
          }
          provider = OpenAiProvider(
            apiKey: key,
            model: customModel ?? type.defaultModel,
            client: _client,
          );
          break;

        case AiProviderType.ollama:
          final endpoint = customEndpoint ?? await _keyVault.getOllamaEndpoint();
          provider = OllamaAiProvider(
            endpoint: endpoint,
            model: customModel ?? type.defaultModel,
            client: _client,
          );
          break;

        case AiProviderType.mock:
          await Future.delayed(const Duration(milliseconds: 30));
          return (
            success: true,
            message: 'Mock Engine is ready and operational (offline fallback).',
            latencyMs: 30
          );
      }

      // Stream first token to verify auth and network handshake
      final stream = provider.streamReply(testHistory);
      final firstToken = await stream.first.timeout(
        const Duration(seconds: 12),
        onTimeout: () => throw TimeoutException('Connection probe timed out after 12s'),
      );

      stopwatch.stop();
      return (
        success: true,
        message: 'Handshake verified. Response: "${firstToken.trim()}"',
        latencyMs: stopwatch.elapsedMilliseconds,
      );
    } catch (e) {
      stopwatch.stop();
      return (
        success: false,
        message: e.toString().replaceAll('AiProviderException: ', ''),
        latencyMs: stopwatch.elapsedMilliseconds,
      );
    }
  }
}
