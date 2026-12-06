import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/motion_helper.dart';
import 'package:hitech/core/network/backend_health_controller.dart';
import 'package:hitech/core/network/connectivity_controller.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';

/// Top status banner rendered seamlessly when the device is Offline (cached mode),
/// briefly on reconnection, when a cold-starting backend is waking up, or as a
/// compact Offline/Demo indicator when falling back to local engines.
class OfflineStatusBanner extends ConsumerWidget {
  const OfflineStatusBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conn = ref.watch(connectivityProvider);
    final notifier = ref.read(connectivityProvider.notifier);
    final health = ref.watch(backendHealthProvider);
    final healthNotifier = ref.read(backendHealthProvider.notifier);
    final appTheme = context.appTheme;
    final reduced = MotionHelper.isReduced(context, ref);

    final showConnBanner = conn.isOffline || conn.justReconnected;
    final showWakingBanner = health.isWaking;
    final showDegradedBanner = health.isDegraded;
    final showOfflineDemoBadge = health.isOfflineDemo;
    final showAnything = showConnBanner ||
        showWakingBanner ||
        showDegradedBanner ||
        showOfflineDemoBadge;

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
      child: !showAnything
          ? const SizedBox.shrink()
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showConnBanner)
                  Container(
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
                if (showWakingBanner)
                  Container(
                    key: const Key('backend_waking_banner'),
                    margin: const EdgeInsets.only(bottom: 10.0),
                    padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 9.0),
                    decoration: BoxDecoration(
                      color: appTheme.warning.withValues(alpha: appTheme.isDark ? 0.16 : 0.12),
                      borderRadius: BorderRadius.circular(14.0),
                      border: Border.all(
                        color: appTheme.warning.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 16.0,
                          height: 16.0,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.0,
                            valueColor: AlwaysStoppedAnimation<Color>(appTheme.warning),
                          ),
                        ),
                        const SizedBox(width: 10.0),
                        Expanded(
                          child: Text(
                            health.message ?? BackendHealthState.wakingMessage,
                            style: GoogleFonts.inter(
                              color: appTheme.text,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8.0),
                        TextButton(
                          key: const Key('backend_health_retry_button'),
                          onPressed: () => healthNotifier.retry(),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            'Retry',
                            style: GoogleFonts.inter(
                              color: appTheme.warning,
                              fontSize: 12.0,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (showDegradedBanner)
                  Container(
                    key: const Key('degraded_ai_key_banner'),
                    margin: const EdgeInsets.only(bottom: 10.0),
                    padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 9.0),
                    decoration: BoxDecoration(
                      color: appTheme.warning.withValues(alpha: appTheme.isDark ? 0.16 : 0.12),
                      borderRadius: BorderRadius.circular(14.0),
                      border: Border.all(
                        color: appTheme.warning.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.vpn_key_off_rounded,
                          size: 18.0,
                          color: appTheme.warning,
                        ),
                        const SizedBox(width: 10.0),
                        Expanded(
                          child: Text(
                            BackendHealthState.degradedKeyMessage,
                            style: GoogleFonts.inter(
                              color: appTheme.text,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (showOfflineDemoBadge)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8.0,
                      runSpacing: 4.0,
                      children: [
                        Container(
                          key: const Key('offline_demo_badge'),
                          padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
                          decoration: BoxDecoration(
                            color: appTheme.warning.withValues(alpha: appTheme.isDark ? 0.18 : 0.12),
                            borderRadius: BorderRadius.circular(999.0),
                            border: Border.all(
                              color: appTheme.warning.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.cloud_off_rounded,
                                size: 13.0,
                                color: appTheme.warning,
                              ),
                              const SizedBox(width: 6.0),
                              Text(
                                'Offline/Demo',
                                style: GoogleFonts.inter(
                                  color: appTheme.warning,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (health.activeBackendUrl.isNotEmpty)
                          TextButton(
                            key: const Key('backend_health_retry_button'),
                            onPressed: () => healthNotifier.retry(),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 2.0),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              'Retry',
                              style: GoogleFonts.inter(
                                color: appTheme.primary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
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
