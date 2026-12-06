import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/models/chat_message.dart';

/// Persists grounded web `ChatSource` chips keyed by non-vault message ID.
class MessageSourcesCache {
  MessageSourcesCache._();

  static const String _kSourcesKey = 'hitech_message_sources_v1';
  static const int _maxStoredEntries = 200;

  static Future<Map<String, List<ChatSource>>> loadAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kSourcesKey);
      if (raw == null || raw.trim().isEmpty) return const {};
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};
      final result = <String, List<ChatSource>>{};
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
    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = Map<String, List<ChatSource>>.from(await loadAll());
      existing[messageId] = sources;
      while (existing.length > _maxStoredEntries) {
        existing.remove(existing.keys.first);
      }
      final serialized = existing.map(
        (k, v) => MapEntry(k, v.map((s) => s.toJson()).toList()),
      );
      await prefs.setString(_kSourcesKey, jsonEncode(serialized));
    } catch (_) {}
  }

  static Future<void> removeForMessage(String messageId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = Map<String, List<ChatSource>>.from(await loadAll());
      if (existing.remove(messageId) != null) {
        final serialized = existing.map(
          (k, v) => MapEntry(k, v.map((s) => s.toJson()).toList()),
        );
        await prefs.setString(_kSourcesKey, jsonEncode(serialized));
      }
    } catch (_) {}
  }

  static Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kSourcesKey);
    } catch (_) {}
  }
}
