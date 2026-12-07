import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';

class VaultPinPad extends StatelessWidget {
  final ValueChanged<String> onDigitPressed;
  final VoidCallback onBackspacePressed;
  final VoidCallback? onBiometricPressed;
  final VoidCallback? onSubmitPressed;
  final bool showBiometric;
  final bool showSubmit;
  final bool enabled;

  const VaultPinPad({
    super.key,
    required this.onDigitPressed,
    required this.onBackspacePressed,
    this.onBiometricPressed,
    this.onSubmitPressed,
    this.showBiometric = false,
    this.showSubmit = false,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320.0),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final buttonSize = constraints.maxWidth < 236.0
              ? ((constraints.maxWidth - 20.0) / 3).clamp(48.0, 68.0)
              : 72.0;

          return Opacity(
            opacity: enabled ? 1.0 : 0.45,
            child: Column(
              children: [
                _buildRow(context, appTheme, ['1', '2', '3'], buttonSize),
                const SizedBox(height: AppSpacing.md),
                _buildRow(context, appTheme, ['4', '5', '6'], buttonSize),
                const SizedBox(height: AppSpacing.md),
                _buildRow(context, appTheme, ['7', '8', '9'], buttonSize),
                const SizedBox(height: AppSpacing.md),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    // Left action: Biometrics or Submit or blank
                    SizedBox(
                      width: buttonSize,
                      height: buttonSize,
                      child: showBiometric && onBiometricPressed != null
                          ? _buildActionButton(
                              context,
                              appTheme,
                              icon: Icons.fingerprint_rounded,
                              onPressed: enabled ? onBiometricPressed : null,
                              tooltip: 'Unlock with Biometrics',
                              size: buttonSize,
                            )
                          : (showSubmit && onSubmitPressed != null
                              ? _buildActionButton(
                                  context,
                                  appTheme,
                                  icon: Icons.check_rounded,
                                  onPressed: enabled ? onSubmitPressed : null,
                                  tooltip: 'Submit PIN',
                                  size: buttonSize,
                                )
                              : const SizedBox.shrink()),
                    ),

                    // Zero
                    _buildDigitButton(context, appTheme, '0', buttonSize),

                    // Right action: Backspace
                    SizedBox(
                      width: buttonSize,
                      height: buttonSize,
                      child: _buildActionButton(
                        context,
                        appTheme,
                        icon: Icons.backspace_outlined,
                        onPressed: enabled ? onBackspacePressed : null,
                        tooltip: 'Delete Digit',
                        size: buttonSize,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildRow(
    BuildContext context,
    AppThemeExtension appTheme,
    List<String> digits,
    double size,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: digits
          .map((d) => _buildDigitButton(context, appTheme, d, size))
          .toList(),
    );
  }

  Widget _buildDigitButton(
    BuildContext context,
    AppThemeExtension appTheme,
    String digit,
    double size,
  ) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled
            ? () {
                HapticFeedback.lightImpact();
                onDigitPressed(digit);
              }
            : null,
        borderRadius: BorderRadius.circular(size / 2),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: appTheme.surfaceHigh.withValues(alpha: appTheme.isDark ? 0.78 : 0.92),
            border: Border.all(
              color: appTheme.border,
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: appTheme.isDark ? 0.25 : 0.06),
                blurRadius: 8.0,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: Text(
            digit,
            style: GoogleFonts.inter(
              fontSize: 26.0,
              fontWeight: FontWeight.w500,
              color: appTheme.text,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton(
    BuildContext context,
    AppThemeExtension appTheme, {
    required IconData icon,
    required VoidCallback? onPressed,
    required String tooltip,
    double size = 72.0,
  }) {
    final content = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onPressed();
              },
        borderRadius: BorderRadius.circular(size / 2),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: appTheme.primary.withValues(alpha: appTheme.isDark ? 0.12 : 0.08),
            border: Border.all(
              color: appTheme.primary.withValues(alpha: 0.35),
              width: 1.0,
            ),
          ),
          alignment: Alignment.center,
          child: Icon(
            icon,
            size: 26.0,
            color: appTheme.primary,
          ),
        ),
      ),
    );

    if (Overlay.maybeOf(context) != null) {
      return Tooltip(message: tooltip, child: content);
    }
    return Semantics(label: tooltip, button: true, child: content);
  }
}
