import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Interactive dual-curve spline chart matching the sleek reference UI aesthetics.
class SplineChartWidget extends StatelessWidget {
  final double height;
  final Color primaryColor;
  final Color secondaryColor;
  final String peakValue;
  final List<String> yLabels;
  final List<String> xLabels;

  const SplineChartWidget({
    super.key,
    this.height = 140.0,
    this.primaryColor = const Color(0xFFFBBF24), // Gold curve
    this.secondaryColor = const Color(0xFF94A3B8), // Silvery curve
    this.peakValue = '59',
    this.yLabels = const ['60', '40', '20', '0'],
    this.xLabels = const ['0', 'Oct', 'Mar', 'Jul', 'Aug'],
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Chart Area
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Y-Axis Labels
              Padding(
                padding: const EdgeInsets.only(right: 10.0, bottom: 4.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: yLabels.map((lbl) => _axisText(lbl)).toList(),
                ),
              ),

              // Canvas with Dual Splines + Peak Tooltip
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return CustomPaint(
                      size: Size(constraints.maxWidth, constraints.maxHeight),
                      painter: _SplineChartPainter(
                        goldColor: primaryColor,
                        cyanColor: secondaryColor,
                        peakValue: peakValue,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 6.0),

        // X-Axis Labels
        Padding(
          padding: const EdgeInsets.only(left: 28.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: xLabels.map((lbl) => _axisText(lbl)).toList(),
          ),
        ),
      ],
    );
  }

  Widget _axisText(String text) {
    return Text(
      text,
      style: GoogleFonts.inter(
        fontSize: 10.5,
        fontWeight: FontWeight.w500,
        color: const Color(0xFF94A3B8).withValues(alpha: 0.75),
      ),
    );
  }
}

class _SplineChartPainter extends CustomPainter {
  final Color goldColor;
  final Color cyanColor;
  final String peakValue;

  _SplineChartPainter({
    required this.goldColor,
    required this.cyanColor,
    required this.peakValue,
  });

  // Normalized points (0.0 to 1.0 from bottom to top)
  static const List<Offset> _curve1 = [
    Offset(0.00, 0.20),
    Offset(0.18, 0.38),
    Offset(0.38, 0.78),
    Offset(0.55, 0.42),
    Offset(0.72, 0.88), // Peak near Aug
    Offset(0.85, 0.75),
    Offset(1.00, 0.28),
  ];

  static const List<Offset> _curve2 = [
    Offset(0.00, 0.32),
    Offset(0.14, 0.18),
    Offset(0.32, 0.65),
    Offset(0.50, 0.28),
    Offset(0.70, 0.70),
    Offset(0.85, 0.72),
    Offset(1.00, 0.38),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Background horizontal dashed reference lines
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..strokeWidth = 1.0;

    for (int i = 0; i < 4; i++) {
      final y = h * (i / 3.0);
      canvas.drawLine(Offset(0, y), Offset(w, y), gridPaint);
    }

    // Path 2 (Silver/Muted Curve)
    _drawSmoothSpline(
      canvas: canvas,
      size: size,
      points: _curve2,
      color: cyanColor,
      strokeWidth: 2.0,
      glowAlpha: 0.20,
    );

    // Path 1 (Luminous Primary Curve)
    _drawSmoothSpline(
      canvas: canvas,
      size: size,
      points: _curve1,
      color: goldColor,
      strokeWidth: 2.6,
      glowAlpha: 0.45,
    );

    // Peak Tooltip & Marker at index 4 (0.72, 0.88)
    final peakX = w * 0.72;
    final peakY = h * (1.0 - 0.88);

    // Vertical dashed dropped guideline
    final dashPaint = Paint()
      ..color = goldColor.withValues(alpha: 0.45)
      ..strokeWidth = 1.2;

    double startY = peakY;
    while (startY < h) {
      canvas.drawLine(
        Offset(peakX, startY),
        Offset(peakX, (startY + 4).clamp(0.0, h)),
        dashPaint,
      );
      startY += 8;
    }

    // Glowing Dot on peak
    final dotAuraPaint = Paint()
      ..color = goldColor.withValues(alpha: 0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawCircle(Offset(peakX, peakY), 8.0, dotAuraPaint);

    final dotPaint = Paint()
      ..color = goldColor
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(peakX, peakY), 4.0, dotPaint);

    final dotBorderPaint = Paint()
      ..color = Colors.black
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawCircle(Offset(peakX, peakY), 4.0, dotBorderPaint);

    // Floating Pill Tooltip above peak
    final pillRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(peakX, peakY - 24.0),
        width: 38.0,
        height: 22.0,
      ),
      const Radius.circular(11.0),
    );

    final pillPaint = Paint()
      ..color = const Color(0xFF0F0E13)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(pillRect, pillPaint);

    final pillStrokePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawRRect(pillRect, pillStrokePaint);

    // Tooltip Text
    final textSpan = TextSpan(
      text: peakValue,
      style: GoogleFonts.inter(
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
    );
    final textPainter = TextPainter(
      text: textSpan,
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(
        peakX - (textPainter.width / 2),
        (peakY - 24.0) - (textPainter.height / 2),
      ),
    );
  }

  void _drawSmoothSpline({
    required Canvas canvas,
    required Size size,
    required List<Offset> points,
    required Color color,
    required double strokeWidth,
    required double glowAlpha,
  }) {
    final w = size.width;
    final h = size.height;

    final path = Path();
    final realPoints = points
        .map((p) => Offset(p.dx * w, h * (1.0 - p.dy.clamp(0.0, 1.0))))
        .toList();

    path.moveTo(realPoints.first.dx, realPoints.first.dy);

    for (int i = 0; i < realPoints.length - 1; i++) {
      final p0 = realPoints[i];
      final p1 = realPoints[i + 1];
      final ctrlX = (p0.dx + p1.dx) / 2;
      path.cubicTo(ctrlX, p0.dy, ctrlX, p1.dy, p1.dx, p1.dy);
    }

    // Glow effect
    final glowPaint = Paint()
      ..color = color.withValues(alpha: glowAlpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * 2.8
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6.0);
    canvas.drawPath(path, glowPaint);

    // Crisp stroke line
    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _SplineChartPainter oldDelegate) =>
      oldDelegate.goldColor != goldColor ||
      oldDelegate.cyanColor != cyanColor ||
      oldDelegate.peakValue != peakValue;
}
