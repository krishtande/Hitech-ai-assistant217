/// Shared AI model IDs and generation defaults mirrored from `backend/config.py`.
///
/// Keeping one single source of truth in Dart prevents drift between
/// provider configs, fallback chains, and tests.
class AiModelConstants {
  AiModelConstants._();

  // Primary & auxiliary Gemini models (mirrored from backend/config.py)
  static const String geminiChatModel = 'gemini-3.8-flash';
  static const String geminiTitleModel = 'gemini-3.5-flash-lite';
  static const String geminiSearchModel = 'gemini-2.5-flash-lite';
  static const List<String> geminiChatModelFallbacks = [
    'gemini-3.6-flash',
    'gemini-3.5-flash-lite',
    'gemini-2.5-flash-lite',
  ];

  static const double geminiTemperature = 0.4;
  static const int geminiMaxOutputTokens = 4096;

  // Current Claude model ID verified from Anthropic docs (platform.claude.com/docs/en/models/overview)
  static const String claudeDefaultModel = 'claude-sonnet-5-5';
}
