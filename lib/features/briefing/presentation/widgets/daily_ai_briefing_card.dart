import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/features/briefing/models/briefing_interactive_models.dart';
import 'package:hitech/shared/widgets/glass_card.dart';

/// Unified Morning AI Briefing Card synthesizing Tasks, Signals & Vault with Voice Play/Stop.
class DailyAiBriefingCard extends StatelessWidget {
  final BriefingDigest digest;
  final List<ExecutiveTask> tasks;
  final int pinnedSignalsCount;
  final bool isVaultUnlocked;
  final int vaultConversationsCount;
  final bool isPlaying;
  final double playbackRate;
  final VoidCallback onTogglePlay;
  final VoidCallback onCycleSpeed;
  final VoidCallback? onTapTasks;
  final VoidCallback? onTapSignals;
  final VoidCallback? onTapVault;

  const DailyAiBriefingCard({
    super.key,
    required this.digest,
    required this.tasks,
    required this.pinnedSignalsCount,
    required this.isVaultUnlocked,
    required this.vaultConversationsCount,
    required this.isPlaying,
    required this.playbackRate,
    required this.onTogglePlay,
    required this.onCycleSpeed,
    this.onTapTasks,
    this.onTapSignals,
    this.onTapVault,
  });

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final pendingTasks = tasks.where((t) => !t.isCompleted).toList();
    final highImpactSignals = digest.signals
        .where((s) => s.impactLevel.toLowerCase() == 'high')
        .length;

    final topTaskTitle = pendingTasks.isNotEmpty
        ? pendingTasks.first.title
        : 'All executive priorities cleared';

    final topSignalTitle = digest.signals.isNotEmpty
        ? digest.signals.first.headline
        : 'No urgent market anomalies detected';

    final vaultLabel = isVaultUnlocked
        ? 'Unlocked ($vaultConversationsCount items)'
        : 'Encrypted ($vaultConversationsCount threads)';

    final playIconColor = appTheme.primary.computeLuminance() > 0.45
        ? const Color(0xFF0A0A0C)
        : Colors.white;

    return GlassCard(
      padding: const EdgeInsets.all(22.0),
      borderColor: isPlaying ? appTheme.primary.withValues(alpha: 0.55) : appTheme.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 520;
              final titleBlock = Row(
                children: [
                  Container(
                    width: 40.0,
                    height: 40.0,
                    decoration: BoxDecoration(
                      gradient: appTheme.brandGradient,
                      borderRadius: BorderRadius.circular(12.0),
                      boxShadow: [
                        BoxShadow(
                          color: appTheme.primary.withValues(alpha: 0.28),
                          blurRadius: 12.0,
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.wb_sunny_outlined,
                      color: playIconColor,
                      size: 20.0,
                    ),
                  ),
                  const SizedBox(width: 12.0),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'DAILY AI BRIEFING',
                          style: GoogleFonts.inter(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.1,
                            color: appTheme.primary,
                          ),
                        ),
                        const SizedBox(height: 2.0),
                        Text(
                          '${digest.greeting} · Morning Audio Digest',
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 15.0,
                            fontWeight: FontWeight.w700,
                            color: appTheme.text,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );

              final controls = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Tooltip(
                    message: 'Playback Speed',
                    child: InkWell(
                      onTap: onCycleSpeed,
                      borderRadius: BorderRadius.circular(12.0),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 7.0),
                        decoration: BoxDecoration(
                          color: appTheme.surfaceHigh,
                          borderRadius: BorderRadius.circular(12.0),
                          border: Border.all(color: appTheme.border),
                        ),
                        child: Text(
                          '${playbackRate}x',
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: appTheme.text,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8.0),
                  InkWell(
                    onTap: onTogglePlay,
                    borderRadius: BorderRadius.circular(999.0),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 9.0),
                      decoration: BoxDecoration(
                        gradient: appTheme.brandGradient,
                        borderRadius: BorderRadius.circular(999.0),
                        boxShadow: [
                          BoxShadow(
                            color: appTheme.primary.withValues(alpha: isPlaying ? 0.45 : 0.25),
                            blurRadius: isPlaying ? 16.0 : 10.0,
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isPlaying ? Icons.stop_rounded : Icons.play_arrow_rounded,
                            size: 18.0,
                            color: playIconColor,
                          ),
                          const SizedBox(width: 6.0),
                          Text(
                            isPlaying ? 'Stop Voice' : 'Play Briefing',
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: playIconColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );

              if (compact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    titleBlock,
                    const SizedBox(height: 12.0),
                    controls,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: titleBlock),
                  const SizedBox(width: 12.0),
                  controls,
                ],
              );
            },
          ),
          const SizedBox(height: 14.0),
          Text(
            digest.executiveSummary,
            style: GoogleFonts.inter(
              fontSize: 13.5,
              height: 1.55,
              color: appTheme.text.withValues(alpha: 0.88),
            ),
          ),
          if (isPlaying) ...[
            const SizedBox(height: 12.0),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
              decoration: BoxDecoration(
                color: appTheme.primary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12.0),
                border: Border.all(color: appTheme.primary.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Icon(Icons.graphic_eq_rounded, size: 17.0, color: appTheme.primary),
                  const SizedBox(width: 8.0),
                  Expanded(
                    child: Text(
                      'Speaking morning briefing aloud (${playbackRate}x)...',
                      style: GoogleFonts.inter(
                        fontSize: 12.0,
                        fontWeight: FontWeight.w600,
                        color: appTheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16.0),
          LayoutBuilder(
            builder: (context, constraints) {
              final stackTiles = constraints.maxWidth < 680;
              final tiles = [
                _pillarCard(
                  context: context,
                  icon: Icons.check_circle_outline_rounded,
                  accent: appTheme.warning,
                  label: 'TASKS',
                  headline: '${pendingTasks.length} Pending · ${tasks.length - pendingTasks.length} Done',
                  detail: topTaskTitle,
                  onTap: onTapTasks,
                ),
                _pillarCard(
                  context: context,
                  icon: Icons.bolt_rounded,
                  accent: appTheme.primary,
                  label: 'SIGNALS',
                  headline: '$highImpactSignals High Impact · $pinnedSignalsCount Pinned',
                  detail: topSignalTitle,
                  onTap: onTapSignals,
                ),
                _pillarCard(
                  context: context,
                  icon: isVaultUnlocked ? Icons.lock_open_rounded : Icons.verified_user_outlined,
                  accent: appTheme.success,
                  label: 'VAULT',
                  headline: vaultLabel,
                  detail: 'Zero-knowledge AES-256 protection active',
                  onTap: onTapVault,
                ),
              ];

              if (stackTiles) {
                return Column(
                  children: [
                    tiles[0],
                    const SizedBox(height: 10.0),
                    tiles[1],
                    const SizedBox(height: 10.0),
                    tiles[2],
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: tiles[0]),
                  const SizedBox(width: 12.0),
                  Expanded(child: tiles[1]),
                  const SizedBox(width: 12.0),
                  Expanded(child: tiles[2]),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _pillarCard({
    required BuildContext context,
    required IconData icon,
    required Color accent,
    required String label,
    required String headline,
    required String detail,
    VoidCallback? onTap,
  }) {
    final appTheme = context.appTheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16.0),
        child: Container(
          padding: const EdgeInsets.all(14.0),
          decoration: BoxDecoration(
            color: appTheme.surfaceHigh.withValues(alpha: appTheme.isDark ? 0.65 : 0.90),
            borderRadius: BorderRadius.circular(16.0),
            border: Border.all(color: appTheme.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 15.0, color: accent),
                  const SizedBox(width: 6.0),
                  Text(
                    label,
                    style: GoogleFonts.inter(
                      fontSize: 10.0,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.9,
                      color: accent,
                    ),
                  ),
                  const Spacer(),
                  if (onTap != null)
                    Icon(Icons.arrow_forward_ios_rounded, size: 11.0, color: appTheme.mutedText),
                ],
              ),
              const SizedBox(height: 6.0),
              Text(
                headline,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 13.0,
                  fontWeight: FontWeight.w700,
                  color: appTheme.text,
                ),
              ),
              const SizedBox(height: 3.0),
              Text(
                detail,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  height: 1.35,
                  color: appTheme.mutedText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

