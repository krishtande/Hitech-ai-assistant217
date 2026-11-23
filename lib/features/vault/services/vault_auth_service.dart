import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:hitech/features/vault/services/vault_crypto_service.dart';

/// Authentication service for the Private Vault supporting PIN verification and
/// platform biometric authentication (Face ID / Fingerprint / Windows Hello).
class VaultAuthService {
  final VaultCryptoService _crypto;
  final LocalAuthentication _localAuth;

  final bool? _biometricsOverride;

  VaultAuthService({
    VaultCryptoService? crypto,
    LocalAuthentication? localAuth,
    bool? biometricsOverride,
  })  : _crypto = crypto ?? VaultCryptoService(),
        _localAuth = localAuth ?? LocalAuthentication(),
        _biometricsOverride = biometricsOverride;

  VaultCryptoService get crypto => _crypto;

  /// Whether a vault master PIN has been initialized.
  Future<bool> isPinConfigured() => _crypto.isPinSet();

  /// Sets up initial PIN.
  Future<void> setupPin(String pin) => _crypto.setupPin(pin);

  /// Verifies PIN against stored salted hash.
  Future<bool> verifyPin(String pin) => _crypto.verifyPin(pin);

  /// Checks if biometrics are supported and enrolled on this device.
  Future<bool> canUseBiometrics() async {
    if (_biometricsOverride != null) return _biometricsOverride;
    try {
      final isSupported = await _localAuth.isDeviceSupported().timeout(
        const Duration(milliseconds: 200),
        onTimeout: () => false,
      );
      if (!isSupported) return false;
      final canCheck = await _localAuth.canCheckBiometrics.timeout(
        const Duration(milliseconds: 200),
        onTimeout: () => false,
      );
      return canCheck;
    } on PlatformException catch (e) {
      debugPrint('[VaultAuth] Biometric check error: $e');
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Attempts biometric authentication.
  Future<bool> authenticateBiometrics({String reason = 'Authenticate to unlock your Private Vault'}) async {
    try {
      final canCheck = await canUseBiometrics();
      if (!canCheck) return false;

      return await _localAuth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: true,
          useErrorDialogs: true,
        ),
      );
    } on PlatformException catch (e) {
      debugPrint('[VaultAuth] Biometric authentication error: $e');
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Resets the vault PIN and credentials.
  Future<void> resetVault() => _crypto.resetVault();
}
