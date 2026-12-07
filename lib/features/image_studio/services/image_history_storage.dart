import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/features/image_studio/services/image_generator_service.dart';
import 'package:hitech/features/image_studio/services/image_history_file_store.dart';
import 'package:hitech/features/image_studio/state/image_studio_models.dart';

/// Persists generated Image Studio history items locally across sessions.
/// Uses local app-directory PNG files on native platforms and bounded base64 JSON fallback
/// when file IO is unavailable (Web / test sandboxes).
class ImageStudioHistoryStorage {
  static const String _prefsKey = 'hitech_image_studio_history_v1';
  static const int maxItems = 40;
  static const int _maxInlineBase64Bytes = 350 * 1024;

  Future<List<GeneratedImageItem>> loadAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.trim().isEmpty) return const [];

      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];

      final items = <GeneratedImageItem>[];
      for (final entry in decoded) {
        if (entry is! Map<String, dynamic>) continue;
        final id = entry['id']?.toString() ?? '';
        if (id.isEmpty) continue;

        Uint8List? bytes = await readHistoryImageFile(id);
        final inlineB64 = entry['bytes_b64']?.toString();
        if (bytes == null && inlineB64 != null && inlineB64.isNotEmpty) {
          try {
            bytes = base64Decode(inlineB64);
          } catch (_) {
            bytes = null;
          }
        }
        if (bytes == null || bytes.isEmpty) continue;

        items.add(
          GeneratedImageItem(
            id: id,
            prompt: entry['prompt']?.toString() ?? '',
            finalPrompt: entry['final_prompt']?.toString() ?? '',
            negativePrompt: entry['negative_prompt']?.toString() ?? '',
            style: AiImageStyle.fromApiKey(entry['style']?.toString() ?? 'photoreal'),
            aspectRatio: AiAspectRatio.fromApi(entry['aspect_ratio']?.toString() ?? '1:1'),
            seed: (entry['seed'] as num?)?.toInt() ?? 0,
            bytes: bytes,
            provider: entry['provider']?.toString() ?? 'unknown',
            model: entry['model']?.toString() ?? 'unknown',
            latencyMs: (entry['latency_ms'] as num?)?.toInt() ?? 0,
            cached: entry['cached'] == true,
            isMock: false,
            createdAt: DateTime.tryParse(entry['created_at']?.toString() ?? '') ?? DateTime.now(),
          ),
        );
      }
      return items;
    } catch (e) {
      debugPrint('[ImageStudioHistoryStorage] Load failed: $e');
      return const [];
    }
  }

  Future<void> saveItem(GeneratedImageItem item, List<GeneratedImageItem> currentList) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final trimmed = currentList.take(maxItems).toList();
      final dropped = currentList.length > maxItems ? currentList.sublist(maxItems) : <GeneratedImageItem>[];

      for (final old in dropped) {
        await deleteHistoryImageFile(old.id);
      }

      final wroteFile = await writeHistoryImageFile(item.id, item.bytes);
      final encodedList = <Map<String, dynamic>>[];
      for (final entry in trimmed) {
        String? inlineB64;
        if (!wroteFile || (entry.id != item.id && await readHistoryImageFile(entry.id) == null)) {
          if (entry.bytes.lengthInBytes <= _maxInlineBase64Bytes) {
            inlineB64 = base64Encode(entry.bytes);
          }
        }
        encodedList.add(entry.toMetadataJson(inlineBytesB64: inlineB64));
      }

      await prefs.setString(_prefsKey, jsonEncode(encodedList));
    } catch (e) {
      debugPrint('[ImageStudioHistoryStorage] Save failed: $e');
    }
  }

  Future<void> deleteItem(String id, List<GeneratedImageItem> remaining) async {
    await deleteHistoryImageFile(id);
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      final filtered = decoded
          .whereType<Map<String, dynamic>>()
          .where((e) => e['id']?.toString() != id)
          .toList();
      await prefs.setString(_prefsKey, jsonEncode(filtered));
    } catch (e) {
      debugPrint('[ImageStudioHistoryStorage] Delete failed: $e');
    }
  }

  Future<void> clearAll() async {
    await clearAllHistoryImageFiles();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefsKey);
    } catch (_) {}
  }
}
