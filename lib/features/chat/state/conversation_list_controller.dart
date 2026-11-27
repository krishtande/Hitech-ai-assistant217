
import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hitech/data/repositories/conversation_repository.dart';
import 'package:hitech/features/chat/services/conversation_metadata_service.dart';
import 'package:hitech/features/chat/services/recent_chats_cache_service.dart';
import 'package:hitech/features/chat/state/conversation_list_state.dart';

/// Manages the conversation history list: loading, selecting, rename, delete, search, pinning, and folders.
class ConversationListController extends StateNotifier<ConversationListState> {
  final ConversationRepository _repo;
  final ConversationMetadataService _metadataService;
  StreamSubscription? _sub;
  bool _hasExplicitlyCleared = false;
  bool _hasDbEmitted = false;

  ConversationListController(
    this._repo, {
    ConversationMetadataService? metadataService,
  })  : _metadataService = metadataService ?? ConversationMetadataService(),
        super(const ConversationListState()) {
    _preloadCachedChats();
    _watchConversations();
  }

  Future<void> _preloadCachedChats() async {
    final cached = await RecentChatsCacheService.loadRecentConversations();
    if (!mounted || _hasDbEmitted || cached.isEmpty) return;
    final decorated = await _metadataService.applyMetadata(cached);
    if (!mounted || _hasDbEmitted) return;
    state = state.copyWith(
      conversations: decorated,
      activeConversationId: !_hasExplicitlyCleared && decorated.isNotEmpty
          ? (state.activeConversationId ?? decorated.first.id)
          : state.activeConversationId,
      isLoading: false,
    );
  }

  void _watchConversations() {
    _sub = _repo.watchConversations().listen(
      (convs) async {
        _hasDbEmitted = true;
        final decorated = await _metadataService.applyMetadata(convs);
        await RecentChatsCacheService.saveRecentConversations(decorated);

        final currentActive = state.activeConversationId;
        String? newActiveId = currentActive;

        // Auto-restore latest conversation on load if none selected and user hasn't explicitly clicked New Chat
        if (newActiveId == null && !_hasExplicitlyCleared && decorated.isNotEmpty) {
          newActiveId = decorated.first.id;
        } else if (newActiveId != null && !decorated.any((c) => c.id == newActiveId)) {
          // If active conversation was deleted, fall back to first or null
          newActiveId = decorated.isNotEmpty ? decorated.first.id : null;
        }

        if (mounted) {
          state = state.copyWith(
            conversations: decorated,
            activeConversationId: newActiveId,
            isLoading: false,
          );
        }
      },
      onError: (_) async {
        final cached = await RecentChatsCacheService.loadRecentConversations();
        if (!mounted) return;
        state = state.copyWith(
          conversations: cached.isNotEmpty ? cached : state.conversations,
          isLoading: false,
        );
      },
    );
  }

  /// Creates a new conversation and returns its id.
  Future<String> newConversation() async {
    _hasExplicitlyCleared = false;
    final id = await _repo.createConversation();
    state = state.copyWith(activeConversationId: id);
    return id;
  }

  void selectConversation(String id) {
    _hasExplicitlyCleared = false;
    state = state.copyWith(activeConversationId: id);
  }

  void clearSelection() {
    _hasExplicitlyCleared = true;
    state = state.copyWith(clearActiveId: true);
  }

  Future<void> renameConversation(String id, String newTitle) async {
    if (newTitle.trim().isEmpty) return;
    await _repo.updateTitle(id, newTitle.trim());
  }

  Future<void> deleteConversation(String id) async {
    await _repo.deleteConversation(id);
    if (state.activeConversationId == id) {
      state = state.copyWith(clearActiveId: true);
    }
  }

  Future<void> togglePin(String id) async {
    await _metadataService.togglePin(id);
    final updated = await _metadataService.applyMetadata(state.conversations);
    state = state.copyWith(conversations: updated);
  }

  Future<void> setFolder(String id, String? folder) async {
    await _metadataService.setFolder(id, folder);
    final updated = await _metadataService.applyMetadata(state.conversations);
    state = state.copyWith(conversations: updated);
  }

  Future<void> setTags(String id, List<String> tags) async {
    await _metadataService.setTags(id, tags);
    final updated = await _metadataService.applyMetadata(state.conversations);
    state = state.copyWith(conversations: updated);
  }

  void setFilterFolder(String? folder) {
    if (folder == null) {
      state = state.copyWith(clearFolder: true);
    } else {
      state = state.copyWith(selectedFolder: folder);
    }
  }

  void setFilterTag(String? tag) {
    if (tag == null) {
      state = state.copyWith(clearTag: true);
    } else {
      state = state.copyWith(selectedTag: tag);
    }
  }

  void clearFilters() {
    state = state.copyWith(clearFolder: true, clearTag: true, searchQuery: '');
  }

  void search(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void clearSearch() {
    state = state.copyWith(searchQuery: '');
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

final conversationListControllerProvider = StateNotifierProvider<
    ConversationListController, ConversationListState>(
  (ref) {
    final repo = ref.watch(conversationRepositoryProvider);
    final meta = ref.watch(conversationMetadataServiceProvider);
    return ConversationListController(repo, metadataService: meta);
  },
);
