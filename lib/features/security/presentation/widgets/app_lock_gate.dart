import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/security/state/app_lock_controller.dart';
import 'package:hitech/features/vault/presentation/widgets/security_pin_lock_card.dart';
import 'package:hitech/features/vault/state/vault_controller.dart';

/// Root activity tracker and full-screen HiTech-themed Lock Screen overlay.
/// Automatically locks the entire app on backgrounding or inactivity timeout,
/// and resets inactivity timers on user interaction.
class AppLockGate extends ConsumerWidget {
  final Widget child;

  const AppLockGate({
    super.key,
    required this.child,
  });

  void _onUserInteraction(WidgetRef ref) {
    try {
      ref.read(appLockControllerProvider.notifier).recordActivity();
    } catch (_) {}
    try {
      ref.read(vaultControllerProvider.notifier).recordActivity();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lockState = ref.watch(appLockControllerProvider);
    final lockNotifier = ref.read(appLockControllerProvider.notifier);
    final appTheme = context.appTheme;

    final shouldShowLockScreen =
        lockState.isEnabled && lockState.isPinConfigured && lockState.isLocked;

    final orbPrimary = appTheme.orbColors.isNotEmpty ? appTheme.orbColors.first : appTheme.primary;
    final orbSecondary =
        appTheme.orbColors.length > 1 ? appTheme.orbColors[1] : appTheme.secondary;
    final size = MediaQuery.of(context).size;

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _onUserInteraction(ref),
      onPointerSignal: (_) => _onUserInteraction(ref),
      child: Stack(
        fit: StackFit.expand,
        children: [
          child,
          if (shouldShowLockScreen)
            Positioned.fill(
              child: Overlay(
                initialEntries: [
                  OverlayEntry(
                    builder: (_) => Scaffold(
                      backgroundColor: appTheme.bg,
                      body: Stack(
                        fit: StackFit.expand,
                        children: [
                          // Ambient theme radial gradient orb matching HiTech shell theme
                          Positioned(
                            top: size.height * 0.08,
                            left: size.width * 0.25,
                            child: Container(
                              width: 480,
                              height: 480,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    orbPrimary.withValues(alpha: appTheme.isDark ? 0.22 : 0.14),
                                    orbSecondary.withValues(alpha: 0.06),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                          ),
                          SafeArea(
                            child: SecurityPinLockCard(
                              badgeText: 'HITECH SECURITY SHIELD · APP LOCK',
                              title: 'HiTech Locked',
                              subtitle:
                                  'Enter your ${appTheme.brightness == Brightness.dark ? lockState.pinLength : lockState.pinLength}-digit PIN or use Biometrics to resume.',
                              pinLength: lockState.pinLength,
                              allowLengthSelector: false,
                              onSubmitPin: (pin) => lockNotifier.unlockWithPin(pin),
                              isSetupMode: false,
                              showBiometrics: lockState.showBiometricOption,
                              biometricsUnsupported: !lockState.canBiometrics,
                              biometricsDisabledInSettings:
                                  lockState.canBiometrics && !lockState.biometricsEnabled,
                              onBiometricPressed: () => lockNotifier.unlockWithBiometrics(),
                              errorMessage: lockState.errorMessage,
                              lockoutRemainingSeconds: lockState.lockoutRemainingSeconds,
                              failedAttempts: lockState.failedAttempts,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
