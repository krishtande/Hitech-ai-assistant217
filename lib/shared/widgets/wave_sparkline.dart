import 'package:material_ui/material_ui.dart';

/// Sleek animated or static sparkline wave used in cards and table rows.
class WaveSparkline extends StatelessWidget {
  final double width;
  final double height;
  final Color color;
  final double strokeWidth;
  final List<double>? customPoints;

  const WaveSparkline({
    super.key,
    this.width = 64.0,
    this.height = 24.0,
    this.color = const Color(0xFFFBBF24),
    this.strokeWidth = 1.8,
    this.customPoints,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: _WavePainter(
          color: color,
          strokeWidth: strokeWidth,
          points: customPoints ?? const [0.4, 0.6, 0.3, 0.7, 0.5, 0.8, 0.45],
        ),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final List<double> points;

  _WavePainter({
    required this.color,
    required this.strokeWidth,
    required this.points,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path();
    final stepX = size.width / (points.length - 1);

    Offset getPoint(int i) {
      final x = i * stepX;
      // Invert Y so 1.0 is top and 0.0 is bottom
      final y = size.height * (1.0 - points[i].clamp(0.0, 1.0));
      return Offset(x, y);
    }

    path.moveTo(getPoint(0).dx, getPoint(0).dy);

    for (int i = 0; i < points.length - 1; i++) {
      final p0 = getPoint(i);
      final p1 = getPoint(i + 1);
      final controlX = (p0.dx + p1.dx) / 2;
      path.cubicTo(controlX, p0.dy, controlX, p1.dy, p1.dx, p1.dy);
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _WavePainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.points != points;
}
