import 'package:flutter/foundation.dart';
import 'package:hitech/models/conversation.dart';

/// State for the conversation history list panel / drawer
@immutable
class ConversationListState {
  final List<Conversation> conversations;
  final String? activeConversationId;
  final String searchQuery;
  final String? selectedFolder;
  final String? selectedTag;
  final bool isLoading;

  const ConversationListState({
    this.conversations = const [],
    this.activeConversationId,
    this.searchQuery = '',
    this.selectedFolder,
    this.selectedTag,
    this.isLoading = true,
  });

  List<Conversation> get filtered {
    var list = conversations;
    if (selectedFolder != null && selectedFolder!.isNotEmpty) {
      list = list.where((c) => c.folder == selectedFolder).toList();
    }
    if (selectedTag != null && selectedTag!.isNotEmpty) {
      list = list.where((c) => c.tags.contains(selectedTag)).toList();
    }
    if (searchQuery.isNotEmpty) {
      final q = searchQuery.toLowerCase();
      list = list.where((c) => c.title.toLowerCase().contains(q)).toList();
    }
    return list;
  }

  List<Conversation> get pinned => filtered.where((c) => c.isPinned).toList();
  List<Conversation> get unpinned => filtered.where((c) => !c.isPinned).toList();

  Set<String> get allFolders {
    final set = <String>{};
    for (final c in conversations) {
      if (c.folder != null && c.folder!.trim().isNotEmpty) {
        set.add(c.folder!.trim());
      }
    }
    return set;
  }

  Set<String> get allTags {
    final set = <String>{};
    for (final c in conversations) {
      for (final t in c.tags) {
        if (t.trim().isNotEmpty) {
          set.add(t.trim());
        }
      }
    }
    return set;
  }

  ConversationListState copyWith({
    List<Conversation>? conversations,
    String? activeConversationId,
    String? searchQuery,
    String? selectedFolder,
    String? selectedTag,
    bool? isLoading,
    bool clearActiveId = false,
    bool clearFolder = false,
    bool clearTag = false,
  }) {
    return ConversationListState(
      conversations: conversations ?? this.conversations,
      activeConversationId: clearActiveId
          ? null
          : activeConversationId ?? this.activeConversationId,
      searchQuery: searchQuery ?? this.searchQuery,
      selectedFolder: clearFolder ? null : (selectedFolder ?? this.selectedFolder),
      selectedTag: clearTag ? null : (selectedTag ?? this.selectedTag),
      isLoading: isLoading ?? this.isLoading,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ConversationListState &&
          runtimeType == other.runtimeType &&
          listEquals(conversations, other.conversations) &&
          activeConversationId == other.activeConversationId &&
          searchQuery == other.searchQuery &&
          selectedFolder == other.selectedFolder &&
          selectedTag == other.selectedTag &&
          isLoading == other.isLoading;

  @override
  int get hashCode => Object.hash(
        conversations,
        activeConversationId,
        searchQuery,
        selectedFolder,
        selectedTag,
        isLoading,
      );
}
