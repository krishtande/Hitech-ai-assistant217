import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hitech/features/vault/presentation/widgets/vault_lock_screen.dart';
import 'package:hitech/features/vault/presentation/widgets/vault_workspace_view.dart';
import 'package:hitech/features/vault/state/vault_controller.dart';

class VaultScreen extends ConsumerWidget {
  const VaultScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(vaultControllerProvider);

    if (state.isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (!state.isUnlocked) {
      return const VaultLockScreen();
    }

    return const VaultWorkspaceView();
  }
}
