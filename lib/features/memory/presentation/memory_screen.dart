import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/memory/models/memory_item.dart';
import 'package:hitech/features/memory/presentation/widgets/cognitive_graph_card.dart';
import 'package:hitech/features/memory/presentation/widgets/memory_edit_dialog.dart';
import 'package:hitech/features/memory/presentation/widgets/memory_header_banner.dart';
import 'package:hitech/features/memory/presentation/widgets/memory_item_card.dart';
import 'package:hitech/features/memory/presentation/widgets/memory_search_and_filters.dart';
import 'package:hitech/features/memory/state/memory_controller.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/gold_button.dart';

/// Phase 4: Cognitive Memory & Personal Knowledge Vault Screen
class MemoryScreen extends ConsumerWidget {
  const MemoryScreen({super.key});

  void _showAddDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) => MemoryEditDialog(
        onSave: ({
          required String title,
          required String content,
          required MemoryCategory category,
          required bool isPinned,
        }) {
          final text = title.isNotEmpty ? '$title: $content' : content;
          ref.read(memoryControllerProvider.notifier).addMemory(
                text: text,
                category: category,
                pinned: isPinned,
              );
        },
      ),
    );
  }

  void _showEditDialog(BuildContext context, WidgetRef ref, MemoryItem item) {
    showDialog(
      context: context,
      builder: (context) => MemoryEditDialog(
        initialItem: item,
        onSave: ({
          required String title,
          required String content,
          required MemoryCategory category,
          required bool isPinned,
        }) {
          final text = title.isNotEmpty ? '$title: $content' : content;
          ref.read(memoryControllerProvider.notifier).updateMemory(
                id: item.id,
                text: text,
                category: category,
                pinned: isPinned,
              );
        },
      ),
    );
  }

  void _showDeleteDialog(BuildContext context, WidgetRef ref, MemoryItem item) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.lgBorderRadius,
          side: BorderSide(
            color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
          ),
        ),
        title: Text(
          'Delete Context Fact?',
          style: GoogleFonts.playfairDisplay(
            fontWeight: FontWeight.w700,
            color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
          ),
        ),
        content: Text(
          'Are you sure you want to permanently remove "${item.title}" from your on-device vault?',
          style: GoogleFonts.inter(
            fontSize: 13.5,
            color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Cancel',
              style: GoogleFonts.inter(
                color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              ref.read(memoryControllerProvider.notifier).deleteMemory(item.id);
              Navigator.of(context).pop();
            },
            child: Text(
              'Delete',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w700,
                color: const Color(0xFFF43F5E),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(memoryControllerProvider);
    final notifier = ref.read(memoryControllerProvider.notifier);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;

    // Calculate category counts
    final counts = <MemoryCategory?, int>{
      null: state.items.length,
    };
    for (final cat in MemoryCategory.values) {
      counts[cat] = state.items.where((i) => i.category == cat).length;
    }

    final filteredItems = state.filteredItems;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xl),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Banner
              MemoryHeaderBanner(
                totalCount: state.items.length,
                pinnedCount: state.pinnedCount,
                isContextInjectionEnabled: state.isContextInjectionEnabled,
                onToggleInjection: () => notifier.toggleContextInjection(),
                onAddMemory: () => _showAddDialog(context, ref),
              ),
              const SizedBox(height: AppSpacing.md),

              // Cognitive Graph Context Pipeline Status
              CognitiveGraphCard(
                pinnedCount: state.pinnedCount,
                isInjectionActive: state.isContextInjectionEnabled,
              ),
              const SizedBox(height: AppSpacing.xl),

              // Search & Categories
              MemorySearchAndFilters(
                searchQuery: state.searchQuery,
                selectedCategory: state.selectedCategory,
                onSearchChanged: (q) => notifier.setSearchQuery(q),
                onCategorySelected: (cat) => notifier.selectCategory(cat),
                counts: counts,
              ),
              const SizedBox(height: AppSpacing.lg),

              // Memory Items List
              if (state.isLoading && state.items.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(40.0),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (filteredItems.isEmpty)
                GlassCard(
                  padding: const EdgeInsets.all(AppSpacing.xxl),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.search_off_rounded,
                          size: 40.0,
                          color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'No Memories Match Search Criteria',
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 18.0,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: 6.0),
                        Text(
                          state.searchQuery.isNotEmpty
                              ? 'Try adjusting your search terms or clearing the filter.'
                              : 'Add your first contextual preference or entity.',
                          style: GoogleFonts.inter(
                            fontSize: 13.0,
                            color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        GoldButton(
                          text: 'Add Context Fact',
                          icon: Icons.add_rounded,
                          onPressed: () => _showAddDialog(context, ref),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: filteredItems.length,
                  separatorBuilder: (context, index) => const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, index) {
                    final item = filteredItems[index];
                    return MemoryItemCard(
                      item: item,
                      onTogglePin: () => notifier.togglePin(item.id),
                      onEdit: () => _showEditDialog(context, ref, item),
                      onDelete: () => _showDeleteDialog(context, ref, item),
                    );
                  },
                ),

              const SizedBox(height: AppSpacing.xxxl),
            ],
          ),
        ),
      ),
    );
  }
}
