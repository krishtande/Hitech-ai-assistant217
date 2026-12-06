import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/ghost_button.dart';

/// Styled error card shown when AI generation fails, surfacing the categorized
/// failure reason (rate limit, API key, network, quota, etc.) alongside Retry,
/// Settings (when key-related), and Dismiss actions.
class ChatErrorCard extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  final VoidCallback? onDismiss;
  final VoidCallback? onOpenSettings;

  const ChatErrorCard({
    super.key,
    required this.message,
    this.onRetry,
    this.onDismiss,
    this.onOpenSettings,
  });

  ({
    String heading,
    String hint,
    IconData icon,
    bool isKeyError,
  }) _classifyError(String msg) {
    final lower = msg.toLowerCase();
    if (lower.contains('daily message cap')) {
      return (
        heading: 'Daily limit reached',
        hint: 'Increase your daily limit in Settings or try again tomorrow.',
        icon: Icons.hourglass_bottom_rounded,
        isKeyError: false,
      );
    }
    if (lower.contains('rate limit') ||
        lower.contains('resting') ||
        lower.contains('quota') ||
        lower.contains('429')) {
      return (
        heading: 'Rate limit reached',
        hint: 'Wait a few seconds before tapping Retry.',
        icon: Icons.speed_rounded,
        isKeyError: false,
      );
    }
    if (lower.contains('invalid api key') ||
        lower.contains('key is missing') ||
        lower.contains('authentication') ||
        lower.contains('401') ||
        lower.contains('403')) {
      return (
        heading: 'API key error',
        hint: 'Check or update your provider API key in Settings.',
        icon: Icons.key_off_rounded,
        isKeyError: true,
      );
    }
    if (lower.contains('model') &&
        (lower.contains('unavailable') || lower.contains('404') || lower.contains('not found'))) {
      return (
        heading: 'Model unavailable',
        hint: 'The selected model is currently unavailable. Retry or check backend status.',
        icon: Icons.cloud_off_rounded,
        isKeyError: false,
      );
    }
    if (lower.contains('network') ||
        lower.contains('connection') ||
        lower.contains('timeout') ||
        lower.contains('offline') ||
        lower.contains('socket')) {
      return (
        heading: 'Network error',
        hint: 'Check your internet connection or local backend server and retry.',
        icon: Icons.wifi_off_rounded,
        isKeyError: false,
      );
    }
    return (
      heading: 'Stream error',
      hint: 'Generation failed cleanly with zero silent fallback. You can retry safely.',
      icon: Icons.error_outline_rounded,
      isKeyError: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final details = _classifyError(message);
    final errColor = appTheme.error;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: GlassCard(
            key: const Key('chat_error_card'),
            borderColor: errColor.withValues(alpha: 0.42),
            backgroundColor: errColor.withValues(alpha: 0.07),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: errColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        details.icon,
                        color: errColor,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            details.heading,
                            style: GoogleFonts.inter(
                              fontSize: 14.0,
                              fontWeight: FontWeight.w700,
                              color: appTheme.text,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            message,
                            style: GoogleFonts.inter(
                              fontSize: 13.0,
                              height: 1.4,
                              color: appTheme.mutedText,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            details.hint,
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              color: appTheme.mutedText.withValues(alpha: 0.9),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (onDismiss != null)
                      IconButton(
                        key: const Key('chat_error_dismiss_button'),
                        tooltip: 'Dismiss error',
                        icon: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: appTheme.mutedText,
                        ),
                        onPressed: onDismiss,
                      ),
                  ],
                ),
                if (onRetry != null || (details.isKeyError && onOpenSettings != null)) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: 8.0,
                    runSpacing: 8.0,
                    children: [
                      if (onRetry != null)
                        GhostButton(
                          key: const Key('chat_error_retry_button'),
                          text: 'Retry',
                          icon: Icons.refresh_rounded,
                          onPressed: onRetry,
                        ),
                      if (details.isKeyError && onOpenSettings != null)
                        GhostButton(
                          key: const Key('chat_error_settings_button'),
                          text: 'Open Settings',
                          icon: Icons.settings_outlined,
                          onPressed: onOpenSettings,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
