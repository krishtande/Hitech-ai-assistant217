import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/screen_help/models/redaction_rect.dart';

enum RedactionCanvasMode {
  redact,
  crop,
}

class ScreenRedactionCanvas extends StatefulWidget {
  final Uint8List imageBytes;
  final int originalWidth;
  final int originalHeight;
  final Rect normalizedCrop;
  final List<RedactionRect> redactions;
  final RedactionCanvasMode mode;
  final ValueChanged<Rect> onCropChanged;
  final ValueChanged<List<RedactionRect>> onRedactionsChanged;

  const ScreenRedactionCanvas({
    super.key,
    required this.imageBytes,
    required this.originalWidth,
    required this.originalHeight,
    required this.normalizedCrop,
    required this.redactions,
    required this.mode,
    required this.onCropChanged,
    required this.onRedactionsChanged,
  });

  @override
  State<ScreenRedactionCanvas> createState() => _ScreenRedactionCanvasState();
}

class _ScreenRedactionCanvasState extends State<ScreenRedactionCanvas> {
  static const _uuid = Uuid();
  Offset? _dragStart;
  Offset? _dragCurrent;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth;
        final availableHeight = constraints.maxHeight;

        // Calculate aspect ratio preserving dimensions
        final imageAspect = widget.originalWidth / widget.originalHeight;
        final containerAspect = availableWidth / availableHeight;

        double renderWidth;
        double renderHeight;

        if (containerAspect > imageAspect) {
          renderHeight = availableHeight;
          renderWidth = availableHeight * imageAspect;
        } else {
          renderWidth = availableWidth;
          renderHeight = availableWidth / imageAspect;
        }

        final renderSize = Size(renderWidth, renderHeight);

        return Center(
          child: SizedBox(
            width: renderWidth,
            height: renderHeight,
            child: GestureDetector(
              onPanStart: (details) {
                setState(() {
                  _dragStart = _clampToSize(details.localPosition, renderSize);
                  _dragCurrent = _dragStart;
                });
              },
              onPanUpdate: (details) {
                setState(() {
                  _dragCurrent = _clampToSize(details.localPosition, renderSize);
                });
              },
              onPanEnd: (details) {
                if (_dragStart != null && _dragCurrent != null) {
                  final rect = Rect.fromPoints(_dragStart!, _dragCurrent!);
                  if (rect.width > 8 && rect.height > 8) {
                    if (widget.mode == RedactionCanvasMode.crop) {
                      // Normalize to 0.0 .. 1.0
                      final normCrop = Rect.fromLTWH(
                        (rect.left / renderWidth).clamp(0.0, 1.0),
                        (rect.top / renderHeight).clamp(0.0, 1.0),
                        (rect.width / renderWidth).clamp(0.05, 1.0),
                        (rect.height / renderHeight).clamp(0.05, 1.0),
                      );
                      widget.onCropChanged(normCrop);
                    } else {
                      // Create new RedactionRect
                      final newRedaction = RedactionRect(
                        id: _uuid.v4(),
                        left: (rect.left / renderWidth).clamp(0.0, 1.0),
                        top: (rect.top / renderHeight).clamp(0.0, 1.0),
                        width: (rect.width / renderWidth).clamp(0.01, 1.0),
                        height: (rect.height / renderHeight).clamp(0.01, 1.0),
                        label: 'REDACTED',
                      );
                      widget.onRedactionsChanged([...widget.redactions, newRedaction]);
                    }
                  }
                }
                setState(() {
                  _dragStart = null;
                  _dragCurrent = null;
                });
              },
              child: CustomPaint(
                size: renderSize,
                painter: _RedactionPainter(
                  imageBytes: widget.imageBytes,
                  normalizedCrop: widget.normalizedCrop,
                  redactions: widget.redactions,
                  activeDragRect: (_dragStart != null && _dragCurrent != null)
                      ? Rect.fromPoints(_dragStart!, _dragCurrent!)
                      : null,
                  mode: widget.mode,
                ),
                child: Image.memory(
                  widget.imageBytes,
                  fit: BoxFit.contain,
                  width: renderWidth,
                  height: renderHeight,
                  gaplessPlayback: true,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Offset _clampToSize(Offset point, Size size) {
    return Offset(
      point.dx.clamp(0.0, size.width),
      point.dy.clamp(0.0, size.height),
    );
  }
}

class _RedactionPainter extends CustomPainter {
  final Uint8List imageBytes;
  final Rect normalizedCrop;
  final List<RedactionRect> redactions;
  final Rect? activeDragRect;
  final RedactionCanvasMode mode;

  _RedactionPainter({
    required this.imageBytes,
    required this.normalizedCrop,
    required this.redactions,
    required this.activeDragRect,
    required this.mode,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cropPixelRect = Rect.fromLTWH(
      normalizedCrop.left * size.width,
      normalizedCrop.top * size.height,
      normalizedCrop.width * size.width,
      normalizedCrop.height * size.height,
    );

    // 1. Scrim mask outside of crop region
    final bool hasCustomCrop = normalizedCrop.left > 0.001 ||
        normalizedCrop.top > 0.001 ||
        normalizedCrop.width < 0.999 ||
        normalizedCrop.height < 0.999;

    if (hasCustomCrop) {
      final scrimPaint = Paint()
        ..color = Colors.black.withValues(alpha: 0.65)
        ..style = PaintingStyle.fill;

      // Top scrim
      canvas.drawRect(Rect.fromLTRB(0, 0, size.width, cropPixelRect.top), scrimPaint);
      // Bottom scrim
      canvas.drawRect(Rect.fromLTRB(0, cropPixelRect.bottom, size.width, size.height), scrimPaint);
      // Left scrim
      canvas.drawRect(Rect.fromLTRB(0, cropPixelRect.top, cropPixelRect.left, cropPixelRect.bottom), scrimPaint);
      // Right scrim
      canvas.drawRect(Rect.fromLTRB(cropPixelRect.right, cropPixelRect.top, size.width, cropPixelRect.bottom), scrimPaint);

      // Crop border
      final cropBorder = Paint()
        ..color = AppColors.champagneGold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      canvas.drawRect(cropPixelRect, cropBorder);

      // Corner accent pips
      _drawCornerPips(canvas, cropPixelRect);
    }

    // 2. Render confirmed Redactions
    for (final red in redactions) {
      final rect = red.toPixelRect(size);

      // Noir solid blackout fill
      final fillPaint = Paint()
        ..color = const Color(0xFF0A0A0C)
        ..style = PaintingStyle.fill;
      canvas.drawRect(rect, fillPaint);

      // Luxury gold border
      final borderPaint = Paint()
        ..color = AppColors.champagneGold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawRect(rect, borderPaint);

      // Label text
      final tp = TextPainter(
        text: TextSpan(
          text: red.label.isNotEmpty ? red.label : '[REDACTED]',
          style: const TextStyle(
            color: AppColors.champagneGold,
            fontSize: 10.0,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.0,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: rect.width);

      if (rect.width >= tp.width && rect.height >= tp.height) {
        final offset = Offset(
          rect.left + (rect.width - tp.width) / 2,
          rect.top + (rect.height - tp.height) / 2,
        );
        tp.paint(canvas, offset);
      }
    }

    // 3. Render active drag rectangle
    if (activeDragRect != null) {
      final dragFill = Paint()
        ..color = mode == RedactionCanvasMode.crop
            ? AppColors.champagneGold.withValues(alpha: 0.25)
            : const Color(0xFF0A0A0C).withValues(alpha: 0.85)
        ..style = PaintingStyle.fill;
      canvas.drawRect(activeDragRect!, dragFill);

      final dragStroke = Paint()
        ..color = AppColors.champagneGold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      canvas.drawRect(activeDragRect!, dragStroke);
    }
  }

  void _drawCornerPips(Canvas canvas, Rect rect) {
    final pipPaint = Paint()
      ..color = AppColors.champagneGoldLight
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.square;

    const len = 14.0;
    // Top-Left
    canvas.drawLine(rect.topLeft, Offset(rect.left + len, rect.top), pipPaint);
    canvas.drawLine(rect.topLeft, Offset(rect.left, rect.top + len), pipPaint);

    // Top-Right
    canvas.drawLine(rect.topRight, Offset(rect.right - len, rect.top), pipPaint);
    canvas.drawLine(rect.topRight, Offset(rect.right, rect.top + len), pipPaint);

    // Bottom-Left
    canvas.drawLine(rect.bottomLeft, Offset(rect.left + len, rect.bottom), pipPaint);
    canvas.drawLine(rect.bottomLeft, Offset(rect.left, rect.bottom - len), pipPaint);

    // Bottom-Right
    canvas.drawLine(rect.bottomRight, Offset(rect.right - len, rect.bottom), pipPaint);
    canvas.drawLine(rect.bottomRight, Offset(rect.right, rect.bottom - len), pipPaint);
  }

  @override
  bool shouldRepaint(covariant _RedactionPainter oldDelegate) {
    return oldDelegate.normalizedCrop != normalizedCrop ||
        oldDelegate.redactions != redactions ||
        oldDelegate.activeDragRect != activeDragRect ||
        oldDelegate.mode != mode;
  }
}
