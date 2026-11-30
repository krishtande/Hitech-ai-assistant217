import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/memory/models/memory_item.dart';
import 'package:hitech/shared/widgets/glass_card.dart';

class MemoryItemCard extends StatelessWidget {
  final MemoryItem item;
  final VoidCallback onTogglePin;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const MemoryItemCard({
    super.key,
    required this.item,
    required this.onTogglePin,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;

    Color categoryColor;
    switch (item.category) {
      case MemoryCategory.preference:
        categoryColor = gold;
        break;
      case MemoryCategory.person:
        categoryColor = const Color(0xFF38BDF8); // Sky blue
        break;
      case MemoryCategory.project:
        categoryColor = const Color(0xFFA78BFA); // Violet
        break;
      case MemoryCategory.fact:
        categoryColor = const Color(0xFFF43F5E); // Crimson rose
        break;
    }

    final formattedDate = DateFormat('MMM d, y').format(item.updatedAt);
    final confidencePct = (item.confidence * 100).toInt();

    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Meta Header Row
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                decoration: BoxDecoration(
                  color: categoryColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6.0),
                  border: Border.all(color: categoryColor.withValues(alpha: 0.35)),
                ),
                child: Text(
                  item.category.label.toUpperCase(),
                  style: GoogleFonts.inter(
                    fontSize: 10.0,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: categoryColor,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
                decoration: BoxDecoration(
                  color: (isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurfaceElevated),
                  borderRadius: AppRadius.pillBorderRadius,
                  border: Border.all(
                    color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                  ),
                ),
                child: Text(
                  '$confidencePct% CONFIDENCE',
                  style: GoogleFonts.inter(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                  ),
                ),
              ),
              const Spacer(),

              // Pin toggle button
              IconButton(
                tooltip: item.isPinned ? 'Unpin from Prompt Context' : 'Pin to Prompt Context',
                icon: Icon(
                  item.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                  size: 18.0,
                  color: item.isPinned ? gold : (isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText),
                ),
                visualDensity: VisualDensity.compact,
                onPressed: onTogglePin,
              ),

              // More options menu (Edit, Delete)
              PopupMenuButton<String>(
                icon: Icon(
                  Icons.more_vert_rounded,
                  size: 18.0,
                  color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                ),
                color: isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurface,
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadius.mdBorderRadius,
                  side: BorderSide(color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
                ),
                onSelected: (value) {
                  if (value == 'edit') onEdit();
                  if (value == 'delete') onDelete();
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(Icons.edit_outlined, size: 16.0, color: gold),
                        const SizedBox(width: 8.0),
                        Text('Edit Fact', style: GoogleFonts.inter(fontSize: 13.0, color: textColor)),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        const Icon(Icons.delete_outline_rounded, size: 16.0, color: Color(0xFFF43F5E)),
                        const SizedBox(width: 8.0),
                        Text('Delete Fact', style: GoogleFonts.inter(fontSize: 13.0, color: const Color(0xFFF43F5E))),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          // Title
          Text(
            item.title,
            style: GoogleFonts.playfairDisplay(
              fontSize: 16.5,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
          const SizedBox(height: 6.0),

          // Content Fact
          Text(
            item.content,
            style: GoogleFonts.inter(
              fontSize: 13.5,
              height: 1.5,
              color: isDark ? AppColors.ivoryText.withValues(alpha: 0.90) : AppColors.darkCharcoalText,
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Footer info
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Updated $formattedDate',
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                ),
              ),
              if (item.isPinned)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.check_circle_rounded, size: 12.0, color: gold),
                    const SizedBox(width: 4.0),
                    Text(
                      'ACTIVE IN CONTEXT',
                      style: GoogleFonts.inter(
                        fontSize: 10.0,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: gold,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}
