import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/motion_helper.dart';
import 'package:hitech/core/network/connectivity_controller.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';

/// Top status banner rendered seamlessly when the device is Offline (cached mode)
/// or briefly on reconnection when auto-refresh triggers.
class OfflineStatusBanner extends ConsumerWidget {
  const OfflineStatusBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conn = ref.watch(connectivityProvider);
    final notifier = ref.read(connectivityProvider.notifier);
    final appTheme = context.appTheme;
    final reduced = MotionHelper.isReduced(context, ref);

    final showBanner = conn.isOffline || conn.justReconnected;
    final bgColor = conn.isOffline
        ? appTheme.warning.withValues(alpha: appTheme.isDark ? 0.16 : 0.12)
        : appTheme.success.withValues(alpha: appTheme.isDark ? 0.16 : 0.12);
    final borderColor = conn.isOffline
        ? appTheme.warning.withValues(alpha: 0.45)
        : appTheme.success.withValues(alpha: 0.45);
    final accent = conn.isOffline ? appTheme.warning : appTheme.success;

    return AnimatedSize(
      duration: MotionHelper.duration(reduced, const Duration(milliseconds: 220)),
      curve: MotionHelper.curve(reduced),
      child: !showBanner
          ? const SizedBox.shrink()
          : Container(
              key: const Key('offline_status_banner'),
              margin: const EdgeInsets.only(bottom: 10.0),
              padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 9.0),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(14.0),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Icon(
                    conn.isOffline ? Icons.wifi_off_rounded : Icons.wifi_rounded,
                    size: 18.0,
                    color: accent,
                  ),
                  const SizedBox(width: 10.0),
                  Expanded(
                    child: Text(
                      conn.isOffline
                          ? 'Offline Mode — Internet unavailable. Showing cached briefing, tasks & recent chats.'
                          : 'Back Online — Auto-refreshing live intelligence & workspace...',
                      style: GoogleFonts.inter(
                        color: appTheme.text,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (conn.isOffline) ...[
                    const SizedBox(width: 8.0),
                    TextButton(
                      onPressed: () => notifier.checkNow(),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        'Retry',
                        style: GoogleFonts.inter(
                          color: accent,
                          fontSize: 12.0,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
