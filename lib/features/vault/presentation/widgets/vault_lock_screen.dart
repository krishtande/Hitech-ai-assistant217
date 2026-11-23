import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/vault/presentation/widgets/vault_pin_pad.dart';
import 'package:hitech/features/vault/state/vault_controller.dart';
import 'package:hitech/shared/widgets/glass_card.dart';

class VaultLockScreen extends ConsumerStatefulWidget {
  const VaultLockScreen({super.key});

  @override
  ConsumerState<VaultLockScreen> createState() => _VaultLockScreenState();
}

class _VaultLockScreenState extends ConsumerState<VaultLockScreen> {
  final List<String> _enteredDigits = [];
  final FocusNode _focusNode = FocusNode();
  static const int _pinLength = 6;

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _onDigit(String digit) {
    if (_enteredDigits.length < _pinLength) {
      setState(() {
        _enteredDigits.add(digit);
      });

      if (_enteredDigits.length == _pinLength) {
        final pin = _enteredDigits.join();
        // Clear digits for next step or retry
        setState(() {
          _enteredDigits.clear();
        });
        ref.read(vaultControllerProvider.notifier).submitPin(pin);
      }
    }
  }

  void _onBackspace() {
    if (_enteredDigits.isNotEmpty) {
      setState(() {
        _enteredDigits.removeLast();
      });
    }
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.backspace || key == LogicalKeyboardKey.delete) {
      _onBackspace();
      return KeyEventResult.handled;
    }

    final char = event.character;
    if (char != null && char.length == 1 && RegExp(r'^[0-9]$').hasMatch(char)) {
      _onDigit(char);
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.digit0 || key == LogicalKeyboardKey.numpad0) {
      _onDigit('0');
      return KeyEventResult.handled;
    } else if (key == LogicalKeyboardKey.digit1 || key == LogicalKeyboardKey.numpad1) {
      _onDigit('1');
      return KeyEventResult.handled;
    } else if (key == LogicalKeyboardKey.digit2 || key == LogicalKeyboardKey.numpad2) {
      _onDigit('2');
      return KeyEventResult.handled;
    } else if (key == LogicalKeyboardKey.digit3 || key == LogicalKeyboardKey.numpad3) {
      _onDigit('3');
      return KeyEventResult.handled;
    } else if (key == LogicalKeyboardKey.digit4 || key == LogicalKeyboardKey.numpad4) {
      _onDigit('4');
      return KeyEventResult.handled;
    } else if (key == LogicalKeyboardKey.digit5 || key == LogicalKeyboardKey.numpad5) {
      _onDigit('5');
      return KeyEventResult.handled;
    } else if (key == LogicalKeyboardKey.digit6 || key == LogicalKeyboardKey.numpad6) {
      _onDigit('6');
      return KeyEventResult.handled;
    } else if (key == LogicalKeyboardKey.digit7 || key == LogicalKeyboardKey.numpad7) {
      _onDigit('7');
      return KeyEventResult.handled;
    } else if (key == LogicalKeyboardKey.digit8 || key == LogicalKeyboardKey.numpad8) {
      _onDigit('8');
      return KeyEventResult.handled;
    } else if (key == LogicalKeyboardKey.digit9 || key == LogicalKeyboardKey.numpad9) {
      _onDigit('9');
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(vaultControllerProvider);
    final notifier = ref.read(vaultControllerProvider.notifier);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;

    String promptTitle;
    String promptSubtitle;

    if (state.isSettingUp) {
      if (state.setupStep == 1) {
        promptTitle = 'Create Master Vault PIN';
        promptSubtitle = 'Choose a 6-digit key to lock and decrypt on-device data.';
      } else {
        promptTitle = 'Confirm Master PIN';
        promptSubtitle = 'Re-enter your 6-digit PIN to finalize vault creation.';
      }
    } else {
      promptTitle = 'Private Executive Vault';
      promptSubtitle = 'All chats and transcripts are encrypted at rest on this device.';
    }

    return Center(
      child: Focus(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: _handleKeyEvent,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xxl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480.0),
          child: GlassCard(
            padding: const EdgeInsets.all(AppSpacing.xxl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Luxury Shield Icon
                Container(
                  width: 64.0,
                  height: 64.0,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [
                        gold.withValues(alpha: 0.25),
                        gold.withValues(alpha: 0.05),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    border: Border.all(
                      color: gold.withValues(alpha: 0.5),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: gold.withValues(alpha: 0.2),
                        blurRadius: 20.0,
                        spreadRadius: 2.0,
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.lock_outline_rounded,
                    color: gold,
                    size: 30.0,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Security Banner
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
                  decoration: BoxDecoration(
                    color: gold.withValues(alpha: 0.12),
                    borderRadius: AppRadius.pillBorderRadius,
                    border: Border.all(color: gold.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    'ZERO-KNOWLEDGE AES-256-GCM · ON-DEVICE VAULT',
                    style: GoogleFonts.inter(
                      fontSize: 10.0,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                      color: gold,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Title
                Text(
                  promptTitle,
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 24.0,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xs),

                // Subtitle
                Text(
                  promptSubtitle,
                  style: GoogleFonts.inter(
                    fontSize: 13.0,
                    color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xl),

                // PIN Visual Dots
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(_pinLength, (index) {
                    final isFilled = index < _enteredDigits.length;
                    return AnimatedContainer(
                      duration: AppDurations.fast,
                      margin: const EdgeInsets.symmetric(horizontal: 8.0),
                      width: isFilled ? 16.0 : 14.0,
                      height: isFilled ? 16.0 : 14.0,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isFilled ? gold : Colors.transparent,
                        border: Border.all(
                          color: isFilled ? gold : (isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
                          width: 1.5,
                        ),
                        boxShadow: isFilled
                            ? [
                                BoxShadow(
                                  color: gold.withValues(alpha: 0.4),
                                  blurRadius: 8.0,
                                  spreadRadius: 1.0,
                                ),
                              ]
                            : null,
                      ),
                    );
                  }),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Error Message if present
                if (state.errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 8.0),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF43F5E).withValues(alpha: 0.15),
                      borderRadius: AppRadius.smBorderRadius,
                      border: Border.all(color: const Color(0xFFF43F5E).withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.error_outline_rounded, size: 16.0, color: Color(0xFFF43F5E)),
                        const SizedBox(width: 8.0),
                        Flexible(
                          child: Text(
                            state.errorMessage!,
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              color: const Color(0xFFF43F5E),
                              fontWeight: FontWeight.w500,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                // Luxury Numeric Pad
                VaultPinPad(
                  onDigitPressed: _onDigit,
                  onBackspacePressed: _onBackspace,
                  showBiometric: state.canBiometrics && !state.isSettingUp,
                  onBiometricPressed: () => notifier.unlockWithBiometrics(),
                ),

                if (state.canBiometrics && !state.isSettingUp) ...[
                  const SizedBox(height: AppSpacing.lg),
                  TextButton.icon(
                    onPressed: () => notifier.unlockWithBiometrics(),
                    icon: Icon(Icons.fingerprint_rounded, color: gold, size: 20.0),
                    label: Text(
                      'Use Biometrics (Touch ID / Face ID / Windows Hello)',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: gold,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
  }
}
