import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:hitech/core/theme/app_colors.dart';

class BeforeAfterSlider extends StatefulWidget {
  final Uint8List beforeBytes;
  final Uint8List afterBytes;
  final double initialPosition;
  final VoidCallback? onClose;

  const BeforeAfterSlider({
    super.key,
    required this.beforeBytes,
    required this.afterBytes,
    this.initialPosition = 0.5,
    this.onClose,
  });

  @override
  State<BeforeAfterSlider> createState() => _BeforeAfterSliderState();
}

class _BeforeAfterSliderState extends State<BeforeAfterSlider> {
  late double _splitPosition;

  @override
  void initState() {
    super.initState();
    _splitPosition = widget.initialPosition;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;

        return Stack(
          fit: StackFit.expand,
          children: [
            // 1. After (Current/Edited) Image as Full Base
            Image.memory(
              widget.afterBytes,
              fit: BoxFit.contain,
              width: width,
              height: height,
            ),

            // 2. Before (Original) Image clipped to splitPosition
            ClipRect(
              clipper: _HorizontalSplitClipper(splitX: width * _splitPosition),
              child: Image.memory(
                widget.beforeBytes,
                fit: BoxFit.contain,
                width: width,
                height: height,
              ),
            ),

            // 3. Vertical Divider Line with Golden Handle
            Positioned(
              left: (width * _splitPosition) - 1.5,
              top: 0,
              bottom: 0,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragUpdate: (details) {
                  setState(() {
                    _splitPosition = (_splitPosition + (details.delta.dx / width)).clamp(0.02, 0.98);
                  });
                },
                child: Container(
                  width: 32,
                  alignment: Alignment.center,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Divider line
                      Container(
                        width: 2.5,
                        color: AppColors.champagneGold,
                      ),
                      // Circle Grab Handle
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.onyxBackground,
                          border: Border.all(color: AppColors.champagneGold, width: 2),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.champagneGold.withValues(alpha: 0.4),
                              blurRadius: 10,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.compare_arrows_rounded,
                          size: 18,
                          color: AppColors.champagneGold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // 4. Badges: "ORIGINAL" on left, "EDITED" on right
            Positioned(
              top: 16,
              left: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.white24),
                ),
                child: const Text(
                  'ORIGINAL',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
            ),
            Positioned(
              top: 16,
              right: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.champagneGold.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  'EDITED',
                  style: TextStyle(
                    color: Colors.black,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
            ),

            // 5. Close / Exit Button
            if (widget.onClose != null)
              Positioned(
                bottom: 16,
                right: 16,
                child: IconButton(
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black.withValues(alpha: 0.7),
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: widget.onClose,
                  tooltip: 'Exit comparison',
                ),
              ),
          ],
        );
      },
    );
  }
}

class _HorizontalSplitClipper extends CustomClipper<Rect> {
  final double splitX;
  const _HorizontalSplitClipper({required this.splitX});

  @override
  Rect getClip(Size size) {
    return Rect.fromLTWH(0, 0, splitX, size.height);
  }

  @override
  bool shouldReclip(_HorizontalSplitClipper oldClipper) {
    return oldClipper.splitX != splitX;
  }
}
