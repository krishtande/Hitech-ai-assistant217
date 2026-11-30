import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/constants/motion_helper.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';

/// Luxury Glassmorphic Card featuring frosted glass blur and theme-tinted border.
/// Reads tokens directly from the active AppThemeExtension.
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final BorderRadius? borderRadius;
  final double blur;
  final Color? borderColor;
  final Color? backgroundColor;
  final VoidCallback? onTap;
  final List<BoxShadow>? shadows;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.margin,
    this.borderRadius,
    this.blur = 20.0,
    this.borderColor,
    this.backgroundColor,
    this.onTap,
    this.shadows,
  });

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final reduced = MotionHelper.isReduced(context);
    final radius = borderRadius ?? BorderRadius.circular(appTheme.isDark ? 24.0 : 18.0);
    final defaultBorderColor = appTheme.isDark
        ? Colors.white.withValues(alpha: 0.08)
        : appTheme.border;
    final defaultBgColor = !appTheme.isDark
        ? appTheme.surface
        : (reduced
            ? const Color(0xFF16171E).withValues(alpha: 0.96)
            : const Color(0xFF16171E).withValues(alpha: 0.75));

    final innerSurface = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor ?? defaultBgColor,
        borderRadius: radius,
        border: Border.all(
          color: borderColor ?? defaultBorderColor,
          width: 1.0,
        ),
      ),
      child: child,
    );

    Widget cardBody = ClipRRect(
      borderRadius: radius,
      child: (reduced || blur <= 0 || !appTheme.isDark)
          ? innerSurface
          : BackdropFilter(
              filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
              child: innerSurface,
            ),
    );

    if (onTap != null) {
      cardBody = Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          splashColor: appTheme.primary.withValues(alpha: 0.12),
          highlightColor: appTheme.primary.withValues(alpha: 0.06),
          child: cardBody,
        ),
      );
    }

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: shadows ??
            [
              BoxShadow(
                color: Colors.black.withValues(alpha: appTheme.isDark ? 0.30 : 0.04),
                blurRadius: appTheme.isDark ? 20.0 : 12.0,
                offset: Offset(0, appTheme.isDark ? 8 : 3),
              ),
            ],
      ),
      child: cardBody,
    );
  }
}
