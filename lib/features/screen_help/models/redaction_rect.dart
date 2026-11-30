import 'package:material_ui/material_ui.dart';

/// Represents a redaction area drawn over a screen capture to conceal sensitive data.
/// Uses normalized coordinates (0.0 to 1.0) so it scales perfectly across preview and render resolutions.
class RedactionRect {
  final String id;
  final double left;
  final double top;
  final double width;
  final double height;
  final String label;
  final bool isBlur; // true for blur, false for solid noir blackout

  const RedactionRect({
    required this.id,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    this.label = 'REDACTED',
    this.isBlur = false,
  });

  /// Factory from standard pixel Rect given an image size
  factory RedactionRect.fromPixelRect({
    required String id,
    required Rect pixelRect,
    required Size imageSize,
    String label = 'REDACTED',
    bool isBlur = false,
  }) {
    final w = imageSize.width > 0 ? imageSize.width : 1.0;
    final h = imageSize.height > 0 ? imageSize.height : 1.0;
    return RedactionRect(
      id: id,
      left: (pixelRect.left / w).clamp(0.0, 1.0),
      top: (pixelRect.top / h).clamp(0.0, 1.0),
      width: (pixelRect.width / w).clamp(0.0, 1.0),
      height: (pixelRect.height / h).clamp(0.0, 1.0),
      label: label,
      isBlur: isBlur,
    );
  }

  /// Converts normalized coordinates back to a pixel Rect
  Rect toPixelRect(Size imageSize) {
    return Rect.fromLTWH(
      left * imageSize.width,
      top * imageSize.height,
      width * imageSize.width,
      height * imageSize.height,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'left': left,
      'top': top,
      'width': width,
      'height': height,
      'label': label,
      'isBlur': isBlur,
    };
  }

  factory RedactionRect.fromJson(Map<String, dynamic> json) {
    return RedactionRect(
      id: json['id'] as String? ?? '',
      left: (json['left'] as num?)?.toDouble() ?? 0.0,
      top: (json['top'] as num?)?.toDouble() ?? 0.0,
      width: (json['width'] as num?)?.toDouble() ?? 0.0,
      height: (json['height'] as num?)?.toDouble() ?? 0.0,
      label: json['label'] as String? ?? 'REDACTED',
      isBlur: json['isBlur'] as bool? ?? false,
    );
  }

  RedactionRect copyWith({
    String? id,
    double? left,
    double? top,
    double? width,
    double? height,
    String? label,
    bool? isBlur,
  }) {
    return RedactionRect(
      id: id ?? this.id,
      left: left ?? this.left,
      top: top ?? this.top,
      width: width ?? this.width,
      height: height ?? this.height,
      label: label ?? this.label,
      isBlur: isBlur ?? this.isBlur,
    );
  }
}
