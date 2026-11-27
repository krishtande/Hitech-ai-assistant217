import 'package:intl/intl.dart';
import 'package:hitech/core/localization/language_service.dart';

/// Draft parsed from natural language (Hindi, Hinglish, English) awaiting user confirmation/edit.
class SmartReminderDraft {
  final String id;
  final String title;
  final DateTime scheduledAt;
  final String priority;
  final String originalText;
  final DetectedLanguage detectedLanguage;

  const SmartReminderDraft({
    required this.id,
    required this.title,
    required this.scheduledAt,
    this.priority = 'High',
    required this.originalText,
    this.detectedLanguage = DetectedLanguage.english,
  });

  SmartReminderDraft copyWith({
    String? id,
    String? title,
    DateTime? scheduledAt,
    String? priority,
    String? originalText,
    DetectedLanguage? detectedLanguage,
  }) {
    return SmartReminderDraft(
      id: id ?? this.id,
      title: title ?? this.title,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      priority: priority ?? this.priority,
      originalText: originalText ?? this.originalText,
      detectedLanguage: detectedLanguage ?? this.detectedLanguage,
    );
  }

  /// Human-friendly date display (e.g. "Today", "Tomorrow", or "Mon, 30 Nov").
  String formattedDate([DateTime? referenceNow]) {
    final now = referenceNow ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(scheduledAt.year, scheduledAt.month, scheduledAt.day);
    final diffDays = target.difference(today).inDays;
    if (diffDays == 0) return 'Today';
    if (diffDays == 1) return 'Tomorrow';
    return DateFormat('EEE, d MMM yyyy').format(scheduledAt);
  }

  /// Formatted clock time (e.g. "5:00 PM").
  String get formattedTime => DateFormat('h:mm a').format(scheduledAt);

  /// Compact dueTime string saved directly into Pending Tasks / Briefing.
  String toDueTimeLabel([DateTime? referenceNow]) {
    final now = referenceNow ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(scheduledAt.year, scheduledAt.month, scheduledAt.day);
    final diffDays = target.difference(today).inDays;
    if (diffDays == 0) return 'Today, $formattedTime';
    if (diffDays == 1) return 'Tomorrow, $formattedTime';
    return '${DateFormat('d MMM').format(scheduledAt)}, $formattedTime';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'scheduledAt': scheduledAt.toIso8601String(),
        'priority': priority,
        'originalText': originalText,
        'detectedLanguage': detectedLanguage.name,
      };

  factory SmartReminderDraft.fromJson(Map<String, dynamic> json) {
    final langName = json['detectedLanguage'] as String?;
    final lang = DetectedLanguage.values.firstWhere(
      (v) => v.name == langName,
      orElse: () => DetectedLanguage.english,
    );
    return SmartReminderDraft(
      id: json['id'] as String? ?? 'rem-${DateTime.now().millisecondsSinceEpoch}',
      title: json['title'] as String? ?? 'Reminder',
      scheduledAt: DateTime.tryParse(json['scheduledAt'] as String? ?? '') ?? DateTime.now(),
      priority: json['priority'] as String? ?? 'High',
      originalText: json['originalText'] as String? ?? '',
      detectedLanguage: lang,
    );
  }
}

