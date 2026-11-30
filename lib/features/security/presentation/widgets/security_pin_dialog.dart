import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/security/state/app_lock_controller.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';
import 'package:hitech/features/vault/services/vault_crypto_service.dart';
import 'package:hitech/features/vault/state/vault_controller.dart';

enum PinDialogMode {
  setup,
  change,
  remove,
}

/// Secure modal dialog for setting, changing, or removing a 4-6 digit Security PIN.
/// Never stores or logs plaintext PIN values.
class SecurityPinDialog extends ConsumerStatefulWidget {
  final PinDialogMode mode;

  const SecurityPinDialog({
    super.key,
    required this.mode,
  });

  static Future<bool> show(
    BuildContext context, {
    required PinDialogMode mode,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => SecurityPinDialog(mode: mode),
    );
    return result ?? false;
  }

  @override
  ConsumerState<SecurityPinDialog> createState() => _SecurityPinDialogState();
}

class _SecurityPinDialogState extends ConsumerState<SecurityPinDialog> {
  final TextEditingController _currentPinCtrl = TextEditingController();
  final TextEditingController _newPinCtrl = TextEditingController();
  final TextEditingController _confirmPinCtrl = TextEditingController();

  bool _isBusy = false;
  String? _errorText;

  @override
  void dispose() {
    _currentPinCtrl.dispose();
    _newPinCtrl.dispose();
    _confirmPinCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isBusy) return;
    setState(() => _errorText = null);

    final vaultNotifier = ref.read(vaultControllerProvider.notifier);
    final appLockNotifier = ref.read(appLockControllerProvider.notifier);
    final settingsNotifier = ref.read(settingsControllerProvider.notifier);

    if (widget.mode == PinDialogMode.setup) {
      final newPin = _newPinCtrl.text.trim();
      final confirmPin = _confirmPinCtrl.text.trim();

      if (!VaultCryptoService.isValidPinFormat(newPin)) {
        setState(() => _errorText = 'PIN must be 4 to 6 numeric digits.');
        return;
      }
      if (newPin != confirmPin) {
        setState(() => _errorText = 'PINs do not match.');
        return;
      }

      setState(() => _isBusy = true);
      try {
        await vaultNotifier.setupCustomPin(newPin);
        await appLockNotifier.refreshAuthState(keepUnlocked: true);
        if (mounted) Navigator.of(context).pop(true);
      } catch (e) {
        if (mounted) {
          setState(() {
            _isBusy = false;
            _errorText = 'Could not save PIN: $e';
          });
        }
      }
      return;
    }

    if (widget.mode == PinDialogMode.change) {
      final currentPin = _currentPinCtrl.text.trim();
      final newPin = _newPinCtrl.text.trim();
      final confirmPin = _confirmPinCtrl.text.trim();

      if (!VaultCryptoService.isValidPinFormat(currentPin)) {
        setState(() => _errorText = 'Enter your valid current 4-6 digit PIN.');
        return;
      }
      if (!VaultCryptoService.isValidPinFormat(newPin)) {
        setState(() => _errorText = 'New PIN must be 4 to 6 numeric digits.');
        return;
      }
      if (newPin != confirmPin) {
        setState(() => _errorText = 'New PIN and confirmation do not match.');
        return;
      }

      setState(() => _isBusy = true);
      final err = await vaultNotifier.changePin(
        currentPin: currentPin,
        newPin: newPin,
      );
      if (err != null) {
        if (mounted) {
          setState(() {
            _isBusy = false;
            _errorText = err;
          });
        }
        return;
      }
      await appLockNotifier.refreshAuthState(keepUnlocked: true);
      if (mounted) Navigator.of(context).pop(true);
      return;
    }

    // PinDialogMode.remove
    final currentPin = _currentPinCtrl.text.trim();
    if (!VaultCryptoService.isValidPinFormat(currentPin)) {
      setState(() => _errorText = 'Enter your current 4-6 digit PIN to remove.');
      return;
    }

    setState(() => _isBusy = true);
    final err = await vaultNotifier.removePin(currentPin: currentPin);
    if (err != null) {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _errorText = err;
        });
      }
      return;
    }
    await settingsNotifier.toggleAppLockEnabled(false);
    await appLockNotifier.refreshAuthState(keepUnlocked: true);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final primaryFg = appTheme.primary.computeLuminance() > 0.45
        ? const Color(0xFF0A0A0C)
        : Colors.white;

    final title = switch (widget.mode) {
      PinDialogMode.setup => 'Set 4-6 Digit Security PIN',
      PinDialogMode.change => 'Change Security PIN',
      PinDialogMode.remove => 'Remove Security PIN',
    };

    final subtitle = switch (widget.mode) {
      PinDialogMode.setup =>
        'Stored as a salted SHA-256 hash inside secure storage (never plaintext).',
      PinDialogMode.change =>
        'Verify your current PIN and enter a new 4-6 digit PIN.',
      PinDialogMode.remove =>
        'Verify your current PIN to disable PIN lock across App & Vault.',
    };

    return AlertDialog(
      backgroundColor: appTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20.0),
        side: BorderSide(color: appTheme.border),
      ),
      title: Row(
        children: [
          Icon(
            widget.mode == PinDialogMode.remove
                ? Icons.lock_open_rounded
                : Icons.password_rounded,
            color: widget.mode == PinDialogMode.remove ? appTheme.error : appTheme.primary,
          ),
          const SizedBox(width: 10.0),
          Expanded(
            child: Text(
              title,
              style: GoogleFonts.playfairDisplay(
                color: appTheme.text,
                fontSize: 19.0,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400.0),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                subtitle,
                style: GoogleFonts.inter(
                  color: appTheme.mutedText,
                  fontSize: 12.5,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16.0),
              if (widget.mode != PinDialogMode.setup) ...[
                _pinField(
                  key: const Key('current_pin_input'),
                  controller: _currentPinCtrl,
                  label: 'Current PIN (4-6 digits)',
                  appTheme: appTheme,
                ),
                const SizedBox(height: 12.0),
              ],
              if (widget.mode != PinDialogMode.remove) ...[
                _pinField(
                  key: const Key('new_pin_input'),
                  controller: _newPinCtrl,
                  label: 'New PIN (4-6 digits)',
                  appTheme: appTheme,
                ),
                const SizedBox(height: 12.0),
                _pinField(
                  key: const Key('confirm_pin_input'),
                  controller: _confirmPinCtrl,
                  label: 'Confirm New PIN',
                  appTheme: appTheme,
                ),
              ],
              if (_errorText != null) ...[
                const SizedBox(height: 12.0),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 8.0),
                  decoration: BoxDecoration(
                    color: appTheme.error.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10.0),
                    border: Border.all(color: appTheme.error.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    _errorText!,
                    style: GoogleFonts.inter(
                      color: appTheme.error,
                      fontSize: 12.0,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isBusy ? null : () => Navigator.of(context).pop(false),
          child: Text('Cancel', style: TextStyle(color: appTheme.mutedText)),
        ),
        ElevatedButton(
          onPressed: _isBusy ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: widget.mode == PinDialogMode.remove ? appTheme.error : appTheme.primary,
            foregroundColor: widget.mode == PinDialogMode.remove ? Colors.white : primaryFg,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11.0)),
          ),
          child: Text(
            widget.mode == PinDialogMode.remove ? 'Remove PIN' : 'Save PIN',
          ),
        ),
      ],
    );
  }

  Widget _pinField({
    required Key key,
    required TextEditingController controller,
    required String label,
    required AppThemeExtension appTheme,
  }) {
    return TextField(
      key: key,
      controller: controller,
      obscureText: true,
      keyboardType: TextInputType.number,
      maxLength: 6,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(6),
      ],
      style: GoogleFonts.inter(
        color: appTheme.text,
        fontSize: 16.0,
        letterSpacing: 4.0,
        fontWeight: FontWeight.w700,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.inter(color: appTheme.mutedText, fontSize: 12.5, letterSpacing: 0),
        counterText: '',
        filled: true,
        fillColor: appTheme.surfaceHigh,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12.0),
          borderSide: BorderSide(color: appTheme.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12.0),
          borderSide: BorderSide(color: appTheme.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12.0),
          borderSide: BorderSide(color: appTheme.primary, width: 1.5),
        ),
      ),
    );
  }
}
