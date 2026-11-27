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
        return 'Google Gemini (2.5 / 2.0 Flash)';
      case AiProviderType.claude:
        return 'Anthropic Claude (3.5 Sonnet)';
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
        return 'gemini-2.5-flash';
      case AiProviderType.claude:
        return 'claude-3-5-sonnet-20241022';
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
    this.temperature = 0.7,
    this.maxTokens = 2048,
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
