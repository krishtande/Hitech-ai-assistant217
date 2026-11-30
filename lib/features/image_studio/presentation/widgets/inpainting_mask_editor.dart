import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:hitech/core/theme/app_colors.dart';

class InpaintingMaskEditor extends StatefulWidget {
  final Uint8List imageBytes;
  final ValueChanged<Uint8List?> onMaskExported;
  final VoidCallback onCancel;

  const InpaintingMaskEditor({
    super.key,
    required this.imageBytes,
    required this.onMaskExported,
    required this.onCancel,
  });

  @override
  State<InpaintingMaskEditor> createState() => _InpaintingMaskEditorState();
}

class _InpaintingMaskEditorState extends State<InpaintingMaskEditor> {
  final List<List<Offset>> _strokes = [];
  List<Offset> _currentStroke = [];
  double _brushSize = 24.0;
  bool _isExporting = false;

  void _onPanStart(DragStartDetails details) {
    setState(() {
      _currentStroke = [details.localPosition];
      _strokes.add(_currentStroke);
    });
  }

  void _onPanUpdate(DragUpdateDetails details) {
    setState(() {
      _currentStroke.add(details.localPosition);
    });
  }

  void _undo() {
    if (_strokes.isNotEmpty) {
      setState(() {
        _strokes.removeLast();
      });
    }
  }

  void _clear() {
    setState(() {
      _strokes.clear();
      _currentStroke = [];
    });
  }

  Future<void> _exportMask(Size canvasSize) async {
    if (_strokes.isEmpty) {
      widget.onMaskExported(null);
      return;
    }

    setState(() => _isExporting = true);
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, canvasSize.width, canvasSize.height));

      // Paint black background
      canvas.drawRect(
        Rect.fromLTWH(0, 0, canvasSize.width, canvasSize.height),
        Paint()..color = Colors.black,
      );

      // Paint white brush strokes for masked region
      final maskPaint = Paint()
        ..color = Colors.white
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = _brushSize
        ..style = PaintingStyle.stroke;

      for (final stroke in _strokes) {
        if (stroke.length < 2) continue;
        final path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
        for (var i = 1; i < stroke.length; i++) {
          path.lineTo(stroke[i].dx, stroke[i].dy);
        }
        canvas.drawPath(path, maskPaint);
      }

      final picture = recorder.endRecording();
      final img = await picture.toImage(canvasSize.width.toInt(), canvasSize.height.toInt());
      final byteData = await img.toByteData(format: ui.ImageByteFormat.png);

      if (byteData != null) {
        widget.onMaskExported(byteData.buffer.asUint8List());
      } else {
        widget.onMaskExported(null);
      }
    } catch (e) {
      debugPrint('[InpaintingMaskEditor] Export failed: $e');
      widget.onMaskExported(null);
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final canvasSize = Size(constraints.maxWidth, constraints.maxHeight);

        return Stack(
          fit: StackFit.expand,
          children: [
            // 1. Source Image
            Image.memory(
              widget.imageBytes,
              fit: BoxFit.contain,
              width: canvasSize.width,
              height: canvasSize.height,
            ),

            // 2. Interactive Paint Canvas
            GestureDetector(
              onPanStart: _onPanStart,
              onPanUpdate: _onPanUpdate,
              child: CustomPaint(
                size: canvasSize,
                painter: _MaskOverlayPainter(
                  strokes: _strokes,
                  brushSize: _brushSize,
                ),
              ),
            ),

            // 3. Top Floating Instruction Pill
            Positioned(
              top: 16,
              left: 20,
              right: 20,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.champagneGold.withValues(alpha: 0.4)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.brush_rounded, size: 16, color: AppColors.champagneGold),
                      SizedBox(width: 8),
                      Text(
                        'Brush over the area you want to edit',
                        style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // 4. Bottom Toolbar (Brush size, Undo, Clear, Save)
            Positioned(
              bottom: 20,
              left: 16,
              right: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.onyxBackground.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white12),
                  boxShadow: const [
                    BoxShadow(color: Colors.black54, blurRadius: 16, offset: Offset(0, 4)),
                  ],
                ),
                child: Row(
                  children: [
                    // Brush Size Icon & Slider
                    const Icon(Icons.circle, size: 14, color: AppColors.champagneGold),
                    Expanded(
                      child: Slider(
                        value: _brushSize,
                        min: 8.0,
                        max: 60.0,
                        activeColor: AppColors.champagneGold,
                        inactiveColor: Colors.white24,
                        onChanged: (v) => setState(() => _brushSize = v),
                      ),
                    ),

                    // Undo
                    IconButton(
                      icon: const Icon(Icons.undo_rounded, size: 20, color: Colors.white70),
                      onPressed: _strokes.isEmpty ? null : _undo,
                      tooltip: 'Undo stroke',
                    ),

                    // Clear
                    IconButton(
                      icon: const Icon(Icons.delete_sweep_rounded, size: 20, color: Colors.white70),
                      onPressed: _strokes.isEmpty ? null : _clear,
                      tooltip: 'Clear mask',
                    ),

                    const SizedBox(width: 8),

                    // Cancel
                    TextButton(
                      onPressed: widget.onCancel,
                      child: const Text('Cancel', style: TextStyle(color: Colors.white60)),
                    ),

                    const SizedBox(width: 8),

                    // Apply / Done Button
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.champagneGold,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: _isExporting ? null : () => _exportMask(canvasSize),
                      icon: _isExporting
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                            )
                          : const Icon(Icons.check_rounded, size: 18),
                      label: const Text('Apply Mask', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MaskOverlayPainter extends CustomPainter {
  final List<List<Offset>> strokes;
  final double brushSize;

  _MaskOverlayPainter({required this.strokes, required this.brushSize});

  @override
  void paint(Canvas canvas, Size size) {
    final overlayPaint = Paint()
      ..color = const Color(0x99D4AF37) // Semi-transparent champagne gold
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = brushSize
      ..style = PaintingStyle.stroke;

    for (final stroke in strokes) {
      if (stroke.length < 2) continue;
      final path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
      for (var i = 1; i < stroke.length; i++) {
        path.lineTo(stroke[i].dx, stroke[i].dy);
      }
      canvas.drawPath(path, overlayPaint);
    }
  }

  @override
  bool shouldRepaint(_MaskOverlayPainter oldDelegate) {
    return true;
  }
}
