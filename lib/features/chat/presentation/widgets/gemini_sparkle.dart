import 'package:material_ui/material_ui.dart';

/// Iconic 4-pointed sparkle icon reminiscent of Google Gemini,
/// rendered with an iridescent multi-color gradient and subtle pulse.
class GeminiSparkle extends StatefulWidget {
  final double size;
  final bool animate;
  final List<Color>? gradientColors;

  const GeminiSparkle({
    super.key,
    this.size = 24.0,
    this.animate = true,
    this.gradientColors,
  });

  @override
  State<GeminiSparkle> createState() => _GeminiSparkleState();
}

class _GeminiSparkleState extends State<GeminiSparkle>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    if (widget.animate) {
      _ctrl.repeat(reverse: true);
    }
    _scaleAnim = Tween<double>(begin: 0.92, end: 1.08).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.gradientColors ??
        const [
          Color(0xFF4285F4), // Google Blue
          Color(0xFF9C27B0), // Gemini Violet
          Color(0xFFE91E63), // Magenta
          Color(0xFFFFB300), // Amber Gold
        ];

    return AnimatedBuilder(
      animation: _scaleAnim,
      builder: (context, child) {
        return Transform.scale(
          scale: widget.animate ? _scaleAnim.value : 1.0,
          child: child,
        );
      },
      child: CustomPaint(
        size: Size(widget.size, widget.size),
        painter: _GeminiSparklePainter(colors: colors),
      ),
    );
  }
}

class _GeminiSparklePainter extends CustomPainter {
  final List<Color> colors;

  _GeminiSparklePainter({required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h / 2;

    final path = Path();
    // 4-point astroid / star curve matching Gemini's geometry
    path.moveTo(cx, 0); // Top tip
    path.quadraticBezierTo(cx, cy * 0.72, w, cy); // Right tip
    path.quadraticBezierTo(cx * 1.28, cy, cx, h); // Bottom tip
    path.quadraticBezierTo(cx, cy * 1.28, 0, cy); // Left tip
    path.quadraticBezierTo(cx * 0.72, cy, cx, 0); // Back to top
    path.close();

    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ).createShader(Rect.fromLTWH(0, 0, w, h))
      ..style = PaintingStyle.fill;

    // Subtle outer glow
    final glowPaint = Paint()
      ..color = colors[1].withValues(alpha: 0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    canvas.drawPath(path, glowPaint);

    // Main sparkle
    canvas.drawPath(path, paint);

    // Inner bright center core
    final corePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.65)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);
    canvas.drawCircle(Offset(cx, cy), w * 0.12, corePaint);
  }

  @override
  bool shouldRepaint(covariant _GeminiSparklePainter oldDelegate) => false;
}
