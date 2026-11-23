import 'package:flutter/foundation.dart';

/// The role of a message participant in a conversation
enum MessageRole { user, assistant }

/// The processing status of a message
enum MessageStatus { sending, streaming, done, error }

/// Immutable domain model for a single chat message
@immutable
class ChatMessage {
  final String id;
  final MessageRole role;
  final String text;
  final DateTime createdAt;
  final MessageStatus status;
  final String? memoryUsed;

  const ChatMessage({
    required this.id,
    required this.role,
    required this.text,
    required this.createdAt,
    required this.status,
    this.memoryUsed,
  });

  bool get isUser => role == MessageRole.user;

  ChatMessage copyWith({
    String? id,
    MessageRole? role,
    String? text,
    DateTime? createdAt,
    MessageStatus? status,
    String? memoryUsed,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      role: role ?? this.role,
      text: text ?? this.text,
      createdAt: createdAt ?? this.createdAt,
      status: status ?? this.status,
      memoryUsed: memoryUsed ?? this.memoryUsed,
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
