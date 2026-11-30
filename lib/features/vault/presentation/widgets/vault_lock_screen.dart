import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hitech/features/vault/presentation/widgets/security_pin_lock_card.dart';
import 'package:hitech/features/vault/state/vault_controller.dart';

class VaultLockScreen extends ConsumerWidget {
  const VaultLockScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(vaultControllerProvider);
    final notifier = ref.read(vaultControllerProvider.notifier);

    String promptTitle;
    String promptSubtitle;

    if (state.isSettingUp) {
      if (state.setupStep == 1) {
        promptTitle = 'Create Master Vault PIN';
        promptSubtitle =
            'Choose a ${state.pinLength}-digit key to lock and decrypt on-device data.';
      } else {
        promptTitle = 'Confirm Master PIN';
        promptSubtitle =
            'Re-enter your ${state.pinLength}-digit PIN to finalize vault creation.';
      }
    } else {
      promptTitle = 'Private Executive Vault';
      promptSubtitle = 'All chats and transcripts are encrypted at rest on this device.';
    }

    return SecurityPinLockCard(
      badgeText: 'ZERO-KNOWLEDGE AES-256-GCM · ON-DEVICE VAULT',
      title: promptTitle,
      subtitle: promptSubtitle,
      pinLength: state.pinLength,
      allowLengthSelector: state.isSettingUp && state.setupStep == 1,
      onSelectPinLength: notifier.setTargetPinLength,
      onSubmitPin: notifier.submitPin,
      isSetupMode: state.isSettingUp,
      showBiometrics: state.showBiometricOption,
      biometricsUnsupported: !state.canBiometrics && !state.isSettingUp,
      biometricsDisabledInSettings:
          state.canBiometrics && !state.biometricsEnabled && !state.isSettingUp,
      onBiometricPressed: () => notifier.unlockWithBiometrics(),
      errorMessage: state.errorMessage,
      lockoutRemainingSeconds: state.lockoutRemainingSeconds,
      failedAttempts: state.failedAttempts,
    );
  }
}
