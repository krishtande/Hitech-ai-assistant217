import 'package:material_ui/material_ui.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';

/// Luxury input field with frosted surface and theme-colored focus aura.
/// Reads colors and borders directly from the active AppThemeExtension.
class LuxuryTextField extends StatefulWidget {
  final String? hintText;
  final String? labelText;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final bool obscureText;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final TextInputType keyboardType;
  final bool autofocus;
  final FocusNode? focusNode;
  final int? maxLines;
  final int? minLines;
  final TextInputAction? textInputAction;

  const LuxuryTextField({
    super.key,
    this.hintText,
    this.labelText,
    this.controller,
    this.onChanged,
    this.obscureText = false,
    this.prefixIcon,
    this.suffixIcon,
    this.keyboardType = TextInputType.text,
    this.autofocus = false,
    this.focusNode,
    this.maxLines = 1,
    this.minLines,
    this.textInputAction,
  });

  @override
  State<LuxuryTextField> createState() => _LuxuryTextFieldState();
}

class _LuxuryTextFieldState extends State<LuxuryTextField> {
  FocusNode? _internalFocusNode;
  FocusNode get _effectiveFocusNode => widget.focusNode ?? (_internalFocusNode ??= FocusNode());
  bool _isFocused = false;

  @override
  void initState() {
    super.initState();
    _effectiveFocusNode.addListener(_handleFocusChange);
  }

  void _handleFocusChange() {
    if (mounted) {
      setState(() => _isFocused = _effectiveFocusNode.hasFocus);
    }
  }

  @override
  void didUpdateWidget(LuxuryTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusNode != oldWidget.focusNode) {
      oldWidget.focusNode?.removeListener(_handleFocusChange);
      _effectiveFocusNode.addListener(_handleFocusChange);
    }
  }

  @override
  void dispose() {
    _effectiveFocusNode.removeListener(_handleFocusChange);
    _internalFocusNode?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;

    final bgColor = appTheme.isDark ? appTheme.surfaceHigh.withValues(alpha: 0.7) : appTheme.surface;
    final unfocusedBorder = appTheme.border;
    final focusedBorder = appTheme.primary;
    final textColor = appTheme.text;
    final hintColor = appTheme.mutedText;

    return AnimatedContainer(
      duration: AppDurations.normal,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: AppRadius.mdBorderRadius,
        border: Border.all(
          color: _isFocused ? focusedBorder : unfocusedBorder,
          width: _isFocused ? 1.4 : 1.0,
        ),
        boxShadow: _isFocused
            ? [
                BoxShadow(
                  color: appTheme.glowColor.withValues(alpha: 0.22),
                  blurRadius: 16.0,
                  spreadRadius: 0.0,
                ),
              ]
            : null,
      ),
      child: TextField(
        controller: widget.controller,
        focusNode: _effectiveFocusNode,
        onChanged: widget.onChanged,
        obscureText: widget.obscureText,
        keyboardType: widget.keyboardType,
        autofocus: widget.autofocus,
        maxLines: widget.maxLines,
        minLines: widget.minLines,
        textInputAction: widget.textInputAction,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 14.5,
          color: textColor,
        ),
        cursorColor: appTheme.primary,
        decoration: InputDecoration(
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.md,
          ),
          hintText: widget.hintText,
          labelText: widget.labelText,
          hintStyle: TextStyle(
            fontFamily: 'Inter',
            fontSize: 14.0,
            color: hintColor.withValues(alpha: 0.7),
          ),
          labelStyle: TextStyle(
            fontFamily: 'Inter',
            fontSize: 14.0,
            color: _isFocused ? focusedBorder : hintColor,
          ),
          prefixIcon: widget.prefixIcon != null
              ? IconTheme(
                  data: IconThemeData(
                    color: _isFocused ? focusedBorder : hintColor,
                    size: 20.0,
                  ),
                  child: widget.prefixIcon!,
                )
              : null,
          suffixIcon: widget.suffixIcon != null
              ? IconTheme(
                  data: IconThemeData(
                    color: _isFocused ? focusedBorder : hintColor,
                    size: 20.0,
                  ),
                  child: widget.suffixIcon!,
                )
              : null,
        ),
      ),
    );
  }
}
