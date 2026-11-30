import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hitech/core/constants/app_tokens.dart';

/// Lightweight standalone Reduce Motion state with zero database or heavy dependencies.
/// Synchronized automatically by [SettingsController] when preferences load or change.
final reduceMotionProvider = StateProvider<bool>((ref) => false);

/// Central performance-aware motion helper honoring both OS accessibility
/// `disableAnimations` and HiTech's in-app `Reduce Motion` setting.
/// Safe to call inside leaf widgets & isolated tests without triggering DB initialization.
class MotionHelper {
  MotionHelper._();

  static bool isReduced(BuildContext context, [WidgetRef? ref]) {
    final osReduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (osReduced) return true;

    if (ref != null) {
      try {
        return ref.watch(reduceMotionProvider);
      } catch (_) {}
    }

    try {
      final hasScope =
          context.findAncestorWidgetOfExactType<ProviderScope>() != null ||
              context.findAncestorWidgetOfExactType<UncontrolledProviderScope>() != null;
      if (hasScope) {
        return ProviderScope.containerOf(context, listen: false)
            .read(reduceMotionProvider);
      }
    } catch (_) {}

    return false;
  }

  static Duration duration(bool reduced, [Duration normal = AppDurations.normal]) =>
      reduced ? Duration.zero : normal;

  static Curve curve(bool reduced, [Curve normal = Curves.easeOutCubic]) =>
      reduced ? Curves.linear : normal;
}
