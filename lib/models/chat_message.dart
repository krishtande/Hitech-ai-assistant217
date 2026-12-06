import 'dart:convert';
import 'package:flutter/foundation.dart';

/// The role of a message participant in a conversation
enum MessageRole { user, assistant }

/// The processing status of a message
enum MessageStatus { sending, streaming, done, error }

/// Verified web grounding source attached to an assistant answer.
@immutable
class ChatSource {
  final String title;
  final String url;

  const ChatSource({
    required this.title,
    required this.url,
  });

  factory ChatSource.fromJson(Map<String, dynamic> json) {
    final url = (json['url'] ?? json['uri'] ?? '').toString().trim();
    final title = (json['title'] ?? '').toString().trim();
    return ChatSource(
      title: title.isNotEmpty ? title : url,
      url: url,
    );
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'url': url,
      };

  static List<ChatSource> decodeList(String? rawJson) {
    if (rawJson == null || rawJson.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((e) => ChatSource.fromJson(Map<String, dynamic>.from(e)))
          .where((s) => s.url.isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  static String? encodeList(List<ChatSource> sources) {
    if (sources.isEmpty) return null;
    return jsonEncode(sources.map((s) => s.toJson()).toList());
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChatSource &&
          runtimeType == other.runtimeType &&
          title == other.title &&
          url == other.url;

  @override
  int get hashCode => Object.hash(title, url);
}

/// Immutable domain model for a single chat message
@immutable
class ChatMessage {
  final String id;
  final MessageRole role;
  final String text;
  final DateTime createdAt;
  final MessageStatus status;
  final String? memoryUsed;
  final List<ChatSource> sources;
  final String? modelName;
  final bool isLiveSearch;
  final bool isOffline;

  const ChatMessage({
    required this.id,
    required this.role,
    required this.text,
    required this.createdAt,
    required this.status,
    this.memoryUsed,
    this.sources = const [],
    this.modelName,
    this.isLiveSearch = false,
    this.isOffline = false,
  });

  bool get isUser => role == MessageRole.user;

  ChatMessage copyWith({
    String? id,
    MessageRole? role,
    String? text,
    DateTime? createdAt,
    MessageStatus? status,
    String? memoryUsed,
    List<ChatSource>? sources,
    String? modelName,
    bool? isLiveSearch,
    bool? isOffline,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      role: role ?? this.role,
      text: text ?? this.text,
      createdAt: createdAt ?? this.createdAt,
      status: status ?? this.status,
      memoryUsed: memoryUsed ?? this.memoryUsed,
      sources: sources ?? this.sources,
      modelName: modelName ?? this.modelName,
      isLiveSearch: isLiveSearch ?? this.isLiveSearch,
      isOffline: isOffline ?? this.isOffline,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChatMessage && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'ChatMessage(id: $id, role: $role, status: $status, text: ${text.length > 40 ? "${text.substring(0, 40)}..." : text})';
}
