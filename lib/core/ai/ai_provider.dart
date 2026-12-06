import 'package:hitech/models/chat_message.dart';

/// Metadata describing which model or mode produced a streamed reply.
class ChatReplyMeta {
  final String modelName;
  final String? provider;
  final bool isLiveSearch;
  final bool isOffline;

  const ChatReplyMeta({
    required this.modelName,
    this.provider,
    this.isLiveSearch = false,
    this.isOffline = false,
  });

  factory ChatReplyMeta.fromJson(Map<String, dynamic> json) {
    return ChatReplyMeta(
      modelName: (json['model'] ?? json['modelName'] ?? '').toString().trim(),
      provider: json['provider']?.toString().trim(),
      isLiveSearch: json['live_search'] == true || json['isLiveSearch'] == true,
      isOffline: json['offline'] == true || json['isOffline'] == true,
    );
  }
}

/// Optional capability for generating 3 contextual follow-up chips via `TITLE_MODEL`.
abstract interface class FollowUpGenerator {
  Future<List<String>> generateFollowUps(
    List<ChatMessage> history, {
    String? languageCode,
  });
}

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
    void Function(ChatReplyMeta)? onMeta,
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
