import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/vault/presentation/widgets/vault_pin_pad.dart';
import 'package:hitech/shared/widgets/glass_card.dart';

/// Shared theme-aware HiTech PIN + Biometrics Lock Card used by both
/// Private Vault (`VaultLockScreen`) and App-wide Security Lock (`AppLockGate`).
class SecurityPinLockCard extends StatefulWidget {
  final String badgeText;
  final String title;
  final String subtitle;
  final int pinLength;
  final bool allowLengthSelector;
  final ValueChanged<int>? onSelectPinLength;
  final ValueChanged<String> onSubmitPin;
  final bool showBiometrics;
  final bool biometricsDisabledInSettings;
  final bool biometricsUnsupported;
  final VoidCallback? onBiometricPressed;
  final String? errorMessage;
  final int lockoutRemainingSeconds;
  final int failedAttempts;
  final bool isSetupMode;

  const SecurityPinLockCard({
    super.key,
    required this.badgeText,
    required this.title,
    required this.subtitle,
    required this.pinLength,
    this.allowLengthSelector = false,
    this.onSelectPinLength,
    required this.onSubmitPin,
    this.showBiometrics = false,
    this.biometricsDisabledInSettings = false,
    this.biometricsUnsupported = false,
    this.onBiometricPressed,
    this.errorMessage,
    this.lockoutRemainingSeconds = 0,
    this.failedAttempts = 0,
    this.isSetupMode = false,
  });

  @override
  State<SecurityPinLockCard> createState() => _SecurityPinLockCardState();
}

class _SecurityPinLockCardState extends State<SecurityPinLockCard> {
  final List<String> _enteredDigits = [];
  final FocusNode _focusNode = FocusNode();

  bool get _isLockedOut => widget.lockoutRemainingSeconds > 0;

  @override
  void didUpdateWidget(covariant SecurityPinLockCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pinLength != widget.pinLength ||
        oldWidget.isSetupMode != widget.isSetupMode ||
        (!oldWidget.lockoutRemainingSeconds.isNegative && _isLockedOut)) {
      if (_enteredDigits.length > widget.pinLength) {
        _enteredDigits.removeRange(widget.pinLength, _enteredDigits.length);
      }
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _onDigit(String digit) {
    if (_isLockedOut) return;
    if (_enteredDigits.length < widget.pinLength) {
      setState(() {
        _enteredDigits.add(digit);
      });

      if (_enteredDigits.length == widget.pinLength) {
        _submitNow();
      }
    }
  }

  void _submitNow() {
    if (_isLockedOut || _enteredDigits.length < 4) return;
    final pin = _enteredDigits.join();
    setState(() {
      _enteredDigits.clear();
    });
    widget.onSubmitPin(pin);
  }

  void _onBackspace() {
    if (_isLockedOut) return;
    if (_enteredDigits.isNotEmpty) {
      setState(() {
        _enteredDigits.removeLast();
      });
    }
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (_isLockedOut) return KeyEventResult.handled;

    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.backspace || key == LogicalKeyboardKey.delete) {
      _onBackspace();
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) {
      if (_enteredDigits.length >= 4) {
        _submitNow();
        return KeyEventResult.handled;
      }
    }

    final char = event.character;
    if (char != null && char.length == 1 && RegExp(r'^[0-9]$').hasMatch(char)) {
      _onDigit(char);
      return KeyEventResult.handled;
    }

    final digitMap = <LogicalKeyboardKey, String>{
      LogicalKeyboardKey.digit0: '0',
      LogicalKeyboardKey.numpad0: '0',
      LogicalKeyboardKey.digit1: '1',
      LogicalKeyboardKey.numpad1: '1',
      LogicalKeyboardKey.digit2: '2',
      LogicalKeyboardKey.numpad2: '2',
      LogicalKeyboardKey.digit3: '3',
      LogicalKeyboardKey.numpad3: '3',
      LogicalKeyboardKey.digit4: '4',
      LogicalKeyboardKey.numpad4: '4',
      LogicalKeyboardKey.digit5: '5',
      LogicalKeyboardKey.numpad5: '5',
      LogicalKeyboardKey.digit6: '6',
      LogicalKeyboardKey.numpad6: '6',
      LogicalKeyboardKey.digit7: '7',
      LogicalKeyboardKey.numpad7: '7',
      LogicalKeyboardKey.digit8: '8',
      LogicalKeyboardKey.numpad8: '8',
      LogicalKeyboardKey.digit9: '9',
      LogicalKeyboardKey.numpad9: '9',
    };

    final mapped = digitMap[key];
    if (mapped != null) {
      _onDigit(mapped);
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final accent = appTheme.primary;
    final errorColor = appTheme.error;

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
                  // Theme-adaptive Shield / Lock Crest
                  Container(
                    width: 66.0,
                    height: 66.0,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [
                          (_isLockedOut ? errorColor : accent).withValues(alpha: 0.28),
                          accent.withValues(alpha: 0.06),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      border: Border.all(
                        color: (_isLockedOut ? errorColor : accent).withValues(alpha: 0.55),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: (_isLockedOut ? errorColor : appTheme.glowColor)
                              .withValues(alpha: 0.25),
                          blurRadius: 22.0,
                          spreadRadius: 2.0,
                        ),
                      ],
                    ),
                    child: Icon(
                      _isLockedOut
                          ? Icons.timer_off_rounded
                          : (widget.isSetupMode
                              ? Icons.enhanced_encryption_rounded
                              : Icons.lock_outline_rounded),
                      color: _isLockedOut ? errorColor : accent,
                      size: 30.0,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // Security Banner
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: AppRadius.pillBorderRadius,
                      border: Border.all(color: accent.withValues(alpha: 0.35)),
                    ),
                    child: Text(
                      widget.badgeText,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        fontSize: 10.0,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                        color: accent,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Title
                  Text(
                    widget.title,
                    style: GoogleFonts.playfairDisplay(
                      fontSize: 24.0,
                      fontWeight: FontWeight.w700,
                      color: appTheme.text,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xs),

                  // Subtitle
                  Text(
                    widget.subtitle,
                    style: GoogleFonts.inter(
                      fontSize: 13.0,
                      color: appTheme.mutedText,
                    ),
                    textAlign: TextAlign.center,
                  ),

                  // Optional 4 / 5 / 6 Digit Selector during Initial Setup
                  if (widget.allowLengthSelector && widget.onSelectPinLength != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      spacing: 8.0,
                      children: [4, 5, 6].map((len) {
                        final isSelected = widget.pinLength == len;
                        final fg = accent.computeLuminance() > 0.45
                            ? const Color(0xFF0A0A0C)
                            : Colors.white;
                        return Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () {
                              setState(() => _enteredDigits.clear());
                              widget.onSelectPinLength!(len);
                            },
                            borderRadius: BorderRadius.circular(18.0),
                            child: AnimatedContainer(
                              duration: AppDurations.fast,
                              padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
                              decoration: BoxDecoration(
                                color: isSelected ? accent : appTheme.surfaceHigh,
                                borderRadius: BorderRadius.circular(18.0),
                                border: Border.all(
                                  color: isSelected ? accent : appTheme.border,
                                ),
                              ),
                              child: Text(
                                '$len Digits',
                                style: GoogleFonts.inter(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: isSelected ? fg : appTheme.mutedText,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],

                  const SizedBox(height: AppSpacing.xl),

                  // PIN Visual Dots
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(widget.pinLength, (index) {
                      final isFilled = index < _enteredDigits.length;
                      return AnimatedContainer(
                        duration: AppDurations.fast,
                        margin: const EdgeInsets.symmetric(horizontal: 7.0),
                        width: isFilled ? 16.0 : 14.0,
                        height: isFilled ? 16.0 : 14.0,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isFilled ? accent : Colors.transparent,
                          border: Border.all(
                            color: isFilled ? accent : appTheme.border,
                            width: 1.5,
                          ),
                          boxShadow: isFilled
                              ? [
                                  BoxShadow(
                                    color: accent.withValues(alpha: 0.4),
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

                  // Cooldown Lockout or Error Banner
                  if (_isLockedOut) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
                      decoration: BoxDecoration(
                        color: errorColor.withValues(alpha: 0.14),
                        borderRadius: AppRadius.smBorderRadius,
                        border: Border.all(color: errorColor.withValues(alpha: 0.45)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.lock_clock_rounded, size: 18.0, color: errorColor),
                          const SizedBox(width: 8.0),
                          Expanded(
                            child: Text(
                              '5 galat attempts. Security cooldown active: '
                              '${widget.lockoutRemainingSeconds}s baaki hain.',
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                color: errorColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ] else if (widget.errorMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 8.0),
                      decoration: BoxDecoration(
                        color: errorColor.withValues(alpha: 0.14),
                        borderRadius: AppRadius.smBorderRadius,
                        border: Border.all(color: errorColor.withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.error_outline_rounded, size: 16.0, color: errorColor),
                          const SizedBox(width: 8.0),
                          Flexible(
                            child: Text(
                              widget.errorMessage!,
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                color: errorColor,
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

                  // Numeric Keypad
                  VaultPinPad(
                    onDigitPressed: _onDigit,
                    onBackspacePressed: _onBackspace,
                    enabled: !_isLockedOut,
                    showBiometric: widget.showBiometrics && !_isLockedOut,
                    onBiometricPressed: widget.onBiometricPressed,
                    showSubmit: _enteredDigits.length >= 4 && !widget.showBiometrics,
                    onSubmitPressed: _submitNow,
                  ),

                  if (widget.showBiometrics && !_isLockedOut) ...[
                    const SizedBox(height: AppSpacing.lg),
                    TextButton.icon(
                      onPressed: widget.onBiometricPressed,
                      icon: Icon(Icons.fingerprint_rounded, color: accent, size: 20.0),
                      label: Text(
                        'Unlock with Biometrics (Face ID / Fingerprint)',
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: accent,
                        ),
                      ),
                    ),
                  ] else if (!widget.isSetupMode &&
                      (widget.biometricsUnsupported || widget.biometricsDisabledInSettings)) ...[
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
                      decoration: BoxDecoration(
                        color: appTheme.surfaceHigh,
                        borderRadius: BorderRadius.circular(12.0),
                        border: Border.all(color: appTheme.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.pin_outlined, size: 14.0, color: appTheme.mutedText),
                          const SizedBox(width: 6.0),
                          Flexible(
                            child: Text(
                              widget.biometricsDisabledInSettings
                                  ? 'Biometric unlock off in Settings · Enter PIN'
                                  : 'PIN fallback active (no biometric sensor)',
                              style: GoogleFonts.inter(
                                fontSize: 11.5,
                                color: appTheme.mutedText,
                              ),
                            ),
                          ),
                        ],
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
