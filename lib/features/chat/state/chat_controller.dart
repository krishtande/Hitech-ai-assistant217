import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:hitech/core/ai/ai_provider.dart';
import 'package:hitech/core/ai/ai_provider_provider.dart';
import 'package:hitech/core/ai/prompts/system_prompt.dart';
import 'package:hitech/core/localization/language_service.dart';
import 'package:hitech/core/network/connectivity_controller.dart';
import 'package:hitech/data/repositories/conversation_repository.dart';
import 'package:hitech/features/chat/services/recent_chats_cache_service.dart';
import 'package:hitech/features/chat/state/chat_state.dart';
import 'package:hitech/features/chat/state/conversation_list_controller.dart';
import 'package:hitech/features/documents/state/document_library_controller.dart';
import 'package:hitech/features/image_studio/services/image_studio_api_client.dart';
import 'package:hitech/models/chat_message.dart';
import 'package:hitech/features/memory/services/memory_service.dart';
import 'package:hitech/features/screen_help/models/screen_capture_payload.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';

/// Controls all active-chat operations: send, stream, stop, regenerate, delete.
class ChatController extends StateNotifier<ChatState> {
  final ConversationRepository _repo;
  final Ref _ref;
  final AiProvider? _aiOverride;
  final ImageStudioApiClient? _imageClientOverride;
  final _uuid = const Uuid();

  StreamSubscription<String>? _streamSub;
  int _generationEpoch = 0;
  bool _wasStoppedByUser = false;

  ChatController(
    this._repo,
    this._ref, [
    this._aiOverride,
    this._imageClientOverride,
  ]) : super(const ChatState());

  AiProvider get _ai => _aiOverride ?? _ref.read(aiProviderProvider);

  ImageStudioApiClient get _imageClient {
    if (_imageClientOverride != null) return _imageClientOverride;
    String? backendUrl;
    try {
      backendUrl = _ref.read(settingsControllerProvider).backendUrl;
    } catch (_) {}
    return ImageStudioApiClient(baseUrl: backendUrl);
  }

  // ---------------------------------------------------------------------------
  // Public API
  // ---------------------------------------------------------------------------

  /// Load an existing conversation from persistence.
  Future<void> loadConversation(String conversationId) async {
    if (state.isBusy) {
      return; // Never interrupt active generation
    }
    if (state.activeConversationId == conversationId) {
      return;
    }
    _generationEpoch++;
    _wasStoppedByUser = false;
    _cancelStream();
    final conv = await _repo.getConversation(conversationId) ??
        await RecentChatsCacheService.findCachedConversation(conversationId);
    if (conv == null) {
      state = const ChatState();
      return;
    }
    state = ChatState(
      activeConversationId: conv.id,
      messages: conv.messages,
    );
  }

  /// Start a fresh chat (no conversation yet).
  void newChat() {
    _generationEpoch++;
    _wasStoppedByUser = false;
    _cancelStream();
    state = const ChatState();
  }

  /// Dismisses the active chat error banner.
  void clearError() {
    if (state.error != null) {
      state = state.copyWith(clearError: true);
    }
  }

  /// Send a user message and stream the AI reply.
  Future<void> sendMessage(String text) async {
    if (text.trim().isEmpty || state.isBusy) return;
    _generationEpoch++;
    _wasStoppedByUser = false;

    final userMsg = ChatMessage(
      id: _uuid.v4(),
      role: MessageRole.user,
      text: text.trim(),
      createdAt: DateTime.now(),
      status: MessageStatus.done,
    );

    try {
      // Ensure we have an active conversation
      String convId = state.activeConversationId ?? '';
      final isNewConversation = convId.isEmpty;
      if (isNewConversation) {
        convId = await _repo.createConversation();
      }

      final updatedMessages = [...state.messages, userMsg];

      state = state.copyWith(
        activeConversationId: convId,
        messages: updatedMessages,
        isThinking: true,
        clearError: true,
        clearFollowUps: true,
      );

      if (isNewConversation) {
        _ref.read(conversationListControllerProvider.notifier).selectConversation(convId);
      }

      try {
        await _repo.saveMessage(convId, userMsg);
      } catch (_) {
        // Non-fatal if DB write takes time or fails
      }

      // Auto-title on first user message
      if (updatedMessages.where((m) => m.role == MessageRole.user).length == 1) {
        _generateTitle(convId, updatedMessages);
      }

      // Stream reply
      await _streamReply(convId, updatedMessages);
    } catch (e) {
      state = state.copyWith(
        isThinking: false,
        isStreaming: false,
        error: 'Unable to process message. Please try again.',
      );
    }
  }

  /// Send a deterministic local tool answer with zero cloud latency and 0 quota consumed.
  Future<void> sendLocalToolResult({
    required String userText,
    required String answerMarkdown,
  }) async {
    if (userText.trim().isEmpty || state.isBusy) return;

    final userMsg = ChatMessage(
      id: _uuid.v4(),
      role: MessageRole.user,
      text: userText.trim(),
      createdAt: DateTime.now(),
      status: MessageStatus.done,
    );

    // Ensure we have an active conversation
    String convId = state.activeConversationId ?? '';
    final isNewConversation = convId.isEmpty;
    if (isNewConversation) {
      convId = await _repo.createConversation();
    }

    final assistantMsg = ChatMessage(
      id: _uuid.v4(),
      role: MessageRole.assistant,
      text: answerMarkdown,
      createdAt: DateTime.now().add(const Duration(milliseconds: 25)),
      status: MessageStatus.done,
      memoryUsed: 'instant_local_tool',
      modelName: 'On-Device Tool',
      isOffline: true,
    );

    _generationEpoch++;
    _wasStoppedByUser = false;
    final updatedMessages = [...state.messages, userMsg, assistantMsg];

    state = state.copyWith(
      activeConversationId: convId,
      messages: updatedMessages,
      isThinking: false,
      isStreaming: false,
      clearError: true,
      clearFollowUps: true,
    );

    if (isNewConversation) {
      _ref.read(conversationListControllerProvider.notifier).selectConversation(convId);
    }

    try {
      await _repo.saveMessage(convId, userMsg);
      await _repo.saveMessage(convId, assistantMsg);
    } catch (_) {
      // Non-fatal if DB write takes time or fails
    }

    // Auto-title on first user message
    if (updatedMessages.where((m) => m.role == MessageRole.user).length == 1) {
      _generateTitle(convId, updatedMessages);
    }
  }

  /// Send a Screen-Aware Help analysis request with the user's directive and cropped/redacted screenshot.
  Future<void> sendScreenAnalysis(ScreenCapturePayload payload) async {
    final prompt = payload.toAugmentedPrompt();
    await sendMessage(prompt);
  }

  /// Generates an AI image via `/v1/image/generate` and renders it inline inside the assistant message.
  Future<void> generateInlineImage({
    required String userText,
    required String prompt,
    String style = 'photoreal',
    String aspect = '1:1',
  }) async {
    if (userText.trim().isEmpty || state.isBusy) return;
    _generationEpoch++;
    _wasStoppedByUser = false;

    final userMsg = ChatMessage(
      id: _uuid.v4(),
      role: MessageRole.user,
      text: userText.trim(),
      createdAt: DateTime.now(),
      status: MessageStatus.done,
    );

    String convId = state.activeConversationId ?? '';
    final isNewConversation = convId.isEmpty;
    if (isNewConversation) {
      convId = await _repo.createConversation();
    }

    final initialMsgs = [...state.messages, userMsg];
    state = state.copyWith(
      activeConversationId: convId,
      messages: initialMsgs,
      isThinking: true,
      clearError: true,
      clearFollowUps: true,
    );

    if (isNewConversation) {
      _ref.read(conversationListControllerProvider.notifier).selectConversation(convId);
    }
    try {
      await _repo.saveMessage(convId, userMsg);
    } catch (_) {}

    if (initialMsgs.where((m) => m.role == MessageRole.user).length == 1) {
      _generateTitle(convId, initialMsgs);
    }

    try {
      final result = await _imageClient.generate(
        prompt: prompt,
        style: style,
        aspect: aspect,
        magicPrompt: true,
        variants: 1,
      );
      if (result.images.isEmpty || result.isMock) {
        throw Exception('No real image output returned by backend.');
      }

      final b64 = base64Encode(result.images.first);
      final inlineMarkdown = '![${result.originalPrompt}](data:${result.mimeType};base64,$b64)';
      final assistantMsg = ChatMessage(
        id: _uuid.v4(),
        role: MessageRole.assistant,
        text: inlineMarkdown,
        createdAt: DateTime.now(),
        status: MessageStatus.done,
        modelName: '${result.provider} · ${result.model}',
      );

      final doneMsgs = [...state.messages, assistantMsg];
      state = state.copyWith(
        messages: doneMsgs,
        isThinking: false,
        isStreaming: false,
        clearError: true,
      );
      try {
        await _repo.saveMessage(convId, assistantMsg);
      } catch (_) {}
    } catch (e) {
      final cleanErr = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '').trim();
      final errMsg = ChatMessage(
        id: _uuid.v4(),
        role: MessageRole.assistant,
        text: 'Image generation failed: $cleanErr',
        createdAt: DateTime.now(),
        status: MessageStatus.error,
      );
      state = state.copyWith(
        messages: [...state.messages, errMsg],
        isThinking: false,
        isStreaming: false,
        error: cleanErr,
      );
    }
  }

  /// Abort the current streaming generation cleanly (during thinking or streaming).
  void stopGeneration() {
    if (!state.isBusy && _streamSub == null) return;
    _wasStoppedByUser = true;
    _generationEpoch++;
    _cancelStream();
    final msgs = state.messages;
    if (msgs.isNotEmpty &&
        msgs.last.role == MessageRole.assistant &&
        msgs.last.status == MessageStatus.streaming) {
      final updated = msgs.last.copyWith(status: MessageStatus.done);
      final newMsgs = [...msgs.sublist(0, msgs.length - 1), updated];
      state = state.copyWith(
        messages: newMsgs,
        isStreaming: false,
        isThinking: false,
      );
      if (state.activeConversationId != null) {
        _repo.updateMessage(state.activeConversationId!, updated);
      }
    } else {
      state = state.copyWith(
        isStreaming: false,
        isThinking: false,
      );
    }
  }

  /// Regenerate the last (or targeted) assistant message.
  Future<void> regenerate({String? targetMessageId}) async {
    if (state.isBusy) return;
    _generationEpoch++;
    _wasStoppedByUser = false;
    _cancelStream();

    final msgs = state.messages;
    if (msgs.isEmpty) return;

    int cutIndex = msgs.length;
    if (targetMessageId != null) {
      final foundIdx = msgs.indexWhere((m) => m.id == targetMessageId);
      if (foundIdx != -1) {
        cutIndex = foundIdx;
      }
    } else {
      while (cutIndex > 0 && msgs[cutIndex - 1].role == MessageRole.assistant) {
        cutIndex--;
      }
    }

    final trimmed = msgs.sublist(0, cutIndex);
    if (trimmed.isEmpty) return;

    final convId = state.activeConversationId;
    if (convId == null) return;

    // Delete replaced trailing message(s) from DB
    for (final removed in msgs.sublist(cutIndex)) {
      await _repo.deleteMessage(removed.id);
    }

    state = state.copyWith(
      messages: trimmed,
      isThinking: true,
      clearError: true,
      clearFollowUps: true,
    );

    await _streamReply(convId, trimmed);
  }

  /// Delete a specific message.
  Future<void> deleteMessage(String messageId) async {
    await _repo.deleteMessage(messageId);
    state = state.copyWith(
      messages: state.messages.where((m) => m.id != messageId).toList(),
      clearFollowUps: state.messages.lastOrNull?.id == messageId,
    );
  }

  /// Copy message text to clipboard.
  Future<void> copyMessage(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
  }

  /// Update scroll position flag (used to show/hide jump-to-bottom button).
  void setScrolledUp(bool value) {
    if (state.isScrolledUp != value) {
      state = state.copyWith(isScrolledUp: value);
    }
  }

  // ---------------------------------------------------------------------------
  // Private helpers
  // ---------------------------------------------------------------------------

  Future<void> _streamReply(
    String convId,
    List<ChatMessage> history,
  ) async {
    final lastUserMsg = history.where((m) => m.role == MessageRole.user).lastOrNull?.text ?? '';
    String? memoryUsed;
    try {
      final memoryService = _ref.read(memoryServiceProvider);
      final relevant = await memoryService.getRelevant(lastUserMsg);
      memoryUsed = relevant.firstOrNull?.text;
    } catch (_) {
      // Memory service lookup failure is non-fatal
    }

    final epoch = _generationEpoch;
    String? activePersona;
    String activeLanguageCode = 'auto';
    bool isCreativeMode = false;
    try {
      final settings = _ref.read(settingsControllerProvider);
      activeLanguageCode = settings.language;
      final langInstruction = LanguageService.buildLanguageInstruction(
        settingCode: settings.language,
        latestUserInput: lastUserMsg,
      );
      activePersona = '${settings.selectedPersona}\n$langInstruction';
      isCreativeMode = settings.chatMode == 'creative';
    } catch (_) {
      // Settings provider may be omitted in isolated tests
    }

    final assistantId = _uuid.v4();
    final assistantMsg = ChatMessage(
      id: assistantId,
      role: MessageRole.assistant,
      text: '',
      createdAt: DateTime.now(),
      status: MessageStatus.streaming,
      memoryUsed: memoryUsed,
    );

    try {
      bool isOfflineCloud = false;
      bool blockCloudForDocument = false;
      try {
        final isOffline = _ref.read(connectivityProvider).isOffline;
        final settings = _ref.read(settingsControllerProvider);
        isOfflineCloud = isOffline &&
            !settings.useMockAi &&
            (settings.aiBrain == 'gemini' ||
                settings.aiBrain == 'claude' ||
                settings.aiBrain == 'openai');
        // Privacy rule: 'Allow cloud AI for documents' is OFF by default.
        // Keep grounded document Q&A strictly on-device unless explicitly enabled
        // or user is already on local Ollama.
        if (DocumentLibraryController.isGroundedPrompt(lastUserMsg) &&
            !settings.allowCloudAiForDocuments &&
            settings.aiBrain != 'ollama') {
          blockCloudForDocument = true;
        }
      } catch (_) {}

      var receivedSources = const <ChatSource>[];
      ChatReplyMeta? receivedMeta;

      void applyMetaToLastMessage() {
        if (!mounted || epoch != _generationEpoch) return;
        final currentMsgs = state.messages;
        if (currentMsgs.isNotEmpty &&
            currentMsgs.last.role == MessageRole.assistant) {
          state = state.copyWith(
            messages: [
              ...currentMsgs.sublist(0, currentMsgs.length - 1),
              currentMsgs.last.copyWith(
                sources: receivedSources,
                modelName: receivedMeta?.modelName,
                isLiveSearch:
                    (receivedMeta?.isLiveSearch ?? false) || receivedSources.isNotEmpty,
                isOffline: receivedMeta?.isOffline ?? false,
              ),
            ],
          );
        }
      }

      void handleSources(List<ChatSource> sources) {
        if (sources.isEmpty) return;
        receivedSources = List<ChatSource>.unmodifiable(sources);
        applyMetaToLastMessage();
      }

      void handleMeta(ChatReplyMeta meta) {
        receivedMeta = meta;
        applyMetaToLastMessage();
      }

      final Stream<String> stream = blockCloudForDocument
          ? _ref.read(mockAiProvider).streamReply(
                history,
                persona: activePersona,
                creativeMode: isCreativeMode,
                onSources: handleSources,
                onMeta: handleMeta,
              )
          : (isOfflineCloud
              ? _offlineNoticeStream(
                  history,
                  activePersona,
                  creativeMode: isCreativeMode,
                  onSources: handleSources,
                  onMeta: handleMeta,
                )
              : _ai.streamReply(
                  history,
                  persona: activePersona,
                  creativeMode: isCreativeMode,
                  onSources: handleSources,
                  onMeta: handleMeta,
                ));
      var accumulated = '';
      var isFirst = true;

      _streamSub = stream.listen(
        (chunk) {
          if (!mounted || epoch != _generationEpoch) return;
          accumulated += chunk;
          final badgeOffline = AiSystemPrompt.startsWithOfflineBadge(accumulated);
          final updatedMsg = assistantMsg.copyWith(
            text: accumulated,
            status: MessageStatus.streaming,
            sources: receivedSources,
            modelName: receivedMeta?.modelName,
            isLiveSearch:
                (receivedMeta?.isLiveSearch ?? false) || receivedSources.isNotEmpty,
            isOffline: (receivedMeta?.isOffline ?? false) || badgeOffline,
          );
          final currentMsgs = state.messages;
          List<ChatMessage> newMsgs;
          if (isFirst) {
            isFirst = false;
            newMsgs = [...currentMsgs, updatedMsg];
            state = state.copyWith(
              messages: newMsgs,
              isThinking: false,
              isStreaming: true,
            );
          } else {
            newMsgs = [
              ...currentMsgs.sublist(0, currentMsgs.length - 1),
              updatedMsg,
            ];
            state = state.copyWith(messages: newMsgs);
          }
        },
        onDone: () async {
          if (!mounted || epoch != _generationEpoch) return;
          final finalText = accumulated.trim().isEmpty
              ? 'No response received. Please try rephrasing or check your connection.'
              : accumulated;
          final badgeOffline = AiSystemPrompt.startsWithOfflineBadge(finalText);
          final finalMsg = assistantMsg.copyWith(
            text: finalText,
            status: MessageStatus.done,
            sources: receivedSources,
            modelName: receivedMeta?.modelName,
            isLiveSearch:
                (receivedMeta?.isLiveSearch ?? false) || receivedSources.isNotEmpty,
            isOffline: (receivedMeta?.isOffline ?? false) || badgeOffline,
          );
          final currentMsgs = state.messages;
          final newMsgs = isFirst
              ? [...currentMsgs, finalMsg]
              : [
                  ...currentMsgs.sublist(0, currentMsgs.length - 1),
                  finalMsg,
                ];
          state = state.copyWith(
            messages: newMsgs,
            isStreaming: false,
            isThinking: false,
          );
          try {
            await _repo.saveMessage(convId, finalMsg);
          } catch (_) {
            // Non-fatal if DB write encounters race
          }
          if (!_wasStoppedByUser && accumulated.trim().isNotEmpty) {
            _loadFollowUpSuggestions(
              newMsgs,
              epoch: epoch,
              languageCode: activeLanguageCode,
              keepLocalOnly: blockCloudForDocument || isOfflineCloud,
            );
          }
        },
        onError: (Object err) {
          if (!mounted || epoch != _generationEpoch) return;
          final currentMsgs = state.messages;
          final finalizedMsgs = (!isFirst && currentMsgs.isNotEmpty)
              ? [
                  ...currentMsgs.sublist(0, currentMsgs.length - 1),
                  currentMsgs.last.copyWith(
                    status: MessageStatus.error,
                    modelName: receivedMeta?.modelName,
                    isLiveSearch: (receivedMeta?.isLiveSearch ?? false) ||
                        receivedSources.isNotEmpty,
                    isOffline: receivedMeta?.isOffline ?? false,
                  ),
                ]
              : currentMsgs;
          final reason = err is AiProviderException
              ? err.message
              : AiSystemPrompt.classifyError(err, providerName: 'AI Assistant').message;
          state = state.copyWith(
            messages: finalizedMsgs,
            isStreaming: false,
            isThinking: false,
            error: reason,
            clearFollowUps: true,
          );
        },
        cancelOnError: true,
      );
    } on AiProviderException catch (e) {
      if (!mounted || epoch != _generationEpoch) return;
      state = state.copyWith(
        isThinking: false,
        isStreaming: false,
        error: e.message,
        clearFollowUps: true,
      );
    } catch (e) {
      if (!mounted || epoch != _generationEpoch) return;
      state = state.copyWith(
        isThinking: false,
        isStreaming: false,
        error: AiSystemPrompt.classifyError(e, providerName: 'AI Assistant').message,
        clearFollowUps: true,
      );
    }
  }

  Future<void> _loadFollowUpSuggestions(
    List<ChatMessage> history, {
    required int epoch,
    required String languageCode,
    required bool keepLocalOnly,
  }) async {
    try {
      List<String> suggestions = const [];
      if (keepLocalOnly) {
        suggestions = await _ref
            .read(mockAiProvider)
            .generateFollowUps(history, languageCode: languageCode);
      } else if (_ai case final FollowUpGenerator generator) {
        suggestions = await generator.generateFollowUps(
          history,
          languageCode: languageCode,
        );
      }
      if (!mounted || epoch != _generationEpoch || state.isBusy || state.error != null) {
        return;
      }
      final cleaned = suggestions
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .take(3)
          .toList(growable: false);
      if (cleaned.isNotEmpty) {
        state = state.copyWith(followUpSuggestions: cleaned);
      }
    } catch (_) {
      // Follow-up chip generation failure is always non-fatal
    }
  }

  Stream<String> _offlineNoticeStream(
    List<ChatMessage> history,
    String? persona, {
    bool creativeMode = false,
    void Function(List<ChatSource>)? onSources,
    void Function(ChatReplyMeta)? onMeta,
  }) async* {
    yield* _ref.read(mockAiProvider).streamReply(
          history,
          persona: persona,
          creativeMode: creativeMode,
          onSources: onSources,
          onMeta: onMeta,
        );
  }

  void _cancelStream() {
    _streamSub?.cancel();
    _streamSub = null;
  }

  void _generateTitle(String convId, List<ChatMessage> msgs) async {
    try {
      final firstUserText = msgs.where((m) => m.role == MessageRole.user).firstOrNull?.text ?? '';
      bool keepLocalOnly = false;
      if (DocumentLibraryController.isGroundedPrompt(firstUserText)) {
        try {
          final settings = _ref.read(settingsControllerProvider);
          keepLocalOnly = !settings.allowCloudAiForDocuments && settings.aiBrain != 'ollama';
        } catch (_) {
          keepLocalOnly = true;
        }
      }

      if (keepLocalOnly) {
        final localTitle = await _ref.read(mockAiProvider).generateTitle(msgs);
        await _repo.updateTitle(convId, localTitle);
        return;
      }

      final title = await _ai.generateTitle(msgs);
      await _repo.updateTitle(convId, title);
    } catch (_) {
      // Non-fatal — title generation failure is silent
    }
  }

  @override
  void dispose() {
    _cancelStream();
    super.dispose();
  }
}

/// Canonical provider for active chat session
final chatControllerProvider =
    StateNotifierProvider<ChatController, ChatState>(
  (ref) {
    final repo = ref.watch(conversationRepositoryProvider);
    return ChatController(repo, ref);
  },
);
