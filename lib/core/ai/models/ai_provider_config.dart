import 'package:hitech/core/ai/models/ai_model_constants.dart';

/// Supported AI provider backends in HiTech
enum AiProviderType {
  mock,
  gemini,
  claude,
  openai,
  ollama;

  String get displayName {
    switch (this) {
      case AiProviderType.mock:
        return 'Mock Engine (Offline)';
      case AiProviderType.gemini:
        return 'Google Gemini (3.8 Flash)';
      case AiProviderType.claude:
        return 'Anthropic Claude (Sonnet 5.5)';
      case AiProviderType.openai:
        return 'OpenAI (GPT-4o)';
      case AiProviderType.ollama:
        return 'Local Ollama (Air-Gapped)';
    }
  }

  String get defaultModel {
    switch (this) {
      case AiProviderType.mock:
        return 'mock-executive-v1';
      case AiProviderType.gemini:
        return AiModelConstants.geminiChatModel;
      case AiProviderType.claude:
        return AiModelConstants.claudeDefaultModel;
      case AiProviderType.openai:
        return 'gpt-4o';
      case AiProviderType.ollama:
        return 'llama3';
    }
  }

  bool get requiresApiKey => this != AiProviderType.mock && this != AiProviderType.ollama;
}

/// Runtime configuration and connection metadata for an AI provider
class AiProviderConfig {
  final AiProviderType type;
  final String modelName;
  final String? apiKey;
  final String endpointUrl;
  final double temperature;
  final int maxTokens;

  const AiProviderConfig({
    required this.type,
    required this.modelName,
    this.apiKey,
    this.endpointUrl = '',
    this.temperature = AiModelConstants.geminiTemperature,
    this.maxTokens = AiModelConstants.geminiMaxOutputTokens,
  });

  AiProviderConfig copyWith({
    AiProviderType? type,
    String? modelName,
    String? apiKey,
    String? endpointUrl,
    double? temperature,
    int? maxTokens,
  }) {
    return AiProviderConfig(
      type: type ?? this.type,
      modelName: modelName ?? this.modelName,
      apiKey: apiKey ?? this.apiKey,
      endpointUrl: endpointUrl ?? this.endpointUrl,
      temperature: temperature ?? this.temperature,
      maxTokens: maxTokens ?? this.maxTokens,
    );
  }
}
