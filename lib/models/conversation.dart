import 'package:flutter/foundation.dart';
import 'package:hitech/models/chat_message.dart';

/// Immutable domain model for a conversation (a thread of messages)
@immutable
class Conversation {
  final String id;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<ChatMessage> messages;
  final bool isVault;
  final bool isPinned;
  final String? folder;
  final List<String> tags;

  const Conversation({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    this.messages = const [],
    this.isVault = false,
    this.isPinned = false,
    this.folder,
    this.tags = const [],
  });

  Conversation copyWith({
    String? id,
    String? title,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<ChatMessage>? messages,
    bool? isVault,
    bool? isPinned,
    String? folder,
    List<String>? tags,
  }) {
    return Conversation(
      id: id ?? this.id,
      title: title ?? this.title,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      messages: messages ?? this.messages,
      isVault: isVault ?? this.isVault,
      isPinned: isPinned ?? this.isPinned,
      folder: folder ?? this.folder,
      tags: tags ?? this.tags,
    );
  }

  /// Returns the last message snippet for preview in history panel
  String get previewText {
    if (messages.isEmpty) return 'No messages yet';
    final last = messages.last;
    final text = last.text;
    return text.length > 80 ? '${text.substring(0, 80)}...' : text;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Conversation &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'Conversation(id: $id, title: $title, messages: ${messages.length})';
}
