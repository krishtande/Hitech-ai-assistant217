import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/motion_helper.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';

/// Interactive dual-curve spline chart with dynamic Y-axis bounds,
/// chronological X-axis labels, 2-series legend, and 60fps draw-in animation.
class SplineChartWidget extends StatefulWidget {
  final double height;
  final Color primaryColor;
  final Color secondaryColor;
  final String? peakValue;
  final List<String>? yLabels;
  final List<String> xLabels;
  final List<double>? primarySeries;
  final List<double>? secondarySeries;
  final String primaryLabel;
  final String secondaryLabel;
  final bool showLegend;

  const SplineChartWidget({
    super.key,
    this.height = 140.0,
    this.primaryColor = const Color(0xFFFBBF24),
    this.secondaryColor = const Color(0xFF94A3B8),
    this.peakValue,
    this.yLabels,
    this.xLabels = const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
    this.primarySeries,
    this.secondarySeries,
    this.primaryLabel = 'Market Alpha',
    this.secondaryLabel = 'Macro Index',
    this.showLegend = true,
  });

  @override
  State<SplineChartWidget> createState() => _SplineChartWidgetState();
}

class _SplineChartWidgetState extends State<SplineChartWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _drawCtrl;
  late Animation<double> _drawCurve;
  bool _hasStarted = false;

  static const List<double> _defaultPrimary = [
    96.2,
    98.4,
    101.8,
    99.1,
    104.2,
    102.5,
    103.6,
  ];

  static const List<double> _defaultSecondary = [
    94.8,
    95.6,
    98.9,
    96.4,
    100.3,
    101.2,
    100.4,
  ];

  @override
  void initState() {
    super.initState();
    _drawCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _drawCurve = CurvedAnimation(parent: _drawCtrl, curve: Curves.easeOutCubic);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_hasStarted) {
      _hasStarted = true;
      if (MotionHelper.isReduced(context)) {
        _drawCtrl.value = 1.0;
      } else {
        _drawCtrl.forward();
      }
    }
  }

  @override
  void didUpdateWidget(covariant SplineChartWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.primarySeries != widget.primarySeries ||
        oldWidget.secondarySeries != widget.secondarySeries) {
      if (MotionHelper.isReduced(context)) {
        _drawCtrl.value = 1.0;
      } else {
        _drawCtrl.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _drawCtrl.dispose();
    super.dispose();
  }

  String _formatAxisNumber(double v) {
    final abs = v.abs();
    if (abs >= 1000) {
      return '${(v / 1000).toStringAsFixed(1)}k';
    }
    if ((v - v.roundToDouble()).abs() < 0.05) {
      return v.round().toString();
    }
    return abs >= 100 ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
  }

  String _formatPeakNumber(double v) {
    if ((v - v.roundToDouble()).abs() < 0.05) {
      return v.round().toString();
    }
    return v.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final reduced = MotionHelper.isReduced(context);
    final pSeries = (widget.primarySeries != null && widget.primarySeries!.length >= 2)
        ? widget.primarySeries!
        : _defaultPrimary;
    final sSeries = (widget.secondarySeries != null && widget.secondarySeries!.length >= 2)
        ? widget.secondarySeries!
        : _defaultSecondary;

    double rawMin = pSeries.first;
    double rawMax = pSeries.first;
    int peakIndex = 0;
    double peakMax = pSeries.first;

    for (int i = 0; i < pSeries.length; i++) {
      final v = pSeries[i];
      if (v < rawMin) rawMin = v;
      if (v > rawMax) rawMax = v;
      if (v >= peakMax) {
        peakMax = v;
        peakIndex = i;
      }
    }
    for (final v in sSeries) {
      if (v < rawMin) rawMin = v;
      if (v > rawMax) rawMax = v;
    }

    final span = (rawMax - rawMin).abs();
    final safeSpan = span < 0.001 ? math.max(1.0, rawMax.abs() * 0.1) : span;
    final minY = rawMin - (safeSpan * 0.16);
    final maxY = rawMax + (safeSpan * 0.18);
    final totalRange = math.max(0.001, maxY - minY);

    final effectiveYLabels = widget.yLabels ??
        [
          _formatAxisNumber(maxY),
          _formatAxisNumber(minY + totalRange * 0.66),
          _formatAxisNumber(minY + totalRange * 0.33),
          _formatAxisNumber(minY),
        ];

    final effectivePeakText = widget.peakValue ?? _formatPeakNumber(peakMax);

    List<Offset> toNormalized(List<double> values) {
      final count = values.length;
      return List.generate(count, (i) {
        final xNorm = count == 1 ? 0.5 : i / (count - 1);
        final yNorm = ((values[i] - minY) / totalRange).clamp(0.05, 0.95);
        return Offset(xNorm, yNorm);
      });
    }

    final curve1 = toNormalized(pSeries);
    final curve2 = toNormalized(sSeries);
    final peakPoint = curve1[peakIndex.clamp(0, curve1.length - 1)];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showLegend) ...[
          Row(
            children: [
              _legendChip(widget.primaryLabel, widget.primaryColor, appTheme.mutedText),
              const SizedBox(width: 14.0),
              _legendChip(widget.secondaryLabel, widget.secondaryColor, appTheme.mutedText),
            ],
          ),
          const SizedBox(height: 8.0),
        ],

        // Chart Area wrapped in RepaintBoundary for isolated 60fps painting
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 10.0, bottom: 4.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: effectiveYLabels
                      .map((lbl) => _axisText(lbl, appTheme.mutedText))
                      .toList(),
                ),
              ),

              Expanded(
                child: RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: _drawCurve,
                    builder: (context, _) {
                      final progress = reduced ? 1.0 : _drawCurve.value;
                      return LayoutBuilder(
                        builder: (context, constraints) {
                          return CustomPaint(
                            size: Size(constraints.maxWidth, constraints.maxHeight),
                            painter: _SplineChartPainter(
                              primaryColor: widget.primaryColor,
                              secondaryColor: widget.secondaryColor,
                              curve1: curve1,
                              curve2: curve2,
                              peakPoint: peakPoint,
                              peakValue: effectivePeakText,
                              gridColor: appTheme.border.withValues(alpha: 0.45),
                              pillBg: appTheme.surfaceHigh,
                              pillBorder: appTheme.border,
                              pillTextColor: appTheme.text,
                              drawProgress: progress,
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 6.0),

        Padding(
          padding: const EdgeInsets.only(left: 34.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: widget.xLabels
                .map((lbl) => _axisText(lbl, appTheme.mutedText))
                .toList(),
          ),
        ),
      ],
    );
  }

  Widget _legendChip(String label, Color dotColor, Color textColor) {
    return Flexible(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8.0,
            height: 8.0,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: dotColor.withValues(alpha: 0.45),
                  blurRadius: 4.0,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6.0),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _axisText(String text, Color color) {
    return Text(
      text,
      style: GoogleFonts.inter(
        fontSize: 10.5,
        fontWeight: FontWeight.w500,
        color: color.withValues(alpha: 0.85),
      ),
    );
  }
}

class _SplineChartPainter extends CustomPainter {
  final Color primaryColor;
  final Color secondaryColor;
  final List<Offset> curve1;
  final List<Offset> curve2;
  final Offset peakPoint;
  final String peakValue;
  final Color gridColor;
  final Color pillBg;
  final Color pillBorder;
  final Color pillTextColor;
  final double drawProgress;

  _SplineChartPainter({
    required this.primaryColor,
    required this.secondaryColor,
    required this.curve1,
    required this.curve2,
    required this.peakPoint,
    required this.peakValue,
    required this.gridColor,
    required this.pillBg,
    required this.pillBorder,
    required this.pillTextColor,
    this.drawProgress = 1.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final p = drawProgress.clamp(0.0, 1.0);

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1.0;

    for (int i = 0; i < 4; i++) {
      final y = h * (i / 3.0);
      canvas.drawLine(Offset(0, y), Offset(w, y), gridPaint);
    }

    _drawSmoothSpline(
      canvas: canvas,
      size: size,
      points: curve2,
      color: secondaryColor,
      strokeWidth: 2.0,
      glowAlpha: 0.18,
      progress: p,
    );

    _drawSmoothSpline(
      canvas: canvas,
      size: size,
      points: curve1,
      color: primaryColor,
      strokeWidth: 2.6,
      glowAlpha: 0.42,
      fillArea: true,
      progress: p,
    );

    if (p < 0.72) return;
    final markerAlpha = ((p - 0.72) / 0.28).clamp(0.0, 1.0);

    final double peakX = (w * peakPoint.dx)
        .clamp(24.0, math.max(24.0, w - 24.0))
        .toDouble();
    final double peakY = (h * (1.0 - peakPoint.dy.clamp(0.18, 0.94))).toDouble();

    final dashPaint = Paint()
      ..color = primaryColor.withValues(alpha: 0.45 * markerAlpha)
      ..strokeWidth = 1.2;

    double startY = peakY;
    while (startY < h) {
      canvas.drawLine(
        Offset(peakX, startY),
        Offset(peakX, math.min(startY + 4.0, h)),
        dashPaint,
      );
      startY += 8.0;
    }

    final dotAuraPaint = Paint()
      ..color = primaryColor.withValues(alpha: 0.35 * markerAlpha)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawCircle(Offset(peakX, peakY), 8.0 * markerAlpha, dotAuraPaint);

    final dotPaint = Paint()
      ..color = primaryColor.withValues(alpha: markerAlpha)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(peakX, peakY), 4.0, dotPaint);

    final dotBorderPaint = Paint()
      ..color = pillBg.withValues(alpha: markerAlpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawCircle(Offset(peakX, peakY), 4.0, dotBorderPaint);

    final double pillCenterY = peakY > 30.0 ? peakY - 18.0 : peakY + 20.0;
    final textSpan = TextSpan(
      text: peakValue,
      style: GoogleFonts.inter(
        fontSize: 10.5,
        fontWeight: FontWeight.w700,
        color: pillTextColor.withValues(alpha: markerAlpha),
      ),
    );
    final textPainter = TextPainter(
      text: textSpan,
      textDirection: TextDirection.ltr,
    )..layout();

    final pillW = math.max(38.0, textPainter.width + 14.0);
    final pillRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(peakX, pillCenterY),
        width: pillW,
        height: 20.0,
      ),
      const Radius.circular(10.0),
    );

    canvas.drawRRect(
      pillRect,
      Paint()
        ..color = pillBg.withValues(alpha: markerAlpha)
        ..style = PaintingStyle.fill,
    );
    canvas.drawRRect(
      pillRect,
      Paint()
        ..color = pillBorder.withValues(alpha: markerAlpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    textPainter.paint(
      canvas,
      Offset(
        peakX - (textPainter.width / 2),
        pillCenterY - (textPainter.height / 2),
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
    bool fillArea = false,
    double progress = 1.0,
  }) {
    if (points.length < 2 || progress <= 0.0) return;
    final w = size.width;
    final h = size.height;

    final fullPath = Path();
    final realPoints = points
        .map((p) => Offset(p.dx * w, h * (1.0 - p.dy.clamp(0.05, 0.95))))
        .toList();

    fullPath.moveTo(realPoints.first.dx, realPoints.first.dy);
    for (int i = 0; i < realPoints.length - 1; i++) {
      final p0 = realPoints[i];
      final p1 = realPoints[i + 1];
      final ctrlX = (p0.dx + p1.dx) / 2;
      fullPath.cubicTo(ctrlX, p0.dy, ctrlX, p1.dy, p1.dx, p1.dy);
    }

    // Extract partial spline path for smooth draw-in effect
    final Path drawnPath;
    if (progress >= 0.999) {
      drawnPath = fullPath;
    } else {
      drawnPath = Path();
      for (final metric in fullPath.computeMetrics()) {
        drawnPath.addPath(metric.extractPath(0.0, metric.length * progress), Offset.zero);
      }
    }

    if (fillArea) {
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(0, 0, w * progress, h));
      final areaPath = Path.from(fullPath)
        ..lineTo(realPoints.last.dx, h)
        ..lineTo(realPoints.first.dx, h)
        ..close();
      final areaPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.16),
            color.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h));
      canvas.drawPath(areaPath, areaPaint);
      canvas.restore();
    }

    final glowPaint = Paint()
      ..color = color.withValues(alpha: glowAlpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * 2.5
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5.0);
    canvas.drawPath(drawnPath, glowPaint);

    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(drawnPath, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _SplineChartPainter oldDelegate) =>
      oldDelegate.primaryColor != primaryColor ||
      oldDelegate.secondaryColor != secondaryColor ||
      oldDelegate.peakValue != peakValue ||
      oldDelegate.curve1 != curve1 ||
      oldDelegate.curve2 != curve2 ||
      oldDelegate.pillBg != pillBg ||
      oldDelegate.drawProgress != drawProgress;
}
