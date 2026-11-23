import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class CapsuleMetric {
  final String value;
  final String label;
  final Color dotColor;

  const CapsuleMetric({
    required this.value,
    required this.label,
    required this.dotColor,
  });
}

/// Frosted glass floating pill stats capsule matching the signature element from the reference UI.
class FloatingStatsCapsule extends StatelessWidget {
  final List<CapsuleMetric> metrics;
  final VoidCallback? onActionTap;
  final IconData actionIcon;
  final String? tooltip;

  const FloatingStatsCapsule({
    super.key,
    required this.metrics,
    this.onActionTap,
    this.actionIcon = Icons.chevron_right_rounded,
    this.tooltip = 'View details',
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28.0),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18.0, sigmaY: 18.0),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
          decoration: BoxDecoration(
            color: const Color(0xFF1B1A22).withValues(alpha: 0.70),
            borderRadius: BorderRadius.circular(28.0),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.12),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 24.0,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < metrics.length; i++) ...[
                if (i > 0) _verticalDivider(),
                _metricItem(metrics[i]),
              ],
              if (onActionTap != null) ...[
                const SizedBox(width: 14.0),
                Tooltip(
                  message: tooltip ?? '',
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: onActionTap,
                      child: Container(
                        width: 36.0,
                        height: 36.0,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF0F0E13),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.18),
                            width: 1.0,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.40),
                              blurRadius: 8.0,
                            ),
                          ],
                        ),
                        child: Icon(
                          actionIcon,
                          color: Colors.white,
                          size: 20.0,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _verticalDivider() {
    return Container(
      height: 28.0,
      width: 1.0,
      margin: const EdgeInsets.symmetric(horizontal: 14.0),
      color: Colors.white.withValues(alpha: 0.10),
    );
  }

  Widget _metricItem(CapsuleMetric metric) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          metric.value,
          style: GoogleFonts.inter(
            fontSize: 19.0,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 2.0),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6.0,
              height: 6.0,
              decoration: BoxDecoration(
                color: metric.dotColor,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: metric.dotColor.withValues(alpha: 0.5),
                    blurRadius: 4.0,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 5.0),
            Text(
              metric.label,
              style: GoogleFonts.inter(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: Colors.white.withValues(alpha: 0.60),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
