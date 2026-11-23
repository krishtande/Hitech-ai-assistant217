import 'package:flutter/foundation.dart';

/// Representation of an instant on-device tool execution requiring 0 AI quota
@immutable
class LocalToolResult {
  final String toolName; // 'Executive Calculator', 'Unit & Bps Converter', 'Chronos Date/Time', 'Focus Sentinel Timer'
  final String icon;
  final String query;
  final String formattedAnswer;
  final String explanation;
  final Map<String, dynamic> metadata;
  final bool isInstant;

  const LocalToolResult({
    required this.toolName,
    required this.icon,
    required this.query,
    required this.formattedAnswer,
    required this.explanation,
    this.metadata = const {},
    this.isInstant = true,
  });

  String toMarkdown() {
    return '''### $icon $toolName
**Result**: `$formattedAnswer`

$explanation

*Executed 100% on-device · 0 AI quota consumed · Sovereign local math*''';
  }
}
