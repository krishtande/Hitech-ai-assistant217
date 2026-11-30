import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/memory/models/memory_item.dart';
import 'package:hitech/shared/widgets/luxury_text_field.dart';

class MemorySearchAndFilters extends StatelessWidget {
  final String searchQuery;
  final MemoryCategory? selectedCategory;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<MemoryCategory?> onCategorySelected;
  final Map<MemoryCategory?, int> counts;

  const MemorySearchAndFilters({
    super.key,
    required this.searchQuery,
    required this.selectedCategory,
    required this.onSearchChanged,
    required this.onCategorySelected,
    required this.counts,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Search bar
        LuxuryTextField(
          hintText: 'Search memories, entities, rules, or preferences...',
          prefixIcon: const Icon(Icons.search_rounded, size: 20.0),
          onChanged: onSearchChanged,
        ),
        const SizedBox(height: AppSpacing.md),

        // Category ChoiceChips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              // 'All' Pill
              Padding(
                padding: const EdgeInsets.only(right: 8.0),
                child: ChoiceChip(
                  label: Text(
                    'All (${counts[null] ?? 0})',
                    style: GoogleFonts.inter(
                      fontSize: 12.0,
                      fontWeight: selectedCategory == null ? FontWeight.w700 : FontWeight.w500,
                      color: selectedCategory == null
                          ? (isDark ? AppColors.onyxBackground : Colors.white)
                          : (isDark ? AppColors.ivoryText : AppColors.darkCharcoalText),
                    ),
                  ),
                  selected: selectedCategory == null,
                  selectedColor: gold,
                  backgroundColor: isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurfaceElevated,
                  side: BorderSide(
                    color: selectedCategory == null
                        ? gold
                        : (isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
                  ),
                  shape: const RoundedRectangleBorder(borderRadius: AppRadius.pillBorderRadius),
                  onSelected: (_) => onCategorySelected(null),
                ),
              ),

              // Specific Categories
              ...MemoryCategory.values.map((cat) {
                final isSelected = selectedCategory == cat;
                final count = counts[cat] ?? 0;
                return Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: ChoiceChip(
                    label: Text(
                      '${cat.label} ($count)',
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
                    onSelected: (_) => onCategorySelected(cat),
                  ),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }
}
