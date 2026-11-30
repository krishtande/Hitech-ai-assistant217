import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/memory/models/memory_item.dart';
import 'package:hitech/shared/widgets/gold_button.dart';
import 'package:hitech/shared/widgets/ghost_button.dart';
import 'package:hitech/shared/widgets/luxury_text_field.dart';

class MemoryEditDialog extends StatefulWidget {
  final MemoryItem? initialItem;
  final void Function({
    required String title,
    required String content,
    required MemoryCategory category,
    required bool isPinned,
  }) onSave;

  const MemoryEditDialog({
    super.key,
    this.initialItem,
    required this.onSave,
  });

  @override
  State<MemoryEditDialog> createState() => _MemoryEditDialogState();
}

class _MemoryEditDialogState extends State<MemoryEditDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;
  late MemoryCategory _category;
  late bool _isPinned;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.initialItem?.title ?? '');
    _contentController = TextEditingController(text: widget.initialItem?.content ?? '');
    _category = widget.initialItem?.category ?? MemoryCategory.preference;
    _isPinned = widget.initialItem?.isPinned ?? true;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  void _handleSave() {
    final title = _titleController.text.trim();
    final content = _contentController.text.trim();
    if (title.isEmpty || content.isEmpty) return;

    widget.onSave(
      title: title,
      content: content,
      category: _category,
      isPinned: _isPinned,
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;
    final isEdit = widget.initialItem != null;

    return Dialog(
      backgroundColor: isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.lgBorderRadius,
        side: BorderSide(
          color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
          width: 1.0,
        ),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580.0),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isEdit ? 'Edit Context Fact' : 'Add Context Memory',
                    style: GoogleFonts.playfairDisplay(
                      fontSize: 20.0,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded, color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              // Title Field
              Text(
                'TOPIC OR ENTITY TITLE',
                style: GoogleFonts.inter(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                  color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                ),
              ),
              const SizedBox(height: 6.0),
              LuxuryTextField(
                controller: _titleController,
                hintText: 'e.g., Executive Communication Protocol',
              ),
              const SizedBox(height: AppSpacing.md),

              // Category Picker
              Text(
                'CATEGORY',
                style: GoogleFonts.inter(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                  color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                ),
              ),
              const SizedBox(height: 6.0),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14.0),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.onyxBackground : AppColors.pearlBackground,
                  borderRadius: AppRadius.mdBorderRadius,
                  border: Border.all(
                    color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                  ),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<MemoryCategory>(
                    value: _category,
                    isExpanded: true,
                    dropdownColor: isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurface,
                    items: MemoryCategory.values.map((cat) {
                      return DropdownMenuItem(
                        value: cat,
                        child: Text(
                          cat.label,
                          style: GoogleFonts.inter(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: textColor,
                          ),
                        ),
                      );
                    }).toList(),
                    onChanged: (cat) {
                      if (cat != null) setState(() => _category = cat);
                    },
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Fact Content Field
              Text(
                'MEMORY FACT / INSTRUCTION',
                style: GoogleFonts.inter(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                  color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                ),
              ),
              const SizedBox(height: 6.0),
              TextField(
                controller: _contentController,
                maxLines: 4,
                style: GoogleFonts.inter(
                  fontSize: 14.0,
                  color: textColor,
                ),
                decoration: InputDecoration(
                  hintText: 'Detailed rule, preference, key person detail, or strategic constraint...',
                  hintStyle: GoogleFonts.inter(
                    fontSize: 13.5,
                    color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                  ),
                  filled: true,
                  fillColor: isDark ? AppColors.onyxBackground : AppColors.pearlBackground,
                  contentPadding: const EdgeInsets.all(AppSpacing.md),
                  border: OutlineInputBorder(
                    borderRadius: AppRadius.mdBorderRadius,
                    borderSide: BorderSide(
                      color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: AppRadius.mdBorderRadius,
                    borderSide: BorderSide(
                      color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: AppRadius.mdBorderRadius,
                    borderSide: BorderSide(color: gold, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Pin switch
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pin to Active Prompt Context',
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: textColor,
                        ),
                      ),
                      Text(
                        'Automatically injected into all AI conversations',
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                        ),
                      ),
                    ],
                  ),
                  Switch(
                    value: _isPinned,
                    onChanged: (val) => setState(() => _isPinned = val),
                    activeThumbColor: gold,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              // Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  GhostButton(
                    text: 'Cancel',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  GoldButton(
                    text: isEdit ? 'Update Fact' : 'Save to Vault',
                    onPressed: _handleSave,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
