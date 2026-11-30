import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:hitech/features/screen_help/models/redaction_rect.dart';

/// Encapsulates a desktop screen snapshot and its privacy & redaction state
class ScreenCapturePayload {
  final String id;
  final Uint8List rawImageBytes;
  final Uint8List? processedImageBytes;
  final int width;
  final int height;
  final Rect normalizedCrop; // 0.0 to 1.0; defaults to full image
  final List<RedactionRect> redactions;
  final DateTime timestamp;
  final String userInstruction;
  final Map<String, dynamic> metadata;

  const ScreenCapturePayload({
    required this.id,
    required this.rawImageBytes,
    this.processedImageBytes,
    required this.width,
    required this.height,
    this.normalizedCrop = const Rect.fromLTWH(0.0, 0.0, 1.0, 1.0),
    this.redactions = const [],
    required this.timestamp,
    this.userInstruction = 'Analyze this screen and provide an executive summary.',
    this.metadata = const {},
  });

  /// Check whether any region was cropped away
  bool get isCropped =>
      normalizedCrop.left > 0.001 ||
      normalizedCrop.top > 0.001 ||
      normalizedCrop.width < 0.999 ||
      normalizedCrop.height < 0.999;

  /// Check whether any privacy redactions were applied
  bool get hasRedactions => redactions.isNotEmpty;

  /// Formatted prompt for AI Vision reasoning
  String toAugmentedPrompt({String? customInstruction}) {
    final instruction = customInstruction ?? userInstruction;
    final formatter = DateFormat('MMM d, yyyy · h:mm a');
    final formattedDate = formatter.format(timestamp);

    final redactionNotice = hasRedactions
        ? ' [🔒 ${redactions.length} Sensitive Region(s) Redacted On-Device]'
        : '';
    final cropNotice = isCropped ? ' [✂️ Region Cropped by User]' : '';

    return '''
[Desktop Screen Capture · $formattedDate]$redactionNotice$cropNotice

Executive Directive:
$instruction

Instructions for AI Vision Analysis:
- Deliver an executive Bottom-Line-Up-Front (BLUF) summary first.
- Note any visible errors, alerts, metrics, or notable user interface elements.
- Maintain utmost precision. Do not speculate on redacted areas marked with [REDACTED].
'''.trim();
  }

  ScreenCapturePayload copyWith({
    String? id,
    Uint8List? rawImageBytes,
    Uint8List? processedImageBytes,
    int? width,
    int? height,
    Rect? normalizedCrop,
    List<RedactionRect>? redactions,
    DateTime? timestamp,
    String? userInstruction,
    Map<String, dynamic>? metadata,
  }) {
    return ScreenCapturePayload(
      id: id ?? this.id,
      rawImageBytes: rawImageBytes ?? this.rawImageBytes,
      processedImageBytes: processedImageBytes ?? this.processedImageBytes,
      width: width ?? this.width,
      height: height ?? this.height,
      normalizedCrop: normalizedCrop ?? this.normalizedCrop,
      redactions: redactions ?? this.redactions,
      timestamp: timestamp ?? this.timestamp,
      userInstruction: userInstruction ?? this.userInstruction,
      metadata: metadata ?? this.metadata,
    );
  }
}
