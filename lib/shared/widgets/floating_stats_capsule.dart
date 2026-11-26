import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';

class CapsuleMetric {
  final String value;
  final String label;
  final Color dotColor;
  final VoidCallback? onTap;
  final String? tooltip;

  const CapsuleMetric({
    required this.value,
    required this.label,
    required this.dotColor,
    this.onTap,
    this.tooltip,
  });
}

/// Frosted glass floating pill stats capsule supporting theme adaptation and metric taps.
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
    final appTheme = context.appTheme;

    return ClipRRect(
      borderRadius: BorderRadius.circular(28.0),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18.0, sigmaY: 18.0),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
          decoration: BoxDecoration(
            color: appTheme.surfaceHigh.withValues(alpha: appTheme.isDark ? 0.78 : 0.90),
            borderRadius: BorderRadius.circular(28.0),
            border: Border.all(
              color: appTheme.border,
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: appTheme.isDark ? 0.35 : 0.08),
                blurRadius: 24.0,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < metrics.length; i++) ...[
                if (i > 0) _verticalDivider(appTheme),
                _metricItem(metrics[i], appTheme),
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
                          gradient: appTheme.brandGradient,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.22),
                            width: 1.0,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: appTheme.primary.withValues(alpha: 0.35),
                              blurRadius: 8.0,
                            ),
                          ],
                        ),
                        child: Icon(
                          actionIcon,
                          color: appTheme.primary.computeLuminance() > 0.45
                              ? const Color(0xFF0A0A0C)
                              : Colors.white,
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

  Widget _verticalDivider(AppThemeExtension appTheme) {
    return Container(
      height: 28.0,
      width: 1.0,
      margin: const EdgeInsets.symmetric(horizontal: 14.0),
      color: appTheme.border.withValues(alpha: 0.65),
    );
  }

  Widget _metricItem(CapsuleMetric metric, AppThemeExtension appTheme) {
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 2.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            metric.value,
            style: GoogleFonts.inter(
              fontSize: 19.0,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
              color: appTheme.text,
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
                  color: appTheme.mutedText,
                ),
              ),
              if (metric.onTap != null) ...[
                const SizedBox(width: 3.0),
                Icon(
                  Icons.open_in_new_rounded,
                  size: 10.5,
                  color: appTheme.primary.withValues(alpha: 0.85),
                ),
              ],
            ],
          ),
        ],
      ),
    );

    if (metric.onTap == null) return content;

    return Tooltip(
      message: metric.tooltip ?? 'Open ${metric.label}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: metric.onTap,
          borderRadius: BorderRadius.circular(12.0),
          hoverColor: appTheme.primary.withValues(alpha: 0.10),
          child: content,
        ),
      ),
    );
  }
}
