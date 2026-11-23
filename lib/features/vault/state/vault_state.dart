import 'package:hitech/models/chat_message.dart';
import 'package:hitech/models/conversation.dart';

class VaultState {
  final bool isUnlocked;
  final bool isPinConfigured;
  final bool canBiometrics;
  final bool isLoading;
  final bool isSettingUp; // True when first setting up PIN
  final int setupStep; // 1 = enter new PIN, 2 = confirm PIN
  final String? tempSetupPin;
  final String? errorMessage;
  final int autoLockTimeoutMinutes;
  final DateTime? lastActivity;
  final List<Conversation> conversations;
  final String? activeConversationId;
  final List<ChatMessage> messages;
  final bool isThinking;
  final bool isStreaming;

  const VaultState({
    this.isUnlocked = false,
    this.isPinConfigured = false,
    this.canBiometrics = false,
    this.isLoading = true,
    this.isSettingUp = false,
    this.setupStep = 1,
    this.tempSetupPin,
    this.errorMessage,
    this.autoLockTimeoutMinutes = 2,
    this.lastActivity,
    this.conversations = const [],
    this.activeConversationId,
    this.messages = const [],
    this.isThinking = false,
    this.isStreaming = false,
  });

  Conversation? get activeConversation {
    if (activeConversationId == null) return null;
    return conversations.where((c) => c.id == activeConversationId).firstOrNull;
  }

  VaultState copyWith({
    bool? isUnlocked,
    bool? isPinConfigured,
    bool? canBiometrics,
    bool? isLoading,
    bool? isSettingUp,
    int? setupStep,
    String? tempSetupPin,
    bool clearTempPin = false,
    String? errorMessage,
    bool clearError = false,
    int? autoLockTimeoutMinutes,
    DateTime? lastActivity,
    List<Conversation>? conversations,
    String? activeConversationId,
    bool clearActiveConversation = false,
    List<ChatMessage>? messages,
    bool? isThinking,
    bool? isStreaming,
  }) {
    return VaultState(
      isUnlocked: isUnlocked ?? this.isUnlocked,
      isPinConfigured: isPinConfigured ?? this.isPinConfigured,
      canBiometrics: canBiometrics ?? this.canBiometrics,
      isLoading: isLoading ?? this.isLoading,
      isSettingUp: isSettingUp ?? this.isSettingUp,
      setupStep: setupStep ?? this.setupStep,
      tempSetupPin: clearTempPin ? null : (tempSetupPin ?? this.tempSetupPin),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      autoLockTimeoutMinutes: autoLockTimeoutMinutes ?? this.autoLockTimeoutMinutes,
      lastActivity: lastActivity ?? this.lastActivity,
      conversations: conversations ?? this.conversations,
      activeConversationId: clearActiveConversation
          ? null
          : (activeConversationId ?? this.activeConversationId),
      messages: messages ?? this.messages,
      isThinking: isThinking ?? this.isThinking,
      isStreaming: isStreaming ?? this.isStreaming,
    );
  }
}
