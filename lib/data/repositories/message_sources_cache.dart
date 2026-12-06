import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/models/chat_message.dart';

/// Persisted reply metadata (model badge, live search / offline flags, and sources).
class MessageMetaEntry {
  final String? modelName;
  final bool isLiveSearch;
  final bool isOffline;
  final List<ChatSource> sources;

  const MessageMetaEntry({
    this.modelName,
    this.isLiveSearch = false,
    this.isOffline = false,
    this.sources = const [],
  });

  Map<String, dynamic> toJson() => {
        if (modelName != null && modelName!.isNotEmpty) 'modelName': modelName,
        if (isLiveSearch) 'isLiveSearch': true,
        if (isOffline) 'isOffline': true,
        if (sources.isNotEmpty)
          'sources': sources.map((s) => s.toJson()).toList(),
      };

  factory MessageMetaEntry.fromJson(Map<String, dynamic> json) {
    final rawSources = json['sources'] as List<dynamic>? ?? const [];
    return MessageMetaEntry(
      modelName: json['modelName']?.toString(),
      isLiveSearch: json['isLiveSearch'] == true,
      isOffline: json['isOffline'] == true,
      sources: rawSources
          .whereType<Map>()
          .map((s) => ChatSource.fromJson(Map<String, dynamic>.from(s)))
          .where((s) => s.url.isNotEmpty)
          .toList(growable: false),
    );
  }
}

/// Persists grounded web `ChatSource` chips and reply model metadata keyed by non-vault message ID.
class MessageSourcesCache {
  MessageSourcesCache._();

  static const String _kSourcesKey = 'hitech_message_sources_v1';
  static const String _kMetaKey = 'hitech_message_meta_v2';
  static const int _maxStoredEntries = 200;

  static Future<Map<String, List<ChatSource>>> loadAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final result = <String, List<ChatSource>>{};

      final legacyRaw = prefs.getString(_kSourcesKey);
      if (legacyRaw != null && legacyRaw.trim().isNotEmpty) {
        final decoded = jsonDecode(legacyRaw);
        if (decoded is Map) {
          decoded.forEach((key, value) {
            if (value is List) {
              final sources = value
                  .whereType<Map>()
                  .map((s) => ChatSource.fromJson(Map<String, dynamic>.from(s)))
                  .where((s) => s.url.isNotEmpty)
                  .toList(growable: false);
              if (sources.isNotEmpty) {
                result[key.toString()] = sources;
              }
            }
          });
        }
      }

      final metaMap = await loadAllMeta();
      metaMap.forEach((key, entry) {
        if (entry.sources.isNotEmpty) {
          result[key] = entry.sources;
        }
      });

      return result;
    } catch (_) {
      return const {};
    }
  }

  static Future<Map<String, MessageMetaEntry>> loadAllMeta() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final result = <String, MessageMetaEntry>{};

      final legacyRaw = prefs.getString(_kSourcesKey);
      if (legacyRaw != null && legacyRaw.trim().isNotEmpty) {
        final legacyDecoded = jsonDecode(legacyRaw);
        if (legacyDecoded is Map) {
          legacyDecoded.forEach((key, value) {
            if (value is List) {
              final sources = value
                  .whereType<Map>()
                  .map((s) => ChatSource.fromJson(Map<String, dynamic>.from(s)))
                  .where((s) => s.url.isNotEmpty)
                  .toList(growable: false);
              if (sources.isNotEmpty) {
                result[key.toString()] = MessageMetaEntry(
                  isLiveSearch: true,
                  sources: sources,
                );
              }
            }
          });
        }
      }

      final rawMeta = prefs.getString(_kMetaKey);
      if (rawMeta != null && rawMeta.trim().isNotEmpty) {
        final decoded = jsonDecode(rawMeta);
        if (decoded is Map) {
          decoded.forEach((key, value) {
            if (value is Map) {
              result[key.toString()] = MessageMetaEntry.fromJson(
                Map<String, dynamic>.from(value),
              );
            }
          });
        }
      }
      return result;
    } catch (_) {
      return const {};
    }
  }

  static Future<void> saveForMessage(
    String messageId,
    List<ChatSource> sources,
  ) async {
    if (sources.isEmpty) return;
    final meta = await loadAllMeta();
    final existing = meta[messageId];
    await saveMetaForMessage(
      messageId,
      MessageMetaEntry(
        modelName: existing?.modelName,
        isLiveSearch: existing?.isLiveSearch ?? true,
        isOffline: existing?.isOffline ?? false,
        sources: sources,
      ),
    );
  }

  static Future<void> saveMetaForMessage(
    String messageId,
    MessageMetaEntry entry,
  ) async {
    if (entry.sources.isEmpty &&
        (entry.modelName == null || entry.modelName!.isEmpty) &&
        !entry.isLiveSearch &&
        !entry.isOffline) {
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = Map<String, MessageMetaEntry>.from(await loadAllMeta());
      existing[messageId] = entry;
      while (existing.length > _maxStoredEntries) {
        existing.remove(existing.keys.first);
      }
      final serialized = existing.map((k, v) => MapEntry(k, v.toJson()));
      await prefs.setString(_kMetaKey, jsonEncode(serialized));
    } catch (_) {}
  }

  static Future<void> removeForMessage(String messageId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final existingMeta = Map<String, MessageMetaEntry>.from(await loadAllMeta());
      if (existingMeta.remove(messageId) != null) {
        final serialized = existingMeta.map((k, v) => MapEntry(k, v.toJson()));
        await prefs.setString(_kMetaKey, jsonEncode(serialized));
      }
      final legacyRaw = prefs.getString(_kSourcesKey);
      if (legacyRaw != null && legacyRaw.trim().isNotEmpty) {
        final decoded = jsonDecode(legacyRaw);
        if (decoded is Map && decoded.remove(messageId) != null) {
          await prefs.setString(_kSourcesKey, jsonEncode(decoded));
        }
      }
    } catch (_) {}
  }

  static Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kSourcesKey);
      await prefs.remove(_kMetaKey);
    } catch (_) {}
  }
}
