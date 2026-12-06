import 'package:hitech/models/chat_message.dart';

/// Abstract contract for all AI provider implementations.
///
/// To swap MockAiProvider for a real provider, change ONE line in:
///   lib/core/ai/ai_provider_provider.dart
///
/// This class must be implemented by any AI backend (Gemini, OpenAI, etc.)
abstract class AiProvider {
  /// Streams a reply token by token.
  ///
  /// Each emitted [String] is an incremental chunk (a word or partial word).
  /// The caller accumulates chunks to build the full response.
  ///
  /// Throws [AiProviderException] on error.
  Stream<String> streamReply(
    List<ChatMessage> history, {
    String? persona,
    bool creativeMode = false,
    void Function(List<ChatSource>)? onSources,
  });

  /// Generates a short, descriptive title for the conversation
  /// based on the first exchange.
  Future<String> generateTitle(List<ChatMessage> history);
}

/// Structured exception thrown by any [AiProvider] implementation
class AiProviderException implements Exception {
  final String message;
  final Object? cause;

  const AiProviderException(this.message, {this.cause});

  @override
  String toString() => 'AiProviderException: $message${cause != null ? " (cause: $cause)" : ""}';
}
