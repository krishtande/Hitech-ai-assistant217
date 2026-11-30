import 'package:material_ui/material_ui.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/constants/motion_helper.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';

/// Primary radiant brand-gradient button with micro-scaling interactions.
/// Reads colors and gradients directly from the active theme tokens.
class GoldButton extends StatefulWidget {
  final String text;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double? width;
  final double height;
  final bool isLoading;

  const GoldButton({
    super.key,
    required this.text,
    this.onPressed,
    this.icon,
    this.width,
    this.height = 48.0,
    this.isLoading = false,
  });

  @override
  State<GoldButton> createState() => _GoldButtonState();
}

/// Alias for GoldButton conforming to standard component taxonomy
typedef PrimaryButton = GoldButton;

class _GoldButtonState extends State<GoldButton> {
  bool _isHovered = false;
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final reduced = MotionHelper.isReduced(context);
    final isEnabled = widget.onPressed != null && !widget.isLoading;
    final foregroundColor = Theme.of(context).colorScheme.onPrimary;

    final scale = reduced
        ? 1.0
        : _isPressed
            ? 0.965
            : _isHovered
                ? 1.02
                : 1.0;

    return MouseRegion(
      cursor: isEnabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTapDown: (_) {
          if (isEnabled) setState(() => _isPressed = true);
        },
        onTapUp: (_) {
          if (isEnabled) setState(() => _isPressed = false);
        },
        onTapCancel: () {
          if (isEnabled) setState(() => _isPressed = false);
        },
        onTap: isEnabled ? widget.onPressed : null,
        child: AnimatedScale(
          scale: scale,
          duration: MotionHelper.duration(reduced, AppDurations.fast),
          curve: MotionHelper.curve(reduced),
          child: AnimatedContainer(
            duration: MotionHelper.duration(reduced, AppDurations.normal),
            width: widget.width,
            constraints: BoxConstraints(
              minHeight: widget.height,
              minWidth: widget.width ?? 0.0,
            ),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
            decoration: BoxDecoration(
              color: !appTheme.isDark && isEnabled ? appTheme.primary : null,
              gradient: appTheme.isDark || !isEnabled
                  ? (isEnabled
                      ? appTheme.brandGradient
                      : LinearGradient(
                          colors: [
                            appTheme.primary.withValues(alpha: 0.35),
                            appTheme.secondary.withValues(alpha: 0.25),
                          ],
                        ))
                  : null,
              borderRadius: BorderRadius.circular(12.0),
              boxShadow: isEnabled
                  ? [
                      BoxShadow(
                        color: (appTheme.isDark ? appTheme.glowColor : appTheme.primary)
                            .withValues(
                          alpha: appTheme.isDark
                              ? (_isHovered ? 0.32 : 0.18)
                              : (_isHovered ? 0.20 : 0.10),
                        ),
                        blurRadius: appTheme.isDark ? (_isHovered ? 18.0 : 10.0) : 8.0,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: widget.width != null ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.isLoading)
                  SizedBox(
                    width: 20.0,
                    height: 20.0,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      valueColor: AlwaysStoppedAnimation<Color>(foregroundColor),
                    ),
                  )
                else ...[
                  if (widget.icon != null) ...[
                    Icon(
                      widget.icon,
                      size: 18.0,
                      color: foregroundColor,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  Flexible(
                    child: Text(
                      widget.text,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14.0,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                        color: foregroundColor,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
