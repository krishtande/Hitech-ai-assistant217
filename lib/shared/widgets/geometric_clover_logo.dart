import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

/// Geometric 4-petal clover/aperture emblem seen in executive luxury analytics.
class GeometricCloverLogo extends StatelessWidget {
  final double size;
  final Color color;

  const GeometricCloverLogo({
    super.key,
    this.size = 28.0,
    this.color = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _CloverPainter(color: color),
      ),
    );
  }
}

class _CloverPainter extends CustomPainter {
  final Color color;

  _CloverPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.08
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fillPaint = Paint()
      ..color = color.withValues(alpha: 0.15)
      ..style = PaintingStyle.fill;

    final center = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.22;
    final dist = size.width * 0.22;

    final path = Path();

    // 4 petals arranged orthogonally with rounded geometry
    for (int i = 0; i < 4; i++) {
      final angle = (i * 90.0) * math.pi / 180.0;
      final petalCenter = Offset(
        center.dx + math.cos(angle) * dist,
        center.dy + math.sin(angle) * dist,
      );
      final petalRect = Rect.fromCircle(center: petalCenter, radius: r);
      final petalRRect = RRect.fromRectAndRadius(petalRect, Radius.circular(r * 0.8));
      path.addRRect(petalRRect);
    }

    canvas.drawPath(path, fillPaint);
    canvas.drawPath(path, strokePaint);

    // Inner diamond cutout
    final innerPath = Path();
    final d = size.width * 0.10;
    innerPath.moveTo(center.dx, center.dy - d);
    innerPath.lineTo(center.dx + d, center.dy);
    innerPath.lineTo(center.dx, center.dy + d);
    innerPath.lineTo(center.dx - d, center.dy);
    innerPath.close();

    canvas.drawPath(innerPath, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _CloverPainter oldDelegate) =>
      oldDelegate.color != color;
}
