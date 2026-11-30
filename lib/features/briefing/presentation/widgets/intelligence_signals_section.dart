import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/core/utils/external_link_opener.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/features/briefing/presentation/widgets/signal_detail_sheet.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/skeleton_shimmer.dart';

class IntelligenceSignalsSection extends StatelessWidget {
  final List<IntelligenceSignal> signals;
  final String selectedCategory;
  final ValueChanged<String> onSelectCategory;
  final Set<String> pinnedIds;
  final ValueChanged<String>? onTogglePin;
  final ValueChanged<IntelligenceSignal>? onConsultSignal;
  final bool isLoading;
  final bool isDemoData;
  final bool isFromOfflineCache;
  final String? errorMessage;
  final VoidCallback? onRetry;

  const IntelligenceSignalsSection({
    super.key,
    required this.signals,
    required this.selectedCategory,
    required this.onSelectCategory,
    this.pinnedIds = const {},
    this.onTogglePin,
    this.onConsultSignal,
    this.isLoading = false,
    this.isDemoData = false,
    this.isFromOfflineCache = false,
    this.errorMessage,
    this.onRetry,
  });

  List<String> _buildCategoryList() {
    final ordered = <String>['All'];
    final seen = <String>{'All'};
    for (final s in signals) {
      final cat = s.category.trim();
      if (cat.isNotEmpty && seen.add(cat)) {
        ordered.add(cat);
      }
    }
    if (ordered.length == 1) {
      return const ['All', 'Business', 'Finance', 'Technology'];
    }
    return ordered;
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final accent = appTheme.primary;
    final textColor = appTheme.text;
    final mutedColor = appTheme.mutedText;
    final chipSelectedText = accent.computeLuminance() > 0.45
        ? const Color(0xFF0A0A0C)
        : Colors.white;

    final categories = _buildCategoryList();

    final filteredSignals = selectedCategory == 'All'
        ? signals
        : signals.where((s) => s.category == selectedCategory).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: 6.0,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.bolt_rounded, color: accent, size: 20.0),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'High-Signal Intelligence Feeds',
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 18.0,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
              ],
            ),
            if (isDemoData)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                decoration: BoxDecoration(
                  color: appTheme.warning.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999.0),
                  border: Border.all(
                    color: appTheme.warning.withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  'Demo data',
                  style: GoogleFonts.inter(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: appTheme.warning,
                  ),
                ),
              )
            else if (isFromOfflineCache)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999.0),
                  border: Border.all(color: accent.withValues(alpha: 0.4)),
                ),
                child: Text(
                  'Offline Cache',
                  style: GoogleFonts.inter(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),

        // Filter Pills
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: categories.map((cat) {
              final isSelected = selectedCategory == cat;
              return Padding(
                padding: const EdgeInsets.only(right: 8.0),
                child: ChoiceChip(
                  label: Text(
                    cat,
                    style: GoogleFonts.inter(
                      fontSize: 12.0,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: isSelected ? chipSelectedText : textColor,
                    ),
                  ),
                  selected: isSelected,
                  selectedColor: accent,
                  backgroundColor: appTheme.surfaceHigh,
                  side: BorderSide(
                    color: isSelected ? accent : appTheme.border,
                  ),
                  shape: const RoundedRectangleBorder(borderRadius: AppRadius.pillBorderRadius),
                  onSelected: (_) => onSelectCategory(cat),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Signals Grid / List
        if (errorMessage != null && !isLoading) ...[
          Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.sm),
            padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 9.0),
            decoration: BoxDecoration(
              color: appTheme.warning.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12.0),
              border: Border.all(color: appTheme.warning.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: appTheme.warning, size: 17.0),
                const SizedBox(width: 8.0),
                Expanded(
                  child: Text(
                    errorMessage!,
                    style: GoogleFonts.inter(fontSize: 12.0, fontWeight: FontWeight.w600, color: textColor),
                  ),
                ),
                if (onRetry != null)
                  TextButton(
                    onPressed: onRetry,
                    child: Text(
                      'Retry',
                      style: GoogleFonts.inter(fontSize: 12.0, fontWeight: FontWeight.w700, color: appTheme.warning),
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (isLoading)
          const Column(
            children: [
              SkeletonListItem(),
              SizedBox(height: 8.0),
              SkeletonListItem(),
            ],
          )
        else
          ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: filteredSignals.length,
          separatorBuilder: (context, index) => const SizedBox(height: AppSpacing.md),
          itemBuilder: (context, index) {
            final sig = filteredSignals[index];
            final isPinned = pinnedIds.contains(sig.id);

            return GlassCard(
              padding: const EdgeInsets.all(AppSpacing.lg),
              borderColor: isPinned ? accent.withValues(alpha: 0.45) : appTheme.border,
              onTap: () => SignalDetailSheet.show(
                context,
                signal: sig,
                isPinned: isPinned,
                onTogglePin: () => onTogglePin?.call(sig.id),
                onConsultAssistant: () {
                  if (onConsultSignal != null) {
                    onConsultSignal!(sig);
                  } else {
                    context.go('/chat');
                  }
                },
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Meta info row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(6.0),
                              ),
                              child: Text(
                                sig.category.toUpperCase(),
                                style: GoogleFonts.inter(
                                  fontSize: 10.0,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                  color: accent,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Flexible(
                              child: Text(
                                sig.source,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 12.0,
                                  fontWeight: FontWeight.w500,
                                  color: mutedColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${sig.timeAgo} · ${sig.readDuration}',
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              color: mutedColor,
                            ),
                          ),
                          if (onTogglePin != null)
                            IconButton(
                              tooltip: isPinned ? 'Unpin Signal' : 'Pin Signal',
                              visualDensity: VisualDensity.compact,
                              onPressed: () => onTogglePin!(sig.id),
                              icon: Icon(
                                isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                                size: 17.0,
                                color: isPinned ? accent : mutedColor,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),

                  // Headline
                  Text(
                    sig.headline,
                    style: GoogleFonts.playfairDisplay(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 6.0),

                  // Summary
                  Text(
                    sig.summary,
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      height: 1.5,
                      color: textColor.withValues(alpha: 0.88),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Bottom Action Row
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    runAlignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                            decoration: BoxDecoration(
                              color: appTheme.surfaceHigh,
                              borderRadius: AppRadius.pillBorderRadius,
                              border: Border.all(color: appTheme.border),
                            ),
                            child: Text(
                              sig.impact,
                              style: GoogleFonts.inter(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: accent,
                              ),
                            ),
                          ),
                          if (isSafeHttpUrl(sig.url)) ...[
                            const SizedBox(width: AppSpacing.sm),
                            TextButton.icon(
                              onPressed: () => openExternalSignalUrl(context, sig.url),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 2.0),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              icon: Icon(Icons.open_in_new_rounded, size: 13.5, color: accent),
                              label: Text(
                                formatSignalUrlDomain(sig.url),
                                style: GoogleFonts.inter(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: accent,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      TextButton.icon(
                        onPressed: () {
                          if (onConsultSignal != null) {
                            onConsultSignal!(sig);
                          } else {
                            context.go('/chat');
                          }
                        },
                        icon: Icon(Icons.psychology_outlined, size: 16.0, color: accent),
                        label: Text(
                          'Analyze Impact in Chat',
                          style: GoogleFonts.inter(
                            fontSize: 12.0,
                            fontWeight: FontWeight.w600,
                            color: accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
