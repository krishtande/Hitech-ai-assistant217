import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/models/conversation.dart';

final conversationMetadataServiceProvider = Provider<ConversationMetadataService>((ref) {
  return ConversationMetadataService();
});

/// Manages client-side conversation organization (pinning, folders, and tags)
class ConversationMetadataService {
  static const String _kKeyPinned = 'hitech_conv_pinned_ids';
  static const String _kKeyFolders = 'hitech_conv_folders_map';
  static const String _kKeyTags = 'hitech_conv_tags_map';

  Future<Set<String>> getPinnedIds() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_kKeyPinned) ?? [];
    return list.toSet();
  }

  Future<void> togglePin(String convId) async {
    final prefs = await SharedPreferences.getInstance();
    final set = (prefs.getStringList(_kKeyPinned) ?? []).toSet();
    if (set.contains(convId)) {
      set.remove(convId);
    } else {
      set.add(convId);
    }
    await prefs.setStringList(_kKeyPinned, set.toList());
  }

  Future<Map<String, String>> getFoldersMap() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kKeyFolders);
    if (raw == null) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {
      return {};
    }
  }

  Future<void> setFolder(String convId, String? folder) async {
    final prefs = await SharedPreferences.getInstance();
    final map = await getFoldersMap();
    if (folder == null || folder.trim().isEmpty) {
      map.remove(convId);
    } else {
      map[convId] = folder.trim();
    }
    await prefs.setString(_kKeyFolders, jsonEncode(map));
  }

  Future<Map<String, List<String>>> getTagsMap() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kKeyTags);
    if (raw == null) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) {
        final list = (v as List<dynamic>).map((e) => e.toString()).toList();
        return MapEntry(k, list);
      });
    } catch (_) {
      return {};
    }
  }

  Future<void> setTags(String convId, List<String> tags) async {
    final prefs = await SharedPreferences.getInstance();
    final map = await getTagsMap();
    if (tags.isEmpty) {
      map.remove(convId);
    } else {
      map[convId] = tags;
    }
    await prefs.setString(_kKeyTags, jsonEncode(map));
  }

  /// Decorates a raw conversation list with stored pinned, folder, and tag metadata
  Future<List<Conversation>> applyMetadata(List<Conversation> conversations) async {
    final pinned = await getPinnedIds();
    final folders = await getFoldersMap();
    final tags = await getTagsMap();

    final result = conversations.map((c) {
      return c.copyWith(
        isPinned: pinned.contains(c.id),
        folder: folders[c.id],
        tags: tags[c.id] ?? const [],
      );
    }).toList();

    // Sort: pinned first, then by updatedAt descending
    result.sort((a, b) {
      if (a.isPinned != b.isPinned) {
        return a.isPinned ? -1 : 1;
      }
      return b.updatedAt.compareTo(a.updatedAt);
    });

    return result;
  }
}
