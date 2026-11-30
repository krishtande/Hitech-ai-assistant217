import 'package:material_ui/material_ui.dart';
import 'package:hitech/core/theme/app_colors.dart';

/// Bespoke champagne-gold "H" monogram logo mark for HiTech
class HMonogramLogo extends StatelessWidget {
  final double size;
  final bool showGlow;
  final double glowOpacity;

  const HMonogramLogo({
    super.key,
    this.size = 64.0,
    this.showGlow = true,
    this.glowOpacity = 0.45,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (showGlow)
            Container(
              width: size * 0.85,
              height: size * 0.85,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.champagneGold.withValues(alpha: glowOpacity),
                    blurRadius: size * 0.45,
                    spreadRadius: size * 0.08,
                  ),
                ],
              ),
            ),
          CustomPaint(
            size: Size(size, size),
            painter: _HMonogramPainter(),
          ),
        ],
      ),
    );
  }
}

class _HMonogramPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final w = size.width;
    final h = size.height;

    // Linear gold metallic gradient shader
    final goldShader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFFFFF2B2), // Silk top highlight
        Color(0xFFE5C358), // Rich bright gold
        Color(0xFFD4AF37), // Standard champagne gold
        Color(0xFFA67C1E), // Deep shadow gold
      ],
      stops: [0.0, 0.3, 0.7, 1.0],
    ).createShader(rect);

    final goldPaint = Paint()
      ..shader = goldShader
      ..style = PaintingStyle.fill;

    final borderPaint = Paint()
      ..color = const Color(0xFFFFF7D6).withValues(alpha: 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.015;

    // Elegant serif 'H' geometry
    final path = Path();

    final leftBarX = w * 0.22;
    final rightBarX = w * 0.78;
    final barW = w * 0.14;
    final serifW = w * 0.16;
    final serifH = h * 0.055;
    final barTop = h * 0.15;
    final barBottom = h * 0.85;
    final crossbarH = h * 0.11;
    final crossbarY = (h - crossbarH) / 2;

    // Left vertical stem with top and bottom serifs
    // Top-left serif
    path.moveTo(leftBarX - serifW, barTop);
    path.lineTo(leftBarX + barW + serifW, barTop);
    path.lineTo(leftBarX + barW, barTop + serifH);
    path.lineTo(leftBarX + barW, crossbarY);
    // Across to right stem
    path.lineTo(rightBarX, crossbarY);
    // Right stem top
    path.lineTo(rightBarX, barTop + serifH);
    path.lineTo(rightBarX - serifW, barTop);
    path.lineTo(rightBarX + barW + serifW, barTop);
    // Right stem down
    path.lineTo(rightBarX + barW, barTop + serifH);
    path.lineTo(rightBarX + barW, barBottom - serifH);
    path.lineTo(rightBarX + barW + serifW, barBottom);
    path.lineTo(rightBarX - serifW, barBottom);
    path.lineTo(rightBarX, barBottom - serifH);
    path.lineTo(rightBarX, crossbarY + crossbarH);
    // Back across crossbar
    path.lineTo(leftBarX + barW, crossbarY + crossbarH);
    // Left stem bottom
    path.lineTo(leftBarX + barW, barBottom - serifH);
    path.lineTo(leftBarX + barW + serifW, barBottom);
    path.lineTo(leftBarX - serifW, barBottom);
    path.lineTo(leftBarX, barBottom - serifH);
    path.lineTo(leftBarX, barTop + serifH);
    path.close();

    // Subtle ambient shadow underneath the monogram
    canvas.drawShadow(path, Colors.black.withValues(alpha: 0.5), w * 0.06, true);

    // Draw the gold monogram
    canvas.drawPath(path, goldPaint);

    // Draw delicate highlight hairline
    canvas.drawPath(path, borderPaint);

    // Center jewel pip on the crossbar
    final pipRadius = w * 0.026;
    final pipCenter = Offset(w * 0.5, h * 0.5);
    final pipPaint = Paint()
      ..shader = const RadialGradient(
        colors: [Color(0xFFFFFFFF), Color(0xFFD4AF37)],
      ).createShader(Rect.fromCircle(center: pipCenter, radius: pipRadius));

    canvas.drawCircle(pipCenter, pipRadius, pipPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
