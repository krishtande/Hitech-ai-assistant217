import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/models/chat_message.dart';
import 'package:hitech/models/conversation.dart';

/// Caches recent non-vault conversations and messages in SharedPreferences
/// so recent chat threads remain browsable offline.
/// Security invariant: Vault conversations (`isVault == true`) are strictly excluded.
class RecentChatsCacheService {
  RecentChatsCacheService._();

  static const String _kRecentChatsKey = 'hitech_recent_chats_cache_v1';
  static const int _maxCachedConversations = 15;
  static const int _maxMessagesPerConv = 30;

  static Future<void> saveRecentConversations(List<Conversation> conversations) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final filtered = conversations
          .where((c) => !c.isVault)
          .take(_maxCachedConversations)
          .map(_conversationToJson)
          .toList();
      await prefs.setString(_kRecentChatsKey, jsonEncode(filtered));
    } catch (_) {
      // Non-fatal cache write
    }
  }

  static Future<List<Conversation>> loadRecentConversations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kRecentChatsKey);
      if (raw == null || raw.trim().isEmpty) return const [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((item) => _conversationFromJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static Future<Conversation?> findCachedConversation(String id) async {
    final list = await loadRecentConversations();
    for (final c in list) {
      if (c.id == id) return c;
    }
    return null;
  }

  static Map<String, dynamic> _conversationToJson(Conversation c) {
    final tail = c.messages.length > _maxMessagesPerConv
        ? c.messages.sublist(c.messages.length - _maxMessagesPerConv)
        : c.messages;
    return {
      'id': c.id,
      'title': c.title,
      'createdAt': c.createdAt.toIso8601String(),
      'updatedAt': c.updatedAt.toIso8601String(),
      'isPinned': c.isPinned,
      'folder': c.folder,
      'tags': c.tags,
      'messages': tail
          .map((m) => {
                'id': m.id,
                'role': m.role.name,
                'text': m.text,
                'createdAt': m.createdAt.toIso8601String(),
                'status': m.status.name,
                'memoryUsed': m.memoryUsed,
                'sources': m.sources.map((s) => s.toJson()).toList(),
                if (m.modelName != null) 'modelName': m.modelName,
                if (m.isLiveSearch) 'isLiveSearch': true,
                if (m.isOffline) 'isOffline': true,
              })
          .toList(),
    };
  }

  static Conversation _conversationFromJson(Map<String, dynamic> map) {
    final msgsRaw = map['messages'] as List<dynamic>? ?? const [];
    return Conversation(
      id: map['id'] as String? ?? '',
      title: map['title'] as String? ?? 'Cached Chat',
      createdAt:
          DateTime.tryParse(map['createdAt'] as String? ?? '') ?? DateTime.now(),
      updatedAt:
          DateTime.tryParse(map['updatedAt'] as String? ?? '') ?? DateTime.now(),
      isVault: false,
      isPinned: map['isPinned'] as bool? ?? false,
      folder: map['folder'] as String?,
      tags: List<String>.from(map['tags'] as List<dynamic>? ?? const []),
      messages: msgsRaw.map((raw) {
        final m = raw as Map<String, dynamic>;
        final roleName = m['role'] as String? ?? 'user';
        final statusName = m['status'] as String? ?? 'done';
        final sourcesRaw = m['sources'] as List<dynamic>? ?? const [];
        return ChatMessage(
          id: m['id'] as String? ?? '',
          role: MessageRole.values.where((r) => r.name == roleName).firstOrNull ??
              MessageRole.user,
          text: m['text'] as String? ?? '',
          createdAt:
              DateTime.tryParse(m['createdAt'] as String? ?? '') ?? DateTime.now(),
          status:
              MessageStatus.values.where((s) => s.name == statusName).firstOrNull ??
                  MessageStatus.done,
          memoryUsed: m['memoryUsed'] as String?,
          sources: sourcesRaw
              .whereType<Map>()
              .map((s) => ChatSource.fromJson(Map<String, dynamic>.from(s)))
              .where((s) => s.url.isNotEmpty)
              .toList(growable: false),
          modelName: m['modelName']?.toString(),
          isLiveSearch: m['isLiveSearch'] == true,
          isOffline: m['isOffline'] == true,
        );
      }).toList(),
    );
  }
}
