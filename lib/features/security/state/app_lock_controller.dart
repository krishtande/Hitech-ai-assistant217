import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';
import 'package:hitech/features/settings/state/settings_state.dart';
import 'package:hitech/features/vault/services/vault_auth_service.dart';
import 'package:hitech/features/vault/services/vault_crypto_service.dart';
import 'package:hitech/features/vault/state/vault_controller.dart';
import 'package:hitech/features/vault/state/vault_state.dart';

class AppLockState {
  final bool isEnabled;
  final bool isLocked;
  final bool isPinConfigured;
  final int pinLength;
  final bool canBiometrics;
  final bool biometricsEnabled;
  final int autoLockSeconds; // 0 = Immediately, 30, 60, 300
  final int failedAttempts;
  final DateTime? lockoutUntil;
  final int lockoutRemainingSeconds;
  final String? errorMessage;
  final DateTime? lastActivity;

  const AppLockState({
    this.isEnabled = false,
    this.isLocked = false,
    this.isPinConfigured = false,
    this.pinLength = 6,
    this.canBiometrics = false,
    this.biometricsEnabled = true,
    this.autoLockSeconds = 60,
    this.failedAttempts = 0,
    this.lockoutUntil,
    this.lockoutRemainingSeconds = 0,
    this.errorMessage,
    this.lastActivity,
  });

  bool get isLockedOut => lockoutRemainingSeconds > 0;

  bool get showBiometricOption => canBiometrics && biometricsEnabled && !isLockedOut;

  AppLockState copyWith({
    bool? isEnabled,
    bool? isLocked,
    bool? isPinConfigured,
    int? pinLength,
    bool? canBiometrics,
    bool? biometricsEnabled,
    int? autoLockSeconds,
    int? failedAttempts,
    DateTime? lockoutUntil,
    bool clearLockoutUntil = false,
    int? lockoutRemainingSeconds,
    String? errorMessage,
    bool clearError = false,
    DateTime? lastActivity,
  }) {
    return AppLockState(
      isEnabled: isEnabled ?? this.isEnabled,
      isLocked: isLocked ?? this.isLocked,
      isPinConfigured: isPinConfigured ?? this.isPinConfigured,
      pinLength: pinLength ?? this.pinLength,
      canBiometrics: canBiometrics ?? this.canBiometrics,
      biometricsEnabled: biometricsEnabled ?? this.biometricsEnabled,
      autoLockSeconds: autoLockSeconds ?? this.autoLockSeconds,
      failedAttempts: failedAttempts ?? this.failedAttempts,
      lockoutUntil: clearLockoutUntil ? null : (lockoutUntil ?? this.lockoutUntil),
      lockoutRemainingSeconds: lockoutRemainingSeconds ?? this.lockoutRemainingSeconds,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      lastActivity: lastActivity ?? this.lastActivity,
    );
  }
}

final appLockControllerProvider =
    StateNotifierProvider<AppLockController, AppLockState>((ref) {
  final auth = ref.watch(vaultAuthServiceProvider);
  final initialSettings = ref.read(settingsControllerProvider);
  final controller = AppLockController(auth, initialSettings: initialSettings);

  ref.listen<SettingsState>(settingsControllerProvider, (prev, next) {
    final isInitialLoad = !(prev?.isLoaded ?? false) && next.isLoaded;
    controller.syncSettings(next, isInitialLoad: isInitialLoad);
  });

  ref.listen<VaultState>(vaultControllerProvider, (prev, next) {
    if (prev?.isPinConfigured != next.isPinConfigured ||
        prev?.pinLength != next.pinLength) {
      controller.refreshAuthState(keepUnlocked: true);
    }
  });

  return controller;
});

/// Controls App-wide Security Lock overlay using the user's 4-6 digit salted PIN,
/// biometric unlock + platform fallback, 5-attempt cooldown, and auto-lock on background/idle.
class AppLockController extends StateNotifier<AppLockState> with WidgetsBindingObserver {
  final VaultAuthService _auth;
  Timer? _inactivityTimer;
  Timer? _cooldownTimer;
  bool _isBiometricAuthInProgress = false;

  AppLockController(
    this._auth, {
    SettingsState initialSettings = const SettingsState(),
    bool enableInactivityTimer = true,
  }) : super(
          AppLockState(
            isEnabled: initialSettings.appLockEnabled,
            isLocked: initialSettings.appLockEnabled,
            biometricsEnabled: initialSettings.biometricUnlockEnabled,
            autoLockSeconds: initialSettings.autoLockSeconds,
            lastActivity: DateTime.now(),
          ),
        ) {
    WidgetsBinding.instance.addObserver(this);
    _init(enableInactivityTimer);
  }

  Future<void> _init(bool enableInactivityTimer) async {
    final isConfigured = await _auth.isPinConfigured();
    final pinLen = isConfigured ? await _auth.getPinLength() : 6;
    final canBio = await _auth.canUseBiometrics();
    final lockout = await _auth.getLockoutStatus();

    if (!mounted) return;

    final shouldBeLocked = state.isEnabled && isConfigured;
    state = state.copyWith(
      isPinConfigured: isConfigured,
      pinLength: pinLen,
      canBiometrics: canBio,
      isLocked: shouldBeLocked,
      failedAttempts: lockout.failedAttempts,
      lockoutUntil: lockout.lockoutUntil,
      lockoutRemainingSeconds: lockout.remainingSeconds,
      errorMessage: lockout.isLockedOut
          ? 'Too many wrong PIN attempts. Try again in ${lockout.remainingSeconds}s.'
          : null,
      lastActivity: DateTime.now(),
    );

    if (lockout.isLockedOut) {
      _startCooldownTimer();
    }

    if (enableInactivityTimer) {
      _inactivityTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        _checkInactivity();
      });
    }
  }

  void syncSettings(SettingsState settings, {bool isInitialLoad = false}) {
    final wasEnabled = state.isEnabled;
    final nextLocked = !settings.appLockEnabled
        ? false
        : (isInitialLoad && state.isPinConfigured ? true : state.isLocked);
    state = state.copyWith(
      isEnabled: settings.appLockEnabled,
      biometricsEnabled: settings.biometricUnlockEnabled,
      autoLockSeconds: settings.autoLockSeconds,
      // Lock on initial persisted load if App Lock is already configured;
      // otherwise avoid interrupting user mid-toggle in Settings.
      isLocked: nextLocked,
      lastActivity: (!wasEnabled && settings.appLockEnabled) ? DateTime.now() : state.lastActivity,
    );
  }

  Future<void> refreshAuthState({bool keepUnlocked = false}) async {
    final isConfigured = await _auth.isPinConfigured();
    final pinLen = isConfigured ? await _auth.getPinLength() : 6;
    final canBio = await _auth.canUseBiometrics();
    final lockout = await _auth.getLockoutStatus();

    if (!mounted) return;

    state = state.copyWith(
      isPinConfigured: isConfigured,
      pinLength: pinLen,
      canBiometrics: canBio,
      isLocked: !isConfigured ? false : (keepUnlocked ? false : state.isLocked),
      failedAttempts: lockout.failedAttempts,
      lockoutUntil: lockout.lockoutUntil,
      clearLockoutUntil: !lockout.isLockedOut,
      lockoutRemainingSeconds: lockout.remainingSeconds,
      lastActivity: DateTime.now(),
    );
    if (lockout.isLockedOut) {
      _startCooldownTimer();
    } else {
      _cooldownTimer?.cancel();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_isBiometricAuthInProgress) return;
    if (!this.state.isEnabled || !this.state.isPinConfigured) return;

    final shouldLock = state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        (state == AppLifecycleState.inactive && this.state.autoLockSeconds == 0);

    if (shouldLock && !this.state.isLocked) {
      lockApp();
    }
  }

  void recordActivity() {
    if (!state.isEnabled || state.isLocked) return;
    state = state.copyWith(lastActivity: DateTime.now());
  }

  void _checkInactivity() {
    if (!state.isEnabled || !state.isPinConfigured || state.isLocked) return;
    final last = state.lastActivity;
    if (last == null) return;

    final seconds = state.autoLockSeconds == 0 ? 15 : state.autoLockSeconds;
    if (DateTime.now().difference(last) >= Duration(seconds: seconds)) {
      lockApp();
    }
  }

  void checkInactivityAt(DateTime now) {
    if (!state.isEnabled || !state.isPinConfigured || state.isLocked) return;
    final last = state.lastActivity;
    if (last == null) return;

    final threshold = Duration(seconds: state.autoLockSeconds);
    if (now.difference(last) >= threshold) {
      lockApp();
    }
  }

  void lockApp() {
    if (!state.isPinConfigured) return;
    state = state.copyWith(
      isLocked: true,
      clearError: true,
    );
  }

  void _startCooldownTimer() {
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      final until = state.lockoutUntil;
      if (until == null || !mounted) {
        _cooldownTimer?.cancel();
        return;
      }
      final rem = until.difference(DateTime.now()).inSeconds;
      if (rem <= 0) {
        _cooldownTimer?.cancel();
        await _auth.resetLockout();
        if (!mounted) return;
        state = state.copyWith(
          failedAttempts: 0,
          clearLockoutUntil: true,
          lockoutRemainingSeconds: 0,
          clearError: true,
        );
      } else {
        state = state.copyWith(
          lockoutRemainingSeconds: rem,
          errorMessage: 'Too many wrong PIN attempts. Try again in ${rem}s.',
        );
      }
    });
  }

  Future<bool> unlockWithPin(String pin) async {
    state = state.copyWith(clearError: true);

    if (!VaultCryptoService.isValidPinFormat(pin)) {
      state = state.copyWith(errorMessage: 'PIN must be 4 to 6 digits.');
      return false;
    }

    final outcome = await _auth.verifyPinWithLockout(pin);
    if (!mounted) return false;

    if (outcome.isSuccess) {
      _cooldownTimer?.cancel();
      state = state.copyWith(
        isLocked: false,
        failedAttempts: 0,
        clearLockoutUntil: true,
        lockoutRemainingSeconds: 0,
        clearError: true,
        lastActivity: DateTime.now(),
      );
      return true;
    }

    if (outcome.isLockedOut) {
      state = state.copyWith(
        failedAttempts: outcome.failedAttempts,
        lockoutUntil: outcome.lockoutUntil,
        lockoutRemainingSeconds: outcome.lockoutRemainingSeconds,
        errorMessage:
            'Too many wrong PIN attempts. Try again in ${outcome.lockoutRemainingSeconds}s.',
      );
      _startCooldownTimer();
      return false;
    }

    state = state.copyWith(
      failedAttempts: outcome.failedAttempts,
      errorMessage:
          'Incorrect PIN (${outcome.failedAttempts}/${VaultAuthService.maxFailedAttempts} attempts). '
          '${outcome.remainingAttempts} remaining.',
    );
    return false;
  }

  Future<bool> unlockWithBiometrics() async {
    if (state.isLockedOut) return false;
    state = state.copyWith(clearError: true);

    if (!state.biometricsEnabled) {
      state = state.copyWith(
        errorMessage: 'Biometric unlock is disabled in Settings. Enter your PIN.',
      );
      return false;
    }

    if (!state.canBiometrics) {
      state = state.copyWith(
        errorMessage: _auth.platformFallbackHint,
      );
      return false;
    }

    _isBiometricAuthInProgress = true;
    try {
      final success = await _auth.authenticateBiometrics(
        reason: 'Unlock HiTech Security Lock',
        enabled: state.biometricsEnabled,
      );
      if (success && mounted) {
        _cooldownTimer?.cancel();
        state = state.copyWith(
          isLocked: false,
          failedAttempts: 0,
          clearLockoutUntil: true,
          lockoutRemainingSeconds: 0,
          clearError: true,
          lastActivity: DateTime.now(),
        );
        return true;
      }
      if (!success && mounted) {
        state = state.copyWith(
          errorMessage: 'Biometric check was not completed. Please enter your PIN.',
        );
      }
      return false;
    } finally {
      _isBiometricAuthInProgress = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _inactivityTimer?.cancel();
    _cooldownTimer?.cancel();
    super.dispose();
  }
}
