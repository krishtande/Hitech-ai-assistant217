import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:hitech/core/ai/ai_provider.dart';
import 'package:hitech/core/ai/mock_ai_provider.dart';
import 'package:hitech/core/ai/models/ai_provider_config.dart';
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
/// OpenAI, Ollama) and guarantees zero unhandled crashes by automatically
/// falling back to [MockAiProvider] if credentials are not configured or on network drops.
class CompositeAiProviderManager implements AiProvider {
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

  // ---------------------------------------------------------------------------
  // Stream Reply with Automatic Sovereign Fallback
  // ---------------------------------------------------------------------------

  @override
  Stream<String> streamReply(
    List<ChatMessage> history, {
    String? persona,
  }) async* {
    AiProviderConfig config;
    try {
      config = await _keyVault.resolveCurrentConfig();
    } catch (_) {
      config = const AiProviderConfig(type: AiProviderType.mock, modelName: 'mock');
    }

    // Determine target provider
    AiProvider? activeProvider;
    switch (config.type) {
      case AiProviderType.gemini:
        if (config.apiKey != null && config.apiKey!.isNotEmpty) {
          activeProvider = GeminiAiProvider(
            apiKey: config.apiKey!,
            model: config.modelName,
            client: _client,
          );
        }
        break;
      case AiProviderType.claude:
        if (config.apiKey != null && config.apiKey!.isNotEmpty) {
          activeProvider = ClaudeAiProvider(
            apiKey: config.apiKey!,
            model: config.modelName,
            client: _client,
          );
        }
        break;
      case AiProviderType.openai:
        if (config.apiKey != null && config.apiKey!.isNotEmpty) {
          activeProvider = OpenAiProvider(
            apiKey: config.apiKey!,
            model: config.modelName,
            client: _client,
          );
        }
        break;
      case AiProviderType.ollama:
        activeProvider = OllamaAiProvider(
          endpoint: config.endpointUrl.isNotEmpty ? config.endpointUrl : 'http://localhost:11434',
          model: config.modelName,
          client: _client,
        );
        break;
      case AiProviderType.mock:
        activeProvider = _mockProvider;
        break;
    }

    // Fall back to Mock if active provider is unconfigured or null
    if (activeProvider == null) {
      debugPrint('[CompositeAi] No API key found for ${config.type.name}. Routing to MockAiProvider fallback.');
      yield* _mockProvider.streamReply(history, persona: persona);
      return;
    }

    // Attempt streaming with try-catch fallback
    bool yieldedAny = false;
    try {
      await for (final chunk in activeProvider.streamReply(history, persona: persona)) {
        yieldedAny = true;
        yield chunk;
      }
    } catch (e) {
      debugPrint('[CompositeAi] Error streaming from ${config.type.name}: ${redactSecrets('$e')}');
      if (!yieldedAny) {
        // Provide notice and seamlessly stream from mock engine
        yield '> [!NOTE]\n> *Live provider (${config.type.displayName}) unavailable. Falling back to local sovereign mock engine.*\n\n';
        yield* _mockProvider.streamReply(history, persona: persona);
      } else {
        yield '\n\n*(Stream interrupted: $e)*';
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Title Generation
  // ---------------------------------------------------------------------------

  @override
  Future<String> generateTitle(List<ChatMessage> history) async {
    return _mockProvider.generateTitle(history);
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
          return (success: true, message: 'Mock Engine is ready and operational (offline).', latencyMs: 30);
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
