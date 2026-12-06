import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:hitech/core/ai/ai_provider.dart';
import 'package:hitech/core/ai/ai_provider_provider.dart';
import 'package:hitech/core/ai/models/ai_provider_config.dart';
import 'package:hitech/core/ai/providers/ollama_ai_provider.dart';
import 'package:hitech/core/ai/services/api_key_vault_service.dart';
import 'package:hitech/data/repositories/conversation_repository.dart';
import 'package:hitech/features/vault/services/vault_auth_service.dart';
import 'package:hitech/features/vault/services/vault_crypto_service.dart';
import 'package:hitech/features/vault/state/vault_state.dart';
import 'package:hitech/models/chat_message.dart';
import 'package:hitech/models/conversation.dart';

import 'package:hitech/features/settings/state/settings_controller.dart';
import 'package:hitech/features/settings/state/settings_state.dart';

final vaultCryptoServiceProvider = Provider<VaultCryptoService>((ref) {
  return VaultCryptoService();
});

final vaultAuthServiceProvider = Provider<VaultAuthService>((ref) {
  final crypto = ref.watch(vaultCryptoServiceProvider);
  final service = VaultAuthService(crypto: crypto);
  ref.onDispose(service.dispose);
  return service;
});

/// Strictly local AI wrapper used by Private Vault so local Ollama is permitted
/// ONLY on loopback hosts, and Mock fallback handles all other configurations.
class VaultLocalOnlyAiProvider implements AiProvider {
  final ApiKeyVaultService _keyVault;
  final AiProvider _offlineMock;

  VaultLocalOnlyAiProvider({
    required ApiKeyVaultService keyVault,
    required AiProvider offlineMock,
  })  : _keyVault = keyVault,
        _offlineMock = offlineMock;

  static bool isLoopbackEndpoint(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || !uri.hasScheme) return false;
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') return false;
    final host = uri.host.toLowerCase();
    return host == 'localhost' || host == '127.0.0.1' || host == '::1';
  }

  @override
  Stream<String> streamReply(
    List<ChatMessage> history, {
    String? persona,
    bool creativeMode = false,
    void Function(List<ChatSource>)? onSources,
    void Function(ChatReplyMeta)? onMeta,
  }) async* {
    final endpoint = await _keyVault.getOllamaEndpoint();
    if (!isLoopbackEndpoint(endpoint)) {
      throw const AiProviderException(
        'Vault privacy guard blocked non-local endpoint. Only localhost Ollama or on-device Mock is permitted inside Private Vault.',
      );
    }
    final model = await _keyVault.getModelName(AiProviderType.ollama);
    final safeModel = model.trim().isEmpty ? 'llama3' : model.trim();
    final localOllama = OllamaAiProvider(endpoint: endpoint, model: safeModel);
    yield* localOllama.streamReply(
      history,
      persona: persona,
      creativeMode: creativeMode,
      onSources: onSources,
      onMeta: onMeta,
    );
  }

  @override
  Future<String> generateTitle(List<ChatMessage> history) =>
      _offlineMock.generateTitle(history);
}

/// Dedicated sovereign AI provider for Vault conversations.
/// Architectural constraint: Cloud AI (Gemini, Claude, OpenAI, Pollinations, Proxy)
/// is strictly forbidden from processing Vault chats.
/// Only Local loopback Ollama or on-device Mock engine is permitted.
final vaultAiProvider = Provider<AiProvider>((ref) {
  final mockAi = ref.watch(mockAiProvider);
  final settings = ref.watch(settingsControllerProvider);
  if (settings.aiBrain == 'ollama' && !settings.useMockAi) {
    final keyVault = ref.watch(apiKeyVaultServiceProvider);
    return VaultLocalOnlyAiProvider(
      keyVault: keyVault,
      offlineMock: mockAi,
    );
  }
  return mockAi;
});

final vaultControllerProvider =
    StateNotifierProvider<VaultController, VaultState>((ref) {
  final auth = ref.watch(vaultAuthServiceProvider);
  final crypto = ref.watch(vaultCryptoServiceProvider);
  final repo = ref.watch(conversationRepositoryProvider);
  final ai = ref.watch(vaultAiProvider);
  final initialSettings = ref.read(settingsControllerProvider);
  final controller = VaultController(
    auth,
    crypto,
    repo,
    ai,
    initialBiometricsEnabled: initialSettings.biometricUnlockEnabled,
    initialAutoLockSeconds: initialSettings.autoLockSeconds,
  );

  ref.listen<SettingsState>(settingsControllerProvider, (prev, next) {
    if (prev?.biometricUnlockEnabled != next.biometricUnlockEnabled) {
      controller.setBiometricsEnabled(next.biometricUnlockEnabled);
    }
    if (prev?.autoLockSeconds != next.autoLockSeconds) {
      controller.setAutoLockSeconds(next.autoLockSeconds);
    }
  });

  return controller;
});

class VaultController extends StateNotifier<VaultState> with WidgetsBindingObserver {
  final VaultAuthService _auth;
  final VaultCryptoService _crypto;
  final ConversationRepository _repo;
  final AiProvider _ai;
  final _uuid = const Uuid();

  Timer? _inactivityTimer;
  Timer? _cooldownTimer;
  StreamSubscription<List<Conversation>>? _vaultSub;
  StreamSubscription<String>? _aiStreamSub;
  bool _isBiometricAuthInProgress = false;

  VaultController(
    this._auth,
    this._crypto,
    this._repo,
    this._ai, {
    bool enableInactivityTimer = true,
    bool initialBiometricsEnabled = true,
    int initialAutoLockSeconds = 60,
  }) : super(
          VaultState(
            biometricsEnabled: initialBiometricsEnabled,
            autoLockTimeoutSeconds: initialAutoLockSeconds < 0 ? 0 : initialAutoLockSeconds,
            autoLockTimeoutMinutes: initialAutoLockSeconds <= 0
                ? 0
                : (initialAutoLockSeconds / 60).ceil(),
          ),
        ) {
    WidgetsBinding.instance.addObserver(this);
    _init(enableInactivityTimer);
  }

  Future<void> _init(bool enableInactivityTimer) async {
    state = state.copyWith(isLoading: true);
    final isConfigured = await _auth.isPinConfigured();
    final pinLength = isConfigured ? await _auth.getPinLength() : 6;
    final canBiometrics = await _auth.canUseBiometrics();
    final lockout = await _auth.getLockoutStatus();

    if (!mounted) return;

    state = state.copyWith(
      isPinConfigured: isConfigured,
      pinLength: pinLength,
      canBiometrics: canBiometrics,
      isSettingUp: !isConfigured,
      setupStep: 1,
      failedAttempts: lockout.failedAttempts,
      lockoutUntil: lockout.lockoutUntil,
      lockoutRemainingSeconds: lockout.remainingSeconds,
      errorMessage: lockout.isLockedOut
          ? 'Too many wrong PIN attempts. Try again in ${lockout.remainingSeconds}s.'
          : null,
      isLoading: false,
    );

    if (lockout.isLockedOut) {
      _startCooldownTimer();
    }

    // Check inactivity accurately once per second when enabled
    if (enableInactivityTimer) {
      _inactivityTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        _checkInactivity();
      });
    }
  }

  Future<void> refreshAuthStatus() async {
    final isConfigured = await _auth.isPinConfigured();
    final pinLength = isConfigured ? await _auth.getPinLength() : state.pinLength;
    final canBiometrics = await _auth.canUseBiometrics();
    final lockout = await _auth.getLockoutStatus();
    if (!mounted) return;

    state = state.copyWith(
      isPinConfigured: isConfigured,
      pinLength: pinLength,
      canBiometrics: canBiometrics,
      isSettingUp: !isConfigured,
      setupStep: 1,
      clearTempPin: true,
      failedAttempts: lockout.failedAttempts,
      lockoutUntil: lockout.lockoutUntil,
      clearLockoutUntil: !lockout.isLockedOut,
      lockoutRemainingSeconds: lockout.remainingSeconds,
    );
    if (lockout.isLockedOut) {
      _startCooldownTimer();
    } else {
      _cooldownTimer?.cancel();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_isBiometricAuthInProgress) return;
    // When app goes background/inactive/hidden, lock Vault immediately
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      if (this.state.isUnlocked) {
        lock();
      }
    }
  }

  void recordActivity() {
    if (!state.isUnlocked) return;
    state = state.copyWith(lastActivity: DateTime.now());
  }

  void _checkInactivity() {
    if (!state.isUnlocked) return;
    final last = state.lastActivity;
    if (last == null) return;

    // For 'Immediately' (0s), backgrounding locks instantaneously; passive idle uses 15s grace
    // so an active reader is not locked mid-sentence on-screen.
    final seconds = state.autoLockTimeoutSeconds == 0 ? 15 : state.autoLockTimeoutSeconds;
    if (DateTime.now().difference(last) >= Duration(seconds: seconds)) {
      lock();
    }
  }

  /// Deterministic inactivity evaluator usable in tests for Immediately/30s/1m/5m checks.
  void checkInactivityAt(DateTime now) {
    if (!state.isUnlocked) return;
    final last = state.lastActivity;
    if (last == null) return;
    final threshold = Duration(seconds: state.autoLockTimeoutSeconds);
    if (now.difference(last) >= threshold) {
      lock();
    }
  }

  void _startCooldownTimer() {
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      final until = state.lockoutUntil;
      if (until == null || !mounted) {
        _cooldownTimer?.cancel();
        return;
      }
      final rem = until.difference(DateTime.now()).inSeconds;
      if (rem <= 0) {
        _cooldownTimer?.cancel();
        await _auth.resetLockout();
        if (!mounted) return;
        state = state.copyWith(
          failedAttempts: 0,
          clearLockoutUntil: true,
          lockoutRemainingSeconds: 0,
          clearError: true,
        );
      } else {
        state = state.copyWith(
          lockoutRemainingSeconds: rem,
          errorMessage: 'Too many wrong PIN attempts. Try again in ${rem}s.',
        );
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Authentication & 4-6 Digit PIN Management
  // ---------------------------------------------------------------------------

  void setTargetPinLength(int length) {
    final safeLen = length.clamp(4, 6);
    state = state.copyWith(
      pinLength: safeLen,
      setupStep: 1,
      clearTempPin: true,
      clearError: true,
    );
  }

  Future<void> submitPin(String pin) async {
    state = state.copyWith(clearError: true);

    if (!VaultCryptoService.isValidPinFormat(pin)) {
      state = state.copyWith(errorMessage: 'PIN must be 4 to 6 digits.');
      return;
    }

    if (state.isSettingUp) {
      if (state.setupStep == 1) {
        state = state.copyWith(
          tempSetupPin: pin,
          pinLength: pin.length,
          setupStep: 2,
        );
      } else {
        if (pin == state.tempSetupPin) {
          await _auth.setupPin(pin);
          if (!mounted) return;
          state = state.copyWith(
            isUnlocked: true,
            isSettingUp: false,
            isPinConfigured: true,
            pinLength: pin.length,
            clearTempPin: true,
            failedAttempts: 0,
            clearLockoutUntil: true,
            lockoutRemainingSeconds: 0,
            lastActivity: DateTime.now(),
          );
          _listenToVaultConversations();
        } else {
          state = state.copyWith(
            errorMessage: 'PINs do not match. Please enter your new PIN again.',
            setupStep: 1,
            clearTempPin: true,
          );
        }
      }
      return;
    }

    // Unlock flow with 5-attempt brute-force cooldown enforcement
    final outcome = await _auth.verifyPinWithLockout(pin);
    if (!mounted) return;

    if (outcome.isSuccess) {
      _cooldownTimer?.cancel();
      state = state.copyWith(
        isUnlocked: true,
        clearError: true,
        failedAttempts: 0,
        clearLockoutUntil: true,
        lockoutRemainingSeconds: 0,
        lastActivity: DateTime.now(),
      );
      _listenToVaultConversations();
      return;
    }

    if (outcome.isLockedOut) {
      state = state.copyWith(
        failedAttempts: outcome.failedAttempts,
        lockoutUntil: outcome.lockoutUntil,
        lockoutRemainingSeconds: outcome.lockoutRemainingSeconds,
        errorMessage:
            'Too many wrong PIN attempts. Try again in ${outcome.lockoutRemainingSeconds}s.',
      );
      _startCooldownTimer();
      return;
    }

    state = state.copyWith(
      failedAttempts: outcome.failedAttempts,
      errorMessage:
          'Incorrect PIN (${outcome.failedAttempts}/${VaultAuthService.maxFailedAttempts} attempts). '
          '${outcome.remainingAttempts} remaining.',
    );
  }

  /// Directly configures a new 4-6 digit PIN (e.g. from Settings / Security Dialog).
  Future<void> setupCustomPin(String pin) async {
    await _auth.setupPin(pin);
    if (!mounted) return;
    _cooldownTimer?.cancel();
    state = state.copyWith(
      isPinConfigured: true,
      isSettingUp: false,
      pinLength: pin.length,
      setupStep: 1,
      clearTempPin: true,
      failedAttempts: 0,
      clearLockoutUntil: true,
      lockoutRemainingSeconds: 0,
      clearError: true,
    );
  }

  /// Changes the stored PIN after verifying current PIN (with brute-force lockout protection).
  /// Returns error string or null.
  Future<String?> changePin({
    required String currentPin,
    required String newPin,
  }) async {
    if (!VaultCryptoService.isValidPinFormat(newPin)) {
      return 'New PIN must be 4 to 6 numeric digits.';
    }
    final outcome = await _auth.verifyPinWithLockout(currentPin);
    if (outcome.isLockedOut) {
      if (mounted) {
        state = state.copyWith(
          failedAttempts: outcome.failedAttempts,
          lockoutUntil: outcome.lockoutUntil,
          lockoutRemainingSeconds: outcome.lockoutRemainingSeconds,
          errorMessage:
              'Too many wrong PIN attempts. Try again in ${outcome.lockoutRemainingSeconds}s.',
        );
        _startCooldownTimer();
      }
      return 'Too many wrong PIN attempts. Try again in ${outcome.lockoutRemainingSeconds}s.';
    }
    if (!outcome.isSuccess) {
      return 'Current PIN is incorrect (${outcome.remainingAttempts} attempts remaining).';
    }

    await _auth.setupPin(newPin);
    if (mounted) {
      _cooldownTimer?.cancel();
      state = state.copyWith(
        isPinConfigured: true,
        isSettingUp: false,
        pinLength: newPin.length,
        failedAttempts: 0,
        clearLockoutUntil: true,
        lockoutRemainingSeconds: 0,
        clearError: true,
      );
    }
    return null;
  }

  /// Removes the stored PIN hash & salt after verifying current PIN (with brute-force lockout protection).
  /// Returns error or null.
  Future<String?> removePin({required String currentPin}) async {
    final hasPin = await _auth.isPinConfigured();
    if (!hasPin) return null;

    final outcome = await _auth.verifyPinWithLockout(currentPin);
    if (outcome.isLockedOut) {
      if (mounted) {
        state = state.copyWith(
          failedAttempts: outcome.failedAttempts,
          lockoutUntil: outcome.lockoutUntil,
          lockoutRemainingSeconds: outcome.lockoutRemainingSeconds,
          errorMessage:
              'Too many wrong PIN attempts. Try again in ${outcome.lockoutRemainingSeconds}s.',
        );
        _startCooldownTimer();
      }
      return 'Too many wrong PIN attempts. Try again in ${outcome.lockoutRemainingSeconds}s.';
    }
    if (!outcome.isSuccess) {
      return 'Current PIN is incorrect (${outcome.remainingAttempts} attempts remaining).';
    }

    final ok = await _auth.removePin(currentPin: currentPin);
    if (!ok) {
      return 'Current PIN is incorrect.';
    }
    if (mounted) {
      _cooldownTimer?.cancel();
      state = state.copyWith(
        isUnlocked: false,
        isPinConfigured: false,
        isSettingUp: true,
        setupStep: 1,
        clearTempPin: true,
        failedAttempts: 0,
        clearLockoutUntil: true,
        lockoutRemainingSeconds: 0,
        clearError: true,
      );
    }
    return null;
  }

  Future<bool> unlockWithBiometrics() async {
    if (state.isLockedOut) return false;
    state = state.copyWith(clearError: true);

    if (!state.biometricsEnabled) {
      state = state.copyWith(
        errorMessage: 'Biometric unlock is turned off in Settings. Use your PIN.',
      );
      return false;
    }

    if (!state.canBiometrics) {
      state = state.copyWith(
        errorMessage: _auth.platformFallbackHint,
      );
      return false;
    }

    _isBiometricAuthInProgress = true;
    try {
      final success = await _auth.authenticateBiometrics(enabled: state.biometricsEnabled);
      if (success && mounted) {
        _cooldownTimer?.cancel();
        state = state.copyWith(
          isUnlocked: true,
          clearError: true,
          failedAttempts: 0,
          clearLockoutUntil: true,
          lockoutRemainingSeconds: 0,
          lastActivity: DateTime.now(),
        );
        _listenToVaultConversations();
        return true;
      }
      if (!success && mounted) {
        state = state.copyWith(
          errorMessage: 'Biometric check was not completed. Please enter your PIN.',
        );
      }
      return false;
    } finally {
      _isBiometricAuthInProgress = false;
    }
  }

  void lock() {
    _aiStreamSub?.cancel();
    _vaultSub?.cancel();
    _vaultSub = null;
    state = state.copyWith(
      isUnlocked: false,
      clearActiveConversation: true,
      messages: [],
      isThinking: false,
      isStreaming: false,
      setupStep: 1,
      clearTempPin: true,
    );
  }

  void setBiometricsEnabled(bool enabled) {
    state = state.copyWith(biometricsEnabled: enabled);
  }

  void setAutoLockMinutes(int minutes) {
    final seconds = minutes <= 0 ? 0 : minutes * 60;
    state = state.copyWith(
      autoLockTimeoutMinutes: minutes,
      autoLockTimeoutSeconds: seconds,
    );
  }

  void setAutoLockSeconds(int seconds) {
    final safeSeconds = seconds < 0 ? 0 : seconds;
    final minutes = safeSeconds == 0 ? 0 : (safeSeconds / 60).ceil();
    state = state.copyWith(
      autoLockTimeoutSeconds: safeSeconds,
      autoLockTimeoutMinutes: minutes,
    );
  }

  // ---------------------------------------------------------------------------
  // Vault Conversations & Encryption
  // ---------------------------------------------------------------------------

  void _listenToVaultConversations() {
    _vaultSub?.cancel();
    _vaultSub = _repo.watchVaultConversations().listen((convs) {
      state = state.copyWith(conversations: convs);
      // If we have an active conversation, update its decrypted messages
      if (state.activeConversationId != null) {
        final active = convs.where((c) => c.id == state.activeConversationId).firstOrNull;
        if (active != null) {
          _loadAndDecryptMessages(active.messages);
        }
      }
    });
  }

  Future<void> selectConversation(String convId) async {
    recordActivity();
    _aiStreamSub?.cancel();

    final conv = await _repo.getConversation(convId);
    if (conv == null) {
      state = state.copyWith(clearActiveConversation: true, messages: []);
      return;
    }

    state = state.copyWith(
      activeConversationId: conv.id,
      isThinking: false,
      isStreaming: false,
    );

    await _loadAndDecryptMessages(conv.messages);
  }

  Future<void> _loadAndDecryptMessages(List<ChatMessage> rawMsgs) async {
    final decrypted = <ChatMessage>[];
    for (final msg in rawMsgs) {
      final clearText = await _crypto.decryptText(msg.text);
      decrypted.add(msg.copyWith(text: clearText));
    }
    state = state.copyWith(messages: decrypted);
  }

  Future<void> newVaultChat() async {
    recordActivity();
    _aiStreamSub?.cancel();
    state = state.copyWith(clearActiveConversation: true, messages: []);
  }

  Future<void> moveToVault(String conversationId) async {
    await _repo.setVaultStatus(conversationId, true);
    // If messages exist, encrypt them at rest
    final conv = await _repo.getConversation(conversationId);
    if (conv != null) {
      for (final msg in conv.messages) {
        final cipherText = await _crypto.encryptText(msg.text);
        await _repo.updateMessage(conversationId, msg.copyWith(text: cipherText));
      }
    }
  }

  Future<void> restoreFromVault(String conversationId) async {
    recordActivity();
    // Decrypt messages before returning to main chat
    final conv = await _repo.getConversation(conversationId);
    if (conv != null) {
      for (final msg in conv.messages) {
        final clearText = await _crypto.decryptText(msg.text);
        await _repo.updateMessage(conversationId, msg.copyWith(text: clearText));
      }
    }
    await _repo.setVaultStatus(conversationId, false);
    if (state.activeConversationId == conversationId) {
      newVaultChat();
    }
  }

  Future<void> deleteVaultConversation(String id) async {
    recordActivity();
    await _repo.deleteConversation(id);
    if (state.activeConversationId == id) {
      newVaultChat();
    }
  }

  // ---------------------------------------------------------------------------
  // Secure Vault Chat Messaging
  // ---------------------------------------------------------------------------

  Future<void> sendMessage(String text) async {
    if (text.trim().isEmpty || state.isThinking || state.isStreaming) return;
    recordActivity();

    final plainText = text.trim();
    final userMsg = ChatMessage(
      id: _uuid.v4(),
      role: MessageRole.user,
      text: plainText,
      createdAt: DateTime.now(),
      status: MessageStatus.done,
    );

    String convId = state.activeConversationId ?? '';
    if (convId.isEmpty) {
      convId = await _repo.createConversation(title: 'Confidential Session');
      await _repo.setVaultStatus(convId, true);
      state = state.copyWith(activeConversationId: convId);
    }

    final updatedMessages = [...state.messages, userMsg];
    state = state.copyWith(
      messages: updatedMessages,
      isThinking: true,
      clearError: true,
    );

    // Save encrypted message to SQLite
    final encryptedUserText = await _crypto.encryptText(plainText);
    await _repo.saveMessage(convId, userMsg.copyWith(text: encryptedUserText));

    // Stream AI response
    final assistantId = _uuid.v4();
    final assistantMsg = ChatMessage(
      id: assistantId,
      role: MessageRole.assistant,
      text: '',
      createdAt: DateTime.now(),
      status: MessageStatus.streaming,
    );

    try {
      final stream = _ai.streamReply(updatedMessages);
      var accumulated = '';
      var isFirst = true;

      _aiStreamSub = stream.listen(
        (chunk) {
          accumulated += chunk;
          final updatedAssistant = assistantMsg.copyWith(
            text: accumulated,
            status: MessageStatus.streaming,
          );

          List<ChatMessage> current;
          if (isFirst) {
            isFirst = false;
            current = [...state.messages, updatedAssistant];
            state = state.copyWith(
              messages: current,
              isThinking: false,
              isStreaming: true,
            );
          } else {
            current = [
              ...state.messages.sublist(0, state.messages.length - 1),
              updatedAssistant,
            ];
            state = state.copyWith(messages: current);
          }
        },
        onDone: () async {
          final doneMsg = assistantMsg.copyWith(
            text: accumulated,
            status: MessageStatus.done,
          );
          final finalMsgs = state.messages.isEmpty
              ? [doneMsg]
              : [
                  ...state.messages.sublist(0, state.messages.length - 1),
                  doneMsg,
                ];
          state = state.copyWith(
            messages: finalMsgs,
            isStreaming: false,
            isThinking: false,
          );

          // Encrypt and persist assistant response
          final encryptedAiText = await _crypto.encryptText(accumulated);
          await _repo.saveMessage(convId, doneMsg.copyWith(text: encryptedAiText));
        },
        onError: (err) {
          state = state.copyWith(
            isStreaming: false,
            isThinking: false,
            errorMessage: err.toString(),
          );
        },
      );
    } catch (e) {
      state = state.copyWith(
        isStreaming: false,
        isThinking: false,
        errorMessage: e.toString(),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _inactivityTimer?.cancel();
    _cooldownTimer?.cancel();
    _vaultSub?.cancel();
    _aiStreamSub?.cancel();
    super.dispose();
  }
}
