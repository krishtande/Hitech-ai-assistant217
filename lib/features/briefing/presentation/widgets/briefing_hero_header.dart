import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/briefing/state/briefing_state.dart';

class BriefingHeroHeader extends StatelessWidget {
  final String greeting;
  final String dateString;
  final bool isAudioPlaying;
  final BriefingStatus status;
  final VoidCallback onToggleAudio;
  final VoidCallback onRefresh;

  const BriefingHeroHeader({
    super.key,
    required this.greeting,
    required this.dateString,
    required this.isAudioPlaying,
    required this.status,
    required this.onToggleAudio,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;
    final isRefreshing = status == BriefingStatus.refreshing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top status chip + date
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
              decoration: BoxDecoration(
                color: gold.withValues(alpha: 0.12),
                borderRadius: AppRadius.pillBorderRadius,
                border: Border.all(color: gold.withValues(alpha: 0.35), width: 1.0),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7.0,
                    height: 7.0,
                    decoration: BoxDecoration(
                      color: gold,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: gold.withValues(alpha: 0.6),
                          blurRadius: 6.0,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6.0),
                  Text(
                    'INTELLIGENCE SYNTHESIS ACTIVE',
                    style: GoogleFonts.inter(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                      color: gold,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              dateString,
              style: GoogleFonts.inter(
                fontSize: 13.0,
                fontWeight: FontWeight.w500,
                color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),

        // Headline & Actions row
        LayoutBuilder(
          builder: (context, constraints) {
            final isMobile = constraints.maxWidth < 650;

            final titleWidget = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  greeting,
                  style: GoogleFonts.playfairDisplay(
                    fontSize: isMobile ? 26.0 : 34.0,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    color: textColor,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 4.0),
                Text(
                  'Your bespoke executive intelligence feed & strategic agenda',
                  style: GoogleFonts.inter(
                    fontSize: 14.0,
                    fontWeight: FontWeight.w400,
                    color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                  ),
                ),
              ],
            );

            final actionsWidget = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Audio digest toggle
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: onToggleAudio,
                    borderRadius: AppRadius.pillBorderRadius,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 8.0),
                      decoration: BoxDecoration(
                        color: isAudioPlaying
                            ? gold.withValues(alpha: 0.22)
                            : (isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurfaceElevated),
                        borderRadius: AppRadius.pillBorderRadius,
                        border: Border.all(
                          color: isAudioPlaying ? gold : (isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
                          width: 1.0,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isAudioPlaying ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded,
                            color: gold,
                            size: 18.0,
                          ),
                          const SizedBox(width: 8.0),
                          Text(
                            isAudioPlaying ? 'Playing Digest...' : 'Listen (2m)',
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: textColor,
                            ),
                          ),
                          if (isAudioPlaying) ...[
                            const SizedBox(width: 8.0),
                            _SoundwaveBars(gold: gold),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),

                // Refresh button
                IconButton(
                  tooltip: 'Regenerate Briefing',
                  onPressed: isRefreshing ? null : onRefresh,
                  icon: isRefreshing
                      ? SizedBox(
                          width: 18.0,
                          height: 18.0,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.0,
                            valueColor: AlwaysStoppedAnimation<Color>(gold),
                          ),
                        )
                      : Icon(
                          Icons.refresh_rounded,
                          color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                          size: 20.0,
                        ),
                  style: IconButton.styleFrom(
                    backgroundColor: isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurfaceElevated,
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadius.pillBorderRadius,
                      side: BorderSide(
                        color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                        width: 1.0,
                      ),
                    ),
                  ),
                ),
              ],
            );

            if (isMobile) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  titleWidget,
                  const SizedBox(height: AppSpacing.md),
                  actionsWidget,
                ],
              );
            }

            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: titleWidget),
                const SizedBox(width: AppSpacing.md),
                actionsWidget,
              ],
            );
          },
        ),
      ],
    );
  }
}

class _SoundwaveBars extends StatefulWidget {
  final Color gold;
  const _SoundwaveBars({required this.gold});

  @override
  State<_SoundwaveBars> createState() => _SoundwaveBarsState();
}

class _SoundwaveBarsState extends State<_SoundwaveBars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, child) {
        final val = _anim.value;
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(width: 2.5, height: 6.0 + 8.0 * val, color: widget.gold),
            const SizedBox(width: 2.0),
            Container(width: 2.5, height: 12.0 - 6.0 * val, color: widget.gold),
            const SizedBox(width: 2.0),
            Container(width: 2.5, height: 5.0 + 9.0 * val, color: widget.gold),
          ],
        );
      },
    );
  }
}
