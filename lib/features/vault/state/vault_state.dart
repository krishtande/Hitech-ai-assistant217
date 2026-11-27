import 'package:hitech/models/chat_message.dart';
import 'package:hitech/models/conversation.dart';

class VaultState {
  final bool isUnlocked;
  final bool isPinConfigured;
  final int pinLength; // 4, 5, or 6
  final bool canBiometrics;
  final bool biometricsEnabled;
  final bool isLoading;
  final bool isSettingUp; // True when first setting up PIN
  final int setupStep; // 1 = enter new PIN, 2 = confirm PIN
  final String? tempSetupPin;
  final String? errorMessage;
  final int failedAttempts;
  final DateTime? lockoutUntil;
  final int lockoutRemainingSeconds;
  final int autoLockTimeoutMinutes;
  final int autoLockTimeoutSeconds; // 0 = Immediately, 30, 60, 300
  final DateTime? lastActivity;
  final List<Conversation> conversations;
  final String? activeConversationId;
  final List<ChatMessage> messages;
  final bool isThinking;
  final bool isStreaming;

  const VaultState({
    this.isUnlocked = false,
    this.isPinConfigured = false,
    this.pinLength = 6,
    this.canBiometrics = false,
    this.biometricsEnabled = true,
    this.isLoading = true,
    this.isSettingUp = false,
    this.setupStep = 1,
    this.tempSetupPin,
    this.errorMessage,
    this.failedAttempts = 0,
    this.lockoutUntil,
    this.lockoutRemainingSeconds = 0,
    this.autoLockTimeoutMinutes = 1,
    this.autoLockTimeoutSeconds = 60,
    this.lastActivity,
    this.conversations = const [],
    this.activeConversationId,
    this.messages = const [],
    this.isThinking = false,
    this.isStreaming = false,
  });

  bool get isLockedOut => lockoutRemainingSeconds > 0;

  bool get showBiometricOption => canBiometrics && biometricsEnabled && !isSettingUp && !isLockedOut;

  Conversation? get activeConversation {
    if (activeConversationId == null) return null;
    return conversations.where((c) => c.id == activeConversationId).firstOrNull;
  }

  VaultState copyWith({
    bool? isUnlocked,
    bool? isPinConfigured,
    int? pinLength,
    bool? canBiometrics,
    bool? biometricsEnabled,
    bool? isLoading,
    bool? isSettingUp,
    int? setupStep,
    String? tempSetupPin,
    bool clearTempPin = false,
    String? errorMessage,
    bool clearError = false,
    int? failedAttempts,
    DateTime? lockoutUntil,
    bool clearLockoutUntil = false,
    int? lockoutRemainingSeconds,
    int? autoLockTimeoutMinutes,
    int? autoLockTimeoutSeconds,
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
      pinLength: pinLength ?? this.pinLength,
      canBiometrics: canBiometrics ?? this.canBiometrics,
      biometricsEnabled: biometricsEnabled ?? this.biometricsEnabled,
      isLoading: isLoading ?? this.isLoading,
      isSettingUp: isSettingUp ?? this.isSettingUp,
      setupStep: setupStep ?? this.setupStep,
      tempSetupPin: clearTempPin ? null : (tempSetupPin ?? this.tempSetupPin),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      failedAttempts: failedAttempts ?? this.failedAttempts,
      lockoutUntil: clearLockoutUntil ? null : (lockoutUntil ?? this.lockoutUntil),
      lockoutRemainingSeconds: lockoutRemainingSeconds ?? this.lockoutRemainingSeconds,
      autoLockTimeoutMinutes: autoLockTimeoutMinutes ?? this.autoLockTimeoutMinutes,
      autoLockTimeoutSeconds: autoLockTimeoutSeconds ?? this.autoLockTimeoutSeconds,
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
