import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:hitech/core/ai/ai_provider.dart';
import 'package:hitech/core/ai/ai_provider_provider.dart';
import 'package:hitech/data/repositories/conversation_repository.dart';
import 'package:hitech/features/vault/services/vault_auth_service.dart';
import 'package:hitech/features/vault/services/vault_crypto_service.dart';
import 'package:hitech/features/vault/state/vault_state.dart';
import 'package:hitech/models/chat_message.dart';
import 'package:hitech/models/conversation.dart';

import 'package:hitech/features/settings/state/settings_controller.dart';

final vaultCryptoServiceProvider = Provider<VaultCryptoService>((ref) {
  return VaultCryptoService();
});

final vaultAuthServiceProvider = Provider<VaultAuthService>((ref) {
  final crypto = ref.watch(vaultCryptoServiceProvider);
  return VaultAuthService(crypto: crypto);
});

/// Dedicated sovereign AI provider for Vault conversations.
/// Architectural constraint: Cloud AI is strictly forbidden from processing Vault chats.
/// Only Local Ollama or local offline Mock engine is permitted.
final vaultAiProvider = Provider<AiProvider>((ref) {
  final settings = ref.watch(settingsControllerProvider);
  if (settings.aiBrain == 'ollama') {
    return ref.watch(aiProviderProvider);
  }
  return ref.watch(mockAiProvider);
});

final vaultControllerProvider =
    StateNotifierProvider<VaultController, VaultState>((ref) {
  final auth = ref.watch(vaultAuthServiceProvider);
  final crypto = ref.watch(vaultCryptoServiceProvider);
  final repo = ref.watch(conversationRepositoryProvider);
  final ai = ref.watch(vaultAiProvider);
  return VaultController(auth, crypto, repo, ai);
});

class VaultController extends StateNotifier<VaultState> with WidgetsBindingObserver {
  final VaultAuthService _auth;
  final VaultCryptoService _crypto;
  final ConversationRepository _repo;
  final AiProvider _ai;
  final _uuid = const Uuid();

  Timer? _inactivityTimer;
  StreamSubscription<List<Conversation>>? _vaultSub;
  StreamSubscription<String>? _aiStreamSub;

  VaultController(
    this._auth,
    this._crypto,
    this._repo,
    this._ai, {
    bool enableInactivityTimer = true,
  }) : super(const VaultState()) {
    WidgetsBinding.instance.addObserver(this);
    _init(enableInactivityTimer);
  }

  Future<void> _init(bool enableInactivityTimer) async {
    state = state.copyWith(isLoading: true);
    final isConfigured = await _auth.isPinConfigured();
    final canBiometrics = await _auth.canUseBiometrics();

    if (!mounted) return;

    state = state.copyWith(
      isPinConfigured: isConfigured,
      canBiometrics: canBiometrics,
      isSettingUp: !isConfigured,
      setupStep: 1,
      isLoading: false,
    );

    // Inactivity heartbeat check every 10 seconds if enabled
    if (enableInactivityTimer) {
      _inactivityTimer = Timer.periodic(const Duration(seconds: 10), (_) {
        _checkInactivity();
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // When the app goes to background or is paused/inactive, immediately auto-lock
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      if (this.state.isUnlocked) {
        lock();
      }
    }
  }

  void recordActivity() {
    state = state.copyWith(lastActivity: DateTime.now());
  }

  void _checkInactivity() {
    if (!state.isUnlocked) return;
    final last = state.lastActivity;
    if (last == null) return;

    final threshold = Duration(minutes: state.autoLockTimeoutMinutes);
    if (DateTime.now().difference(last) >= threshold) {
      lock();
    }
  }

  // ---------------------------------------------------------------------------
  // Authentication & PIN
  // ---------------------------------------------------------------------------

  Future<void> submitPin(String pin) async {
    state = state.copyWith(clearError: true);

    if (state.isSettingUp) {
      if (state.setupStep == 1) {
        // Step 1: Record initial PIN
        state = state.copyWith(
          tempSetupPin: pin,
          setupStep: 2,
        );
      } else {
        // Step 2: Confirmation
        if (pin == state.tempSetupPin) {
          await _auth.setupPin(pin);
          state = state.copyWith(
            isUnlocked: true,
            isSettingUp: false,
            isPinConfigured: true,
            clearTempPin: true,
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
    } else {
      // Normal Unlock
      final isValid = await _auth.verifyPin(pin);
      if (isValid) {
        state = state.copyWith(
          isUnlocked: true,
          clearError: true,
          lastActivity: DateTime.now(),
        );
        _listenToVaultConversations();
      } else {
        state = state.copyWith(
          errorMessage: 'Incorrect PIN. Encryption key remains locked.',
        );
      }
    }
  }

  Future<bool> unlockWithBiometrics() async {
    state = state.copyWith(clearError: true);
    final success = await _auth.authenticateBiometrics();
    if (success) {
      state = state.copyWith(
        isUnlocked: true,
        clearError: true,
        lastActivity: DateTime.now(),
      );
      _listenToVaultConversations();
      return true;
    }
    return false;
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

  void setAutoLockMinutes(int minutes) {
    state = state.copyWith(autoLockTimeoutMinutes: minutes);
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
    _vaultSub?.cancel();
    _aiStreamSub?.cancel();
    super.dispose();
  }
}
