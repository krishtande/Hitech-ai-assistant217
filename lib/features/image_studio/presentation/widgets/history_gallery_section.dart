import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/image_studio/state/image_studio_models.dart';
import 'package:hitech/shared/widgets/glass_card.dart';

/// Searchable local history gallery displaying model attribution on every generated card.
class HistoryGallerySection extends StatelessWidget {
  final List<GeneratedImageItem> allItems;
  final List<GeneratedImageItem> filteredItems;
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<GeneratedImageItem> onSelectItem;
  final ValueChanged<String> onDeleteItem;
  final VoidCallback onClearAll;

  const HistoryGallerySection({
    super.key,
    required this.allItems,
    required this.filteredItems,
    required this.searchController,
    required this.onSearchChanged,
    required this.onSelectItem,
    required this.onDeleteItem,
    required this.onClearAll,
  });

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final primary = appTheme.primary;

    return GlassCard(
      borderRadius: BorderRadius.circular(18),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.collections_rounded, size: 18, color: primary),
              const SizedBox(width: 8),
              Text(
                'Local History Gallery',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: appTheme.text,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${allItems.length}',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: primary,
                  ),
                ),
              ),
              const Spacer(),
              if (allItems.isNotEmpty)
                TextButton.icon(
                  icon: Icon(Icons.delete_sweep_outlined, size: 15, color: appTheme.mutedText),
                  label: Text(
                    'Clear',
                    style: GoogleFonts.inter(fontSize: 11.5, color: appTheme.mutedText),
                  ),
                  onPressed: onClearAll,
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: searchController,
            onChanged: onSearchChanged,
            style: GoogleFonts.inter(fontSize: 12.5, color: appTheme.text),
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: Icon(Icons.search_rounded, size: 18, color: appTheme.mutedText),
              suffixIcon: searchController.text.isNotEmpty
                  ? IconButton(
                      icon: Icon(Icons.close_rounded, size: 16, color: appTheme.mutedText),
                      onPressed: () {
                        searchController.clear();
                        onSearchChanged('');
                      },
                    )
                  : null,
              hintText: 'Search history by prompt, style, provider, or model...',
              hintStyle: GoogleFonts.inter(fontSize: 12, color: appTheme.mutedText),
              filled: true,
              fillColor: appTheme.surfaceHigh,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: appTheme.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: appTheme.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: primary),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (allItems.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'Generated images will appear here automatically.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(fontSize: 12, color: appTheme.mutedText),
              ),
            )
          else if (filteredItems.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'No matching history items for "${searchController.text}".',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(fontSize: 12, color: appTheme.mutedText),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth >= 780
                    ? 4
                    : (constraints.maxWidth >= 500 ? 3 : 2);
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 0.78,
                  ),
                  itemCount: filteredItems.length,
                  itemBuilder: (context, idx) {
                    final item = filteredItems[idx];
                    return _HistoryCard(
                      item: item,
                      onTap: () => onSelectItem(item),
                      onDelete: () => onDeleteItem(item.id),
                    );
                  },
                );
              },
            ),
        ],
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  final GeneratedImageItem item;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _HistoryCard({
    required this.item,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final primary = appTheme.primary;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(
          color: appTheme.surfaceHigh,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: appTheme.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(11)),
                    child: Image.memory(item.bytes, fit: BoxFit.cover),
                  ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Material(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        onTap: onDelete,
                        borderRadius: BorderRadius.circular(14),
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(Icons.close_rounded, size: 14, color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 6,
                    left: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        item.aspectRatio.shortLabel,
                        style: GoogleFonts.inter(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 7, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.prompt.isNotEmpty ? item.prompt : item.finalPrompt,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: appTheme.text,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${item.formattedProvider} · ${item.model}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        color: primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
