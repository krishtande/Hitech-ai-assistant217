import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:hitech/features/capture/models/captured_item.dart';

final captureServiceProvider = Provider<CaptureService>((ref) {
  return CaptureService();
});

/// Service managing universal capture from clipboard, share sheets, and quick modals
class CaptureService {
  static const String _storageKey = 'hitech_captured_items_v1';
  static const _uuid = Uuid();

  /// Reads current text from the system clipboard and wraps it as a CapturedItem
  Future<CapturedItem?> readClipboard() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text?.trim();
      if (text == null || text.isEmpty) return null;

      final item = CapturedItem(
        id: _uuid.v4(),
        text: text,
        source: CaptureSource.clipboard,
        timestamp: DateTime.now(),
      );

      await saveCapturedItem(item);
      return item;
    } catch (_) {
      return null;
    }
  }

  /// Creates a CapturedItem from external share intent
  Future<CapturedItem> createFromShareSheet({
    required String text,
    String? url,
    Map<String, dynamic>? metadata,
  }) async {
    final item = CapturedItem(
      id: _uuid.v4(),
      text: text.trim(),
      source: CaptureSource.shareSheet,
      timestamp: DateTime.now(),
      url: url,
      metadata: metadata ?? const {},
    );

    await saveCapturedItem(item);
    return item;
  }

  /// Creates a CapturedItem from executive quick ask
  Future<CapturedItem> createFromQuickAsk(String text) async {
    final item = CapturedItem(
      id: _uuid.v4(),
      text: text.trim(),
      source: CaptureSource.quickAsk,
      timestamp: DateTime.now(),
    );

    await saveCapturedItem(item);
    return item;
  }

  /// Creates a manual scratchpad capture
  Future<CapturedItem> createManualCapture(
    String text, {
    CaptureSource source = CaptureSource.manual,
    List<String>? tags,
  }) async {
    final item = CapturedItem(
      id: _uuid.v4(),
      text: text.trim(),
      source: source,
      timestamp: DateTime.now(),
      tags: tags ?? const [],
    );

    await saveCapturedItem(item);
    return item;
  }

  /// Persists a captured item to recent capture storage (capped at 50 items)
  Future<void> saveCapturedItem(CapturedItem item) async {
    try {
      final list = await getRecentCaptures();
      list.removeWhere((i) => i.id == item.id || (i.text == item.text && i.source == item.source));
      list.insert(0, item);

      final trimmed = list.take(50).toList();
      final prefs = await SharedPreferences.getInstance();
      final data = trimmed.map((i) => i.toJson()).toList();
      await prefs.setString(_storageKey, jsonEncode(data));
    } catch (_) {}
  }

  /// Retrieves list of recent captures
  Future<List<CapturedItem>> getRecentCaptures() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.trim().isEmpty) return [];

      final dynamic decoded = jsonDecode(raw);
      if (decoded is! List) return [];

      return decoded
          .whereType<Map>()
          .map((item) => CapturedItem.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Deletes a specific captured item
  Future<void> deleteCapturedItem(String id) async {
    final list = await getRecentCaptures();
    list.removeWhere((i) => i.id == id);
    final prefs = await SharedPreferences.getInstance();
    final data = list.map((i) => i.toJson()).toList();
    await prefs.setString(_storageKey, jsonEncode(data));
  }

  /// Clears all recent captures
  Future<void> clearCaptureHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }
}
