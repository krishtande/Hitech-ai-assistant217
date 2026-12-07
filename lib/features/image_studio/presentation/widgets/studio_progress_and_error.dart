import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/image_studio/state/image_studio_models.dart';

/// Displays real-time multi-stage generation/editing progress with the active provider name.
class GenerationProgressCard extends StatelessWidget {
  final ImageGenerationStage stage;
  final String providerName;
  final String modelName;
  final bool isEditing;

  const GenerationProgressCard({
    super.key,
    required this.stage,
    required this.providerName,
    this.modelName = '',
    this.isEditing = false,
  });

  static String formatProvider(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'gemini':
        return 'Gemini';
      case 'cloudflare':
        return 'Cloudflare';
      case 'pollinations':
        return 'Pollinations';
      case 'aihorde':
        return 'AI Horde';
      case '':
        return 'Routing...';
      default:
        return raw;
    }
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final primary = appTheme.primary;
    final effectiveStage =
        stage == ImageGenerationStage.idle ? ImageGenerationStage.generating : stage;

    const stages = [
      ImageGenerationStage.enhancingPrompt,
      ImageGenerationStage.generating,
      ImageGenerationStage.finalising,
    ];
    final currentIdx = stages.indexOf(effectiveStage);
    final formattedProvider = formatProvider(providerName);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 44,
                height: 44,
                child: CircularProgressIndicator(color: primary, strokeWidth: 3),
              ),
              const SizedBox(height: 16),
              Text(
                effectiveStage.label,
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: appTheme.text,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: primary.withValues(alpha: 0.4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.dns_rounded, size: 13, color: primary),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        modelName.trim().isNotEmpty && modelName.trim() != providerName.trim()
                            ? 'Provider: $formattedProvider · $modelName'
                            : 'Provider: $formattedProvider',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: stages.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final st = entry.value;
                  final isDone = idx < currentIdx;
                  final isActive = idx == currentIdx;
                  final color = isDone
                      ? appTheme.success
                      : isActive
                          ? primary
                          : appTheme.mutedText;

                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: isActive
                          ? primary.withValues(alpha: 0.15)
                          : appTheme.surfaceHigh,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isActive || isDone
                            ? color.withValues(alpha: 0.65)
                            : appTheme.border,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isDone
                              ? Icons.check_circle_rounded
                              : isActive
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_unchecked_rounded,
                          size: 13,
                          color: color,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          isEditing && st == ImageGenerationStage.generating
                              ? 'Editing'
                              : st.label,
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                            color: color,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Friendly categorized error display with an explicit Retry action.
class FriendlyErrorCard extends StatelessWidget {
  final ImageStudioError error;
  final VoidCallback onRetry;
  final VoidCallback? onDismiss;

  const FriendlyErrorCard({
    super.key,
    required this.error,
    required this.onRetry,
    this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final isDark = appTheme.isDark;

    IconData icon;
    Color accent;
    switch (error.type) {
      case ImageErrorType.quotaReached:
        icon = Icons.hourglass_disabled_rounded;
        accent = isDark ? const Color(0xFFFFB74D) : const Color(0xFFD97706);
        break;
      case ImageErrorType.contentBlocked:
        icon = Icons.gpp_bad_rounded;
        accent = isDark ? const Color(0xFFFF8A65) : const Color(0xFFEA580C);
        break;
      case ImageErrorType.providerDown:
        icon = Icons.cloud_off_rounded;
        accent = appTheme.error;
        break;
      case ImageErrorType.offline:
        icon = Icons.wifi_off_rounded;
        accent = isDark ? const Color(0xFF90CAF9) : const Color(0xFF0284C7);
        break;
      case ImageErrorType.generic:
        icon = Icons.error_outline_rounded;
        accent = appTheme.error;
        break;
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.6), width: 1.0),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: accent, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        error.title,
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: appTheme.text,
                        ),
                      ),
                    ),
                    if (error.code != null && error.code!.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          error.code!,
                          style: GoogleFonts.jetBrainsMono(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: accent,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  error.message,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: appTheme.mutedText,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (error.canRetry)
                      ElevatedButton.icon(
                        icon: const Icon(Icons.refresh_rounded, size: 15),
                        label: const Text('Retry'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: ThemeData.estimateBrightnessForColor(accent) == Brightness.dark
                              ? Colors.white
                              : Colors.black,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          textStyle: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: onRetry,
                      ),
                    if (onDismiss != null)
                      TextButton(
                        onPressed: onDismiss,
                        child: Text(
                          'Dismiss',
                          style: GoogleFonts.inter(fontSize: 12, color: appTheme.mutedText),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
