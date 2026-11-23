import 'package:flutter/foundation.dart';

/// Reusable executive prompt template with variable substitution
@immutable
class PromptTemplate {
  final String id;
  final String title;
  final String description;
  final String templateText;
  final String category; // 'Strategy', 'Finance', 'Leadership', 'Operations', 'Custom'
  final bool isPinned;
  final DateTime createdAt;

  const PromptTemplate({
    required this.id,
    required this.title,
    required this.description,
    required this.templateText,
    this.category = 'Strategy',
    this.isPinned = false,
    required this.createdAt,
  });

  /// Extracts variable placeholders formatted like {topic}, {audience}, {tone}
  List<String> get variables {
    final matches = RegExp(r'\{([a-zA-Z0-9_]+)\}').allMatches(templateText);
    final set = <String>{};
    for (final m in matches) {
      final name = m.group(1);
      if (name != null && name.isNotEmpty) {
        set.add(name);
      }
    }
    return set.toList();
  }

  /// Replaces placeholders with user-supplied values
  String substitute(Map<String, String> values) {
    var result = templateText;
    for (final entry in values.entries) {
      result = result.replaceAll('{${entry.key}}', entry.value);
    }
    return result;
  }

  PromptTemplate copyWith({
    String? id,
    String? title,
    String? description,
    String? templateText,
    String? category,
    bool? isPinned,
    DateTime? createdAt,
  }) {
    return PromptTemplate(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      templateText: templateText ?? this.templateText,
      category: category ?? this.category,
      isPinned: isPinned ?? this.isPinned,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'templateText': templateText,
        'category': category,
        'isPinned': isPinned,
        'createdAt': createdAt.toIso8601String(),
      };

  factory PromptTemplate.fromJson(Map<String, dynamic> json) {
    return PromptTemplate(
      id: json['id'] as String? ?? 'template-${DateTime.now().millisecondsSinceEpoch}',
      title: json['title'] as String? ?? 'Untitled Template',
      description: json['description'] as String? ?? '',
      templateText: json['templateText'] as String? ?? '',
      category: json['category'] as String? ?? 'Custom',
      isPinned: json['isPinned'] as bool? ?? false,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}
