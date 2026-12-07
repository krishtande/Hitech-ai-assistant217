import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

/// Compact intraday sparkline widget rendered for every row in MarketsScreen.
class MarketSparkline extends StatelessWidget {
  final List<double> points;
  final Color color;
  final double width;
  final double height;

  const MarketSparkline({
    super.key,
    required this.points,
    required this.color,
    this.width = 72.0,
    this.height = 28.0,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: _SparklinePainter(points: points, color: color),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<double> points;
  final Color color;

  const _SparklinePainter({required this.points, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) {
      final flatPaint = Paint()
        ..color = color.withValues(alpha: 0.35)
        ..strokeWidth = 1.4
        ..style = PaintingStyle.stroke;
      final midY = size.height * 0.55;
      canvas.drawLine(Offset(2, midY), Offset(size.width - 2, midY), flatPaint);
      return;
    }

    final minVal = points.reduce(math.min);
    final maxVal = points.reduce(math.max);
    final span = (maxVal - minVal).abs();
    const padY = 2.5;
    final usableH = math.max(1.0, size.height - padY * 2);

    final path = Path();
    final fillPath = Path();

    for (var i = 0; i < points.length; i++) {
      final x = (i / (points.length - 1)) * size.width;
      final normY = span <= 1e-9 ? 0.5 : (points[i] - minVal) / span;
      final y = size.height - padY - (normY * usableH);
      if (i == 0) {
        path.moveTo(x, y);
        fillPath.moveTo(x, size.height);
        fillPath.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }

    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          color.withValues(alpha: 0.24),
          color.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = color
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.points != points;
  }
}
