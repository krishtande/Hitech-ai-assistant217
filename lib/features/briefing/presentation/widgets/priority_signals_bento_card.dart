import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/core/utils/external_link_opener.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/features/briefing/presentation/widgets/signal_detail_sheet.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/skeleton_shimmer.dart';
import 'package:hitech/shared/widgets/wave_sparkline.dart';

/// Interactive Priority Signals Feed with Search, High/Medium/Low Impact Filter,
/// Persistent Pinning, Pull/Retry state, Skeleton Loader, and Bottom-Sheet Detail Viewer.
class PrioritySignalsBentoCard extends StatefulWidget {
  final List<IntelligenceSignal> signals;
  final Set<String> pinnedIds;
  final String selectedImpact; // 'All' | 'High' | 'Medium' | 'Low'
  final String searchQuery;
  final bool showPinnedOnly;
  final bool isLoading;
  final bool isDemoData;
  final bool isFromOfflineCache;
  final String? errorMessage;
  final VoidCallback? onRetry;
  final ValueChanged<String> onSelectImpact;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onToggleShowPinned;
  final ValueChanged<String> onTogglePin;
  final ValueChanged<IntelligenceSignal> onConsultSignal;

  const PrioritySignalsBentoCard({
    super.key,
    required this.signals,
    required this.pinnedIds,
    required this.selectedImpact,
    required this.searchQuery,
    required this.showPinnedOnly,
    this.isLoading = false,
    this.isDemoData = false,
    this.isFromOfflineCache = false,
    this.errorMessage,
    this.onRetry,
    required this.onSelectImpact,
    required this.onSearchChanged,
    required this.onToggleShowPinned,
    required this.onTogglePin,
    required this.onConsultSignal,
  });

  @override
  State<PrioritySignalsBentoCard> createState() => _PrioritySignalsBentoCardState();
}

class _PrioritySignalsBentoCardState extends State<PrioritySignalsBentoCard> {
  late final TextEditingController _searchCtrl;

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController(text: widget.searchQuery);
  }

  @override
  void didUpdateWidget(covariant PrioritySignalsBentoCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.searchQuery != _searchCtrl.text) {
      _searchCtrl.text = widget.searchQuery;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Color _impactColor(String level, AppThemeExtension appTheme) {
    switch (level.toLowerCase()) {
      case 'high':
        return appTheme.error;
      case 'medium':
        return appTheme.warning;
      default:
        return appTheme.success;
    }
  }

  IconData _categoryIcon(String category) {
    if (category.contains('AI') || category.contains('Silicon')) {
      return Icons.memory_rounded;
    }
    if (category.contains('Macro')) {
      return Icons.account_balance_rounded;
    }
    if (category.contains('M&A') || category.contains('Cyber')) {
      return Icons.security_rounded;
    }
    return Icons.public_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final selectedChipText = appTheme.primary.computeLuminance() > 0.45
        ? const Color(0xFF0A0A0C)
        : Colors.white;

    return GlassCard(
      padding: const EdgeInsets.all(22.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header + Impact Filter + Pinned Toggle
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 680;
              final titleRow = Wrap(
                spacing: 8.0,
                runSpacing: 6.0,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.bolt_rounded, color: appTheme.primary, size: 20.0),
                      const SizedBox(width: 8.0),
                      Flexible(
                        child: Text(
                          'Strategic Intelligence Signals & Priority Feed',
                          style: GoogleFonts.inter(
                            fontSize: 16.0,
                            fontWeight: FontWeight.w700,
                            color: appTheme.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (widget.isDemoData)
                    Container(
                      key: const Key('signals_demo_data_badge'),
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
                  else if (widget.isFromOfflineCache)
                    Container(
                      key: const Key('signals_cached_badge'),
                      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                      decoration: BoxDecoration(
                        color: appTheme.primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999.0),
                        border: Border.all(
                          color: appTheme.primary.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Text(
                        'Offline Cache',
                        style: GoogleFonts.inter(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: appTheme.primary,
                        ),
                      ),
                    ),
                ],
              );

              final searchBox = SizedBox(
                width: narrow ? double.infinity : 250.0,
                child: Container(
                  height: 38.0,
                  padding: const EdgeInsets.symmetric(horizontal: 10.0),
                  decoration: BoxDecoration(
                    color: appTheme.surfaceHigh,
                    borderRadius: BorderRadius.circular(12.0),
                    border: Border.all(color: appTheme.border),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.search_rounded, size: 17.0, color: appTheme.mutedText),
                      const SizedBox(width: 8.0),
                      Expanded(
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: widget.onSearchChanged,
                          style: GoogleFonts.inter(fontSize: 12.5, color: appTheme.text),
                          decoration: InputDecoration(
                            hintText: 'Search signals...',
                            hintStyle: GoogleFonts.inter(
                              fontSize: 12.5,
                              color: appTheme.mutedText,
                            ),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                        ),
                      ),
                      if (widget.searchQuery.isNotEmpty)
                        InkWell(
                          onTap: () {
                            _searchCtrl.clear();
                            widget.onSearchChanged('');
                          },
                          child: Icon(Icons.close_rounded, size: 16.0, color: appTheme.mutedText),
                        ),
                    ],
                  ),
                ),
              );

              if (narrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    titleRow,
                    const SizedBox(height: 12.0),
                    searchBox,
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: titleRow),
                  const SizedBox(width: 12.0),
                  searchBox,
                ],
              );
            },
          ),
          const SizedBox(height: 12.0),

          // Filter Chips: Impact + Pinned
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final impact in ['All', 'High', 'Medium', 'Low'])
                  Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: ChoiceChip(
                      label: Text(
                        impact == 'All' ? 'All Impact' : '$impact Impact',
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: widget.selectedImpact == impact
                              ? selectedChipText
                              : appTheme.text,
                        ),
                      ),
                      selected: widget.selectedImpact == impact,
                      selectedColor: appTheme.primary,
                      backgroundColor: appTheme.surfaceHigh,
                      side: BorderSide(
                        color: widget.selectedImpact == impact
                            ? appTheme.primary
                            : appTheme.border,
                      ),
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => widget.onSelectImpact(impact),
                    ),
                  ),
                FilterChip(
                  avatar: Icon(
                    widget.showPinnedOnly ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                    size: 14.0,
                    color: widget.showPinnedOnly ? selectedChipText : appTheme.primary,
                  ),
                  label: Text(
                    'Pinned (${widget.pinnedIds.length})',
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: widget.showPinnedOnly ? selectedChipText : appTheme.text,
                    ),
                  ),
                  selected: widget.showPinnedOnly,
                  selectedColor: appTheme.primary,
                  backgroundColor: appTheme.surfaceHigh,
                  side: BorderSide(
                    color: widget.showPinnedOnly ? appTheme.primary : appTheme.border,
                  ),
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => widget.onToggleShowPinned(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16.0),

          if (widget.errorMessage != null && !widget.isLoading) ...[
            Container(
              key: const Key('signals_error_banner'),
              margin: const EdgeInsets.only(bottom: 12.0),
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
                      widget.errorMessage!,
                      style: GoogleFonts.inter(
                        fontSize: 12.0,
                        fontWeight: FontWeight.w600,
                        color: appTheme.text,
                      ),
                    ),
                  ),
                  if (widget.onRetry != null)
                    TextButton(
                      key: const Key('signals_retry_button'),
                      onPressed: widget.onRetry,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        'Retry',
                        style: GoogleFonts.inter(
                          fontSize: 12.0,
                          fontWeight: FontWeight.w700,
                          color: appTheme.warning,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],

          if (widget.isLoading)
            const Column(
              key: Key('signals_loading_skeleton'),
              children: [
                SkeletonListItem(),
                SizedBox(height: 8.0),
                SkeletonListItem(),
                SizedBox(height: 8.0),
                SkeletonListItem(),
              ],
            )
          else if (widget.signals.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22.0),
              decoration: BoxDecoration(
                color: appTheme.surfaceHigh.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(16.0),
                border: Border.all(color: appTheme.border),
              ),
              child: Column(
                children: [
                  Icon(Icons.filter_list_off_rounded, color: appTheme.mutedText, size: 28.0),
                  const SizedBox(height: 8.0),
                  Text(
                    'No signals match your current filters',
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: appTheme.text,
                    ),
                  ),
                  const SizedBox(height: 8.0),
                  TextButton(
                    onPressed: () {
                      _searchCtrl.clear();
                      widget.onSearchChanged('');
                      widget.onSelectImpact('All');
                      if (widget.showPinnedOnly) widget.onToggleShowPinned();
                    },
                    child: Text(
                      'Reset Filters',
                      style: GoogleFonts.inter(
                        color: appTheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: widget.signals.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10.0),
              itemBuilder: (context, idx) {
                final sig = widget.signals[idx];
                final isPinned = widget.pinnedIds.contains(sig.id);
                final impColor = _impactColor(sig.impactLevel, appTheme);

                return _signalRow(context, sig, isPinned, impColor, appTheme);
              },
            ),
        ],
      ),
    );
  }

  Widget _signalRow(
    BuildContext context,
    IntelligenceSignal sig,
    bool isPinned,
    Color impColor,
    AppThemeExtension appTheme,
  ) {
    final compactWidth = MediaQuery.of(context).size.width < 680;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => SignalDetailSheet.show(
          context,
          signal: sig,
          isPinned: isPinned,
          onTogglePin: () => widget.onTogglePin(sig.id),
          onConsultAssistant: () => widget.onConsultSignal(sig),
        ),
        borderRadius: BorderRadius.circular(18.0),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
          decoration: BoxDecoration(
            color: appTheme.surfaceHigh.withValues(alpha: appTheme.isDark ? 0.65 : 0.90),
            borderRadius: BorderRadius.circular(18.0),
            border: Border.all(
              color: isPinned
                  ? appTheme.primary.withValues(alpha: 0.45)
                  : appTheme.border,
              width: 1.0,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 42.0,
                height: 42.0,
                decoration: BoxDecoration(
                  color: impColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12.0),
                  border: Border.all(color: impColor.withValues(alpha: 0.30)),
                ),
                child: Icon(_categoryIcon(sig.category), color: impColor, size: 20.0),
              ),
              const SizedBox(width: 12.0),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sig.headline,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: appTheme.text,
                      ),
                    ),
                    const SizedBox(height: 3.0),
                    Text(
                      '${sig.category} · ${sig.source} · ${sig.timeAgo}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 11.0,
                        color: appTheme.mutedText,
                      ),
                    ),
                    if (isSafeHttpUrl(sig.url)) ...[
                      const SizedBox(height: 4.0),
                      InkWell(
                        key: Key('signal_source_link_${sig.id}'),
                        onTap: () => openExternalSignalUrl(context, sig.url),
                        borderRadius: BorderRadius.circular(6.0),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.open_in_new_rounded,
                              size: 12.0,
                              color: appTheme.primary,
                            ),
                            const SizedBox(width: 4.0),
                            Flexible(
                              child: Text(
                                formatSignalUrlDomain(sig.url),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 11.0,
                                  fontWeight: FontWeight.w600,
                                  color: appTheme.primary,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10.0),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9.0, vertical: 4.0),
                decoration: BoxDecoration(
                  color: impColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10.0),
                ),
                child: Text(
                  sig.impactLevel,
                  style: GoogleFonts.inter(
                    fontSize: 11.0,
                    fontWeight: FontWeight.w700,
                    color: impColor,
                  ),
                ),
              ),

              if (!compactWidth) ...[
                const SizedBox(width: 12.0),
                Text(
                  '${sig.confidencePercent}%',
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: appTheme.mutedText,
                  ),
                ),
                const SizedBox(width: 12.0),
                WaveSparkline(
                  width: 50.0,
                  height: 18.0,
                  color: impColor,
                  strokeWidth: 1.8,
                  customPoints: sig.trendPoints,
                ),
              ],

              const SizedBox(width: 6.0),
              IconButton(
                tooltip: isPinned ? 'Unpin Signal' : 'Pin Signal',
                onPressed: () => widget.onTogglePin(sig.id),
                icon: Icon(
                  isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                  size: 18.0,
                  color: isPinned ? appTheme.primary : appTheme.mutedText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

