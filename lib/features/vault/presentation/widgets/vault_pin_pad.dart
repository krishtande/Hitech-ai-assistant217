import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';

class VaultPinPad extends StatelessWidget {
  final ValueChanged<String> onDigitPressed;
  final VoidCallback onBackspacePressed;
  final VoidCallback? onBiometricPressed;
  final bool showBiometric;

  const VaultPinPad({
    super.key,
    required this.onDigitPressed,
    required this.onBackspacePressed,
    this.onBiometricPressed,
    this.showBiometric = false,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320.0),
      child: Column(
        children: [
          _buildRow(context, ['1', '2', '3']),
          const SizedBox(height: AppSpacing.md),
          _buildRow(context, ['4', '5', '6']),
          const SizedBox(height: AppSpacing.md),
          _buildRow(context, ['7', '8', '9']),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              // Left action: Biometrics or blank
              SizedBox(
                width: 72.0,
                height: 72.0,
                child: showBiometric && onBiometricPressed != null
                    ? _buildActionButton(
                        context,
                        icon: Icons.fingerprint_rounded,
                        onPressed: onBiometricPressed!,
                        tooltip: 'Unlock with Biometrics',
                      )
                    : const SizedBox.shrink(),
              ),

              // Zero
              _buildDigitButton(context, '0'),

              // Right action: Backspace
              SizedBox(
                width: 72.0,
                height: 72.0,
                child: _buildActionButton(
                  context,
                  icon: Icons.backspace_outlined,
                  onPressed: onBackspacePressed,
                  tooltip: 'Delete Digit',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRow(BuildContext context, List<String> digits) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: digits.map((d) => _buildDigitButton(context, d)).toList(),
    );
  }

  Widget _buildDigitButton(BuildContext context, String digit) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          onDigitPressed(digit);
        },
        borderRadius: BorderRadius.circular(36.0),
        child: Container(
          width: 72.0,
          height: 72.0,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isDark
                ? AppColors.onyxSurfaceElevated.withValues(alpha: 0.7)
                : AppColors.pearlSurfaceElevated,
            border: Border.all(
              color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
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
              color: textColor,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton(
    BuildContext context, {
    required IconData icon,
    required VoidCallback onPressed,
    required String tooltip,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onPressed();
        },
        borderRadius: BorderRadius.circular(36.0),
        child: Container(
          width: 72.0,
          height: 72.0,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: gold.withValues(alpha: isDark ? 0.08 : 0.05),
            border: Border.all(
              color: gold.withValues(alpha: 0.25),
              width: 1.0,
            ),
          ),
          alignment: Alignment.center,
          child: Icon(icon, color: gold, size: 24.0),
        ),
      ),
    );
  }
}
