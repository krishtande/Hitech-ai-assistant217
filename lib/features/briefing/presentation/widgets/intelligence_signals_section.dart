import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/shared/widgets/glass_card.dart';

class IntelligenceSignalsSection extends StatelessWidget {
  final List<IntelligenceSignal> signals;
  final String selectedCategory;
  final ValueChanged<String> onSelectCategory;

  const IntelligenceSignalsSection({
    super.key,
    required this.signals,
    required this.selectedCategory,
    required this.onSelectCategory,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;

    final categories = ['All', 'AI & Silicon', 'Macroeconomics', 'M&A Strategy', 'Geopolitics'];

    final filteredSignals = selectedCategory == 'All'
        ? signals
        : signals.where((s) => s.category == selectedCategory).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.bolt_rounded, color: gold, size: 20.0),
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
                      color: isSelected
                          ? (isDark ? AppColors.onyxBackground : Colors.white)
                          : (isDark ? AppColors.ivoryText : AppColors.darkCharcoalText),
                    ),
                  ),
                  selected: isSelected,
                  selectedColor: gold,
                  backgroundColor: isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurfaceElevated,
                  side: BorderSide(
                    color: isSelected
                        ? gold
                        : (isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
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
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: filteredSignals.length,
          separatorBuilder: (context, index) => const SizedBox(height: AppSpacing.md),
          itemBuilder: (context, index) {
            final sig = filteredSignals[index];

            return GlassCard(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Meta info row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                            decoration: BoxDecoration(
                              color: gold.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6.0),
                            ),
                            child: Text(
                              sig.category.toUpperCase(),
                              style: GoogleFonts.inter(
                                fontSize: 10.0,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                                color: gold,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Text(
                            sig.source,
                            style: GoogleFonts.inter(
                              fontSize: 12.0,
                              fontWeight: FontWeight.w500,
                              color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '${sig.timeAgo} · ${sig.readDuration}',
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                        ),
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
                      color: isDark ? AppColors.ivoryText.withValues(alpha: 0.88) : AppColors.darkCharcoalText,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Bottom Action Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                        decoration: BoxDecoration(
                          color: (isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurfaceElevated),
                          borderRadius: AppRadius.pillBorderRadius,
                          border: Border.all(
                            color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                          ),
                        ),
                        child: Text(
                          sig.impact,
                          style: GoogleFonts.inter(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: gold,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          context.go('/chat');
                        },
                        icon: Icon(Icons.psychology_outlined, size: 16.0, color: gold),
                        label: Text(
                          'Analyze Impact in Chat',
                          style: GoogleFonts.inter(
                            fontSize: 12.0,
                            fontWeight: FontWeight.w600,
                            color: gold,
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
