import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/ghost_button.dart';

/// Styled error card shown when AI generation fails, surfacing the real reason
/// (rate limit, invalid API key, network, etc.) alongside a Retry button.
class ChatErrorCard extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const ChatErrorCard({
    super.key,
    required this.message,
    this.onRetry,
  });

  String _classifyHeading(String msg) {
    final lower = msg.toLowerCase();
    if (lower.contains('rate limit') ||
        lower.contains('resting') ||
        lower.contains('quota') ||
        lower.contains('429')) {
      return 'Rate limit reached';
    }
    if (lower.contains('invalid api key') ||
        lower.contains('key is missing') ||
        lower.contains('authentication') ||
        lower.contains('401') ||
        lower.contains('403')) {
      return 'API key error';
    }
    if (lower.contains('network') ||
        lower.contains('connection') ||
        lower.contains('timeout') ||
        lower.contains('offline')) {
      return 'Network error';
    }
    return 'Stream error';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final heading = _classifyHeading(message);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: GlassCard(
            borderColor: const Color(0xFFE53935).withValues(alpha: 0.4),
            backgroundColor: const Color(0xFFE53935).withValues(alpha: 0.06),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE53935).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.error_outline_rounded,
                    color: Color(0xFFE57373),
                    size: 20,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        heading,
                        style: GoogleFonts.inter(
                          fontSize: 14.0,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? AppColors.ivoryText
                              : AppColors.darkCharcoalText,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        message,
                        style: GoogleFonts.inter(
                          fontSize: 13.0,
                          color: isDark
                              ? AppColors.mutedGreyText
                              : AppColors.darkSecondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onRetry != null) ...[
                  const SizedBox(width: AppSpacing.md),
                  GhostButton(
                    key: const Key('chat_error_retry_button'),
                    text: 'Retry',
                    icon: Icons.refresh_rounded,
                    onPressed: onRetry,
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
