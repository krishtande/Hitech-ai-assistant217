import 'package:flutter/foundation.dart';
import 'package:hitech/models/chat_message.dart';

/// Immutable state for the active chat session
@immutable
class ChatState {
  final String? activeConversationId;
  final List<ChatMessage> messages;
  final bool isThinking;   // Orb animation phase (before first token)
  final bool isStreaming;  // Word-by-word stream phase
  final bool isScrolledUp; // Whether to show "jump to bottom" button
  final String? error;     // Non-null when last generation failed
  final List<String> followUpSuggestions;

  const ChatState({
    this.activeConversationId,
    this.messages = const [],
    this.isThinking = false,
    this.isStreaming = false,
    this.isScrolledUp = false,
    this.error,
    this.followUpSuggestions = const [],
  });

  bool get isBusy => isThinking || isStreaming;
  bool get isEmpty => messages.isEmpty;

  ChatState copyWith({
    String? activeConversationId,
    List<ChatMessage>? messages,
    bool? isThinking,
    bool? isStreaming,
    bool? isScrolledUp,
    String? error,
    List<String>? followUpSuggestions,
    bool clearError = false,
    bool clearConversationId = false,
    bool clearFollowUps = false,
  }) {
    return ChatState(
      activeConversationId: clearConversationId
          ? null
          : activeConversationId ?? this.activeConversationId,
      messages: messages ?? this.messages,
      isThinking: isThinking ?? this.isThinking,
      isStreaming: isStreaming ?? this.isStreaming,
      isScrolledUp: isScrolledUp ?? this.isScrolledUp,
      error: clearError ? null : error ?? this.error,
      followUpSuggestions: clearFollowUps
          ? const []
          : followUpSuggestions ?? this.followUpSuggestions,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChatState &&
          runtimeType == other.runtimeType &&
          activeConversationId == other.activeConversationId &&
          listEquals(messages, other.messages) &&
          isThinking == other.isThinking &&
          isStreaming == other.isStreaming &&
          isScrolledUp == other.isScrolledUp &&
          error == other.error &&
          listEquals(followUpSuggestions, other.followUpSuggestions);

  @override
  int get hashCode => Object.hash(
        activeConversationId,
        messages,
        isThinking,
        isStreaming,
        isScrolledUp,
        error,
        Object.hashAll(followUpSuggestions),
      );
}
