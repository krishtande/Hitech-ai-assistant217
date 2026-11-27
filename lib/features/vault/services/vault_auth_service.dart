import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:hitech/features/vault/services/vault_crypto_service.dart';

/// Result returned from PIN verification including brute-force cooldown tracking.
class PinVerificationOutcome {
  final bool isSuccess;
  final int failedAttempts;
  final int remainingAttempts;
  final bool isLockedOut;
  final int lockoutRemainingSeconds;
  final DateTime? lockoutUntil;

  const PinVerificationOutcome({
    required this.isSuccess,
    required this.failedAttempts,
    required this.remainingAttempts,
    required this.isLockedOut,
    required this.lockoutRemainingSeconds,
    this.lockoutUntil,
  });
}

/// Authentication service for the Private Vault & App Security Lock supporting
/// 4-6 digit salted PINs, 5-attempt cooldown lockouts, and platform biometric auth
/// with automatic PIN fallback on unsupported platforms (Web, Linux, Windows without bio).
class VaultAuthService {
  static const int maxFailedAttempts = 5;
  static const Duration defaultLockoutDuration = Duration(seconds: 30);

  final VaultCryptoService _crypto;
  final LocalAuthentication _localAuth;
  final bool? _biometricsOverride;
  bool _disposed = false;
  final List<void Function()> _cancelProbeCallbacks = <void Function()>[];

  VaultAuthService({
    VaultCryptoService? crypto,
    LocalAuthentication? localAuth,
    bool? biometricsOverride,
  })  : _crypto = crypto ?? VaultCryptoService(),
        _localAuth = localAuth ?? LocalAuthentication(),
        _biometricsOverride = biometricsOverride;

  /// Cancels any pending biometric hardware probe timers cleanly on disposal.
  void dispose() {
    _disposed = true;
    final callbacks = List<void Function()>.from(_cancelProbeCallbacks);
    _cancelProbeCallbacks.clear();
    for (final cancel in callbacks) {
      cancel();
    }
  }

  Future<T> _withCancellableTimeout<T>(Future<T> future, T fallback) {
    if (_disposed) return Future<T>.value(fallback);
    final completer = Completer<T>();
    late final Timer timer;
    late final void Function() cancelNow;

    void finish(T value) {
      timer.cancel();
      _cancelProbeCallbacks.remove(cancelNow);
      if (!completer.isCompleted) {
        completer.complete(value);
      }
    }

    cancelNow = () => finish(fallback);
    timer = Timer(const Duration(milliseconds: 250), cancelNow);
    _cancelProbeCallbacks.add(cancelNow);

    future.then(finish).catchError((Object _) => finish(fallback));
    return completer.future;
  }

  VaultCryptoService get crypto => _crypto;

  /// Whether a master PIN is configured in FlutterSecureStorage.
  Future<bool> isPinConfigured() => _crypto.isPinSet();

  /// Configured PIN digit length (4-6). Defaults to 6.
  Future<int> getPinLength() => _crypto.getConfiguredPinLength();

  /// Sets up initial 4-6 digit PIN securely (salted hash only).
  Future<void> setupPin(String pin) => _crypto.setupPin(pin);

  /// Changes PIN after validating the current PIN.
  Future<bool> changePin({
    required String currentPin,
    required String newPin,
  }) =>
      _crypto.changePin(currentPin: currentPin, newPin: newPin);

  /// Removes PIN after validating the current PIN.
  Future<bool> removePin({required String currentPin}) =>
      _crypto.removePin(currentPin: currentPin);

  /// Verifies PIN against stored salted hash.
  Future<bool> verifyPin(String pin) => _crypto.verifyPin(pin);

  /// Returns current persisted failed-attempt / cooldown status.
  Future<({int failedAttempts, bool isLockedOut, int remainingSeconds, DateTime? lockoutUntil})>
      getLockoutStatus({DateTime? now}) async {
    final current = now ?? DateTime.now();
    final saved = await _crypto.readLockoutState();
    if (saved.lockoutUntil != null && saved.lockoutUntil!.isAfter(current)) {
      final rem = saved.lockoutUntil!.difference(current).inSeconds;
      return (
        failedAttempts: saved.failedAttempts,
        isLockedOut: true,
        remainingSeconds: rem < 1 ? 1 : rem,
        lockoutUntil: saved.lockoutUntil,
      );
    }

    // Previous cooldown expired -> clear stale lockout window
    if (saved.lockoutUntil != null && !saved.lockoutUntil!.isAfter(current)) {
      await _crypto.clearLockoutState();
      return (
        failedAttempts: 0,
        isLockedOut: false,
        remainingSeconds: 0,
        lockoutUntil: null,
      );
    }

    return (
      failedAttempts: saved.failedAttempts,
      isLockedOut: false,
      remainingSeconds: 0,
      lockoutUntil: null,
    );
  }

  /// Verifies a PIN while enforcing 5-attempt brute-force cooldown lockouts.
  Future<PinVerificationOutcome> verifyPinWithLockout(
    String pin, {
    DateTime? now,
    Duration? lockoutDuration,
  }) async {
    final current = now ?? DateTime.now();
    final status = await getLockoutStatus(now: current);

    if (status.isLockedOut) {
      return PinVerificationOutcome(
        isSuccess: false,
        failedAttempts: status.failedAttempts,
        remainingAttempts: 0,
        isLockedOut: true,
        lockoutRemainingSeconds: status.remainingSeconds,
        lockoutUntil: status.lockoutUntil,
      );
    }

    final isValid = await verifyPin(pin);
    if (isValid) {
      await _crypto.clearLockoutState();
      return const PinVerificationOutcome(
        isSuccess: true,
        failedAttempts: 0,
        remainingAttempts: maxFailedAttempts,
        isLockedOut: false,
        lockoutRemainingSeconds: 0,
      );
    }

    final nextAttempts = status.failedAttempts + 1;
    if (nextAttempts >= maxFailedAttempts) {
      final duration = lockoutDuration ?? defaultLockoutDuration;
      final until = current.add(duration);
      await _crypto.writeLockoutState(
        failedAttempts: maxFailedAttempts,
        lockoutUntil: until,
      );
      return PinVerificationOutcome(
        isSuccess: false,
        failedAttempts: maxFailedAttempts,
        remainingAttempts: 0,
        isLockedOut: true,
        lockoutRemainingSeconds: duration.inSeconds,
        lockoutUntil: until,
      );
    }

    await _crypto.writeLockoutState(failedAttempts: nextAttempts);
    return PinVerificationOutcome(
      isSuccess: false,
      failedAttempts: nextAttempts,
      remainingAttempts: maxFailedAttempts - nextAttempts,
      isLockedOut: false,
      lockoutRemainingSeconds: 0,
    );
  }

  Future<void> resetLockout() => _crypto.clearLockoutState();

  /// Checks whether biometric hardware is available & enrolled on this device.
  /// Web and Linux automatically return `false` so PIN fallback is always active.
  Future<bool> canUseBiometrics() async {
    if (_biometricsOverride != null) return _biometricsOverride;
    if (kIsWeb) return false;
    if (defaultTargetPlatform == TargetPlatform.linux) return false;

    try {
      final isSupported = await _withCancellableTimeout<bool>(
        _localAuth.isDeviceSupported(),
        false,
      );
      if (!isSupported || _disposed) return false;

      final canCheck = await _withCancellableTimeout<bool>(
        _localAuth.canCheckBiometrics,
        false,
      );
      if (!canCheck || _disposed) return false;

      final available = await _withCancellableTimeout<List<BiometricType>>(
        _localAuth.getAvailableBiometrics(),
        const <BiometricType>[],
      );
      return available.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Human-friendly platform fallback message for UI hints (never contains secrets).
  String get platformFallbackHint {
    if (kIsWeb || defaultTargetPlatform == TargetPlatform.linux) {
      return 'Biometric hardware not available on this platform — using PIN fallback';
    }
    return 'Enroll Fingerprint / Face Unlock on your device, or use your 4–6 digit PIN';
  }

  /// Attempts biometric authentication when enabled and hardware is supported.
  Future<bool> authenticateBiometrics({
    String reason = 'Authenticate to unlock your Private Vault',
    bool enabled = true,
  }) async {
    if (!enabled) return false;
    try {
      final canCheck = await canUseBiometrics();
      if (!canCheck) return false;

      final authenticated = await _localAuth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: true,
          useErrorDialogs: true,
        ),
      );
      if (authenticated) {
        await resetLockout();
      }
      return authenticated;
    } catch (_) {
      return false;
    }
  }

  /// Resets the vault PIN and credentials.
  Future<void> resetVault() => _crypto.resetVault();
}
