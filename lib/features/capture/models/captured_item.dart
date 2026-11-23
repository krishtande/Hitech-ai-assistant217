import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

/// Origin source of captured content
enum CaptureSource {
  clipboard('Clipboard', '📋', '[Captured via Clipboard]'),
  shareSheet('Share Sheet', '📲', '[Captured via Share Sheet]'),
  quickAsk('Quick Ask', '⚡', '[Captured via Quick Ask]'),
  widget('Smart Widget', '📱', '[Captured via Home Widget]'),
  manual('Executive Scratchpad', '✍️', '[Captured via Scratchpad]');

  final String label;
  final String icon;
  final String attributionTag;
  const CaptureSource(this.label, this.icon, this.attributionTag);
}

/// An immutable item captured from clipboard, share sheet, or widget
@immutable
class CapturedItem {
  final String id;
  final String text;
  final CaptureSource source;
  final DateTime timestamp;
  final String? url;
  final Map<String, dynamic> metadata;
  final List<String> tags;

  const CapturedItem({
    required this.id,
    required this.text,
    required this.source,
    required this.timestamp,
    this.url,
    this.metadata = const {},
    this.tags = const [],
  });

  /// Formats an attribution header with timestamp
  String get attributionHeader {
    final formattedTime = DateFormat('MMM d, yyyy · h:mm a').format(timestamp);
    return '${source.icon} ${source.label} · $formattedTime';
  }

  /// Builds prompt augmentation for AI chat synthesis
  String toAugmentedPrompt({String? instruction}) {
    final customPrompt = instruction?.trim().isNotEmpty == true
        ? instruction!.trim()
        : 'Please analyze this captured information, extract key strategic takeaways, and suggest concrete next steps.';

    return '''${source.attributionTag} ($attributionHeader)
> ${text.replaceAll('\n', '\n> ')}

$customPrompt''';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'source': source.name,
        'timestamp': timestamp.toIso8601String(),
        'url': url,
        'metadata': metadata,
        'tags': tags,
      };

  factory CapturedItem.fromJson(Map<String, dynamic> json) {
    return CapturedItem(
      id: json['id'] as String? ?? 'cap-${DateTime.now().millisecondsSinceEpoch}',
      text: json['text'] as String? ?? '',
      source: CaptureSource.values.firstWhere(
        (s) => s.name == json['source'],
        orElse: () => CaptureSource.clipboard,
      ),
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'] as String) ?? DateTime.now()
          : DateTime.now(),
      url: json['url'] as String?,
      metadata: json['metadata'] as Map<String, dynamic>? ?? const {},
      tags: (json['tags'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const [],
    );
  }

  CapturedItem copyWith({
    String? id,
    String? text,
    CaptureSource? source,
    DateTime? timestamp,
    String? url,
    Map<String, dynamic>? metadata,
    List<String>? tags,
  }) {
    return CapturedItem(
      id: id ?? this.id,
      text: text ?? this.text,
      source: source ?? this.source,
      timestamp: timestamp ?? this.timestamp,
      url: url ?? this.url,
      metadata: metadata ?? this.metadata,
      tags: tags ?? this.tags,
    );
  }
}
