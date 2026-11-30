import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/prompts/models/prompt_template.dart';
import 'package:hitech/features/prompts/services/prompt_library_service.dart';
import 'package:hitech/shared/widgets/ghost_button.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/gold_button.dart';

/// Modal dialog for browsing, filling variables, creating, and exporting/importing Prompt Library templates
class PromptLibraryDialog extends ConsumerStatefulWidget {
  final ValueChanged<String> onSelectPrompt;

  const PromptLibraryDialog({
    super.key,
    required this.onSelectPrompt,
  });

  static Future<void> show(
    BuildContext context, {
    required ValueChanged<String> onSelectPrompt,
  }) {
    return showDialog(
      context: context,
      builder: (ctx) => PromptLibraryDialog(onSelectPrompt: onSelectPrompt),
    );
  }

  @override
  ConsumerState<PromptLibraryDialog> createState() => _PromptLibraryDialogState();
}

class _PromptLibraryDialogState extends ConsumerState<PromptLibraryDialog> {
  String _searchQuery = '';
  String _selectedCategory = 'All';
  List<PromptTemplate> _templates = [];
  bool _isLoading = true;

  final List<String> _categories = ['All', 'Leadership', 'Strategy', 'Finance', 'Operations', 'Custom'];

  @override
  void initState() {
    super.initState();
    _loadTemplates();
  }

  Future<void> _loadTemplates() async {
    final service = ref.read(promptLibraryServiceProvider);
    final list = await service.getTemplates();
    if (mounted) {
      setState(() {
        _templates = list;
        _isLoading = false;
      });
    }
  }

  void _onTemplateTap(PromptTemplate template) {
    final vars = template.variables;
    if (vars.isEmpty) {
      widget.onSelectPrompt(template.templateText);
      Navigator.of(context).pop();
      return;
    }

    _showVariableFillerModal(template);
  }

  void _showVariableFillerModal(PromptTemplate template) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;

    final controllers = <String, TextEditingController>{};
    for (final v in template.variables) {
      controllers[v] = TextEditingController();
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.lgBorderRadius,
          side: BorderSide(color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
        ),
        title: Row(
          children: [
            Icon(Icons.tune_rounded, color: goldColor, size: 22),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                'Configure "${template.title}"',
                style: GoogleFonts.playfairDisplay(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Fill in the variables below to substitute into the executive template:',
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                ...template.variables.map((varName) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          varName.toUpperCase(),
                          style: GoogleFonts.firaCode(
                            fontSize: 11.0,
                            fontWeight: FontWeight.w600,
                            color: goldColor,
                          ),
                        ),
                        const SizedBox(height: 4),
                        TextField(
                          controller: controllers[varName],
                          style: GoogleFonts.inter(fontSize: 13, color: textColor),
                          decoration: InputDecoration(
                            hintText: 'Enter $varName…',
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            border: OutlineInputBorder(
                              borderRadius: AppRadius.smBorderRadius,
                              borderSide: BorderSide(
                                color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
        actions: [
          GhostButton(
            text: 'Cancel',
            onPressed: () => Navigator.of(ctx).pop(),
          ),
          GoldButton(
            text: 'Insert into Prompt',
            icon: Icons.send_rounded,
            onPressed: () {
              final values = <String, String>{};
              for (final entry in controllers.entries) {
                values[entry.key] = entry.value.text.trim().isEmpty ? '{${entry.key}}' : entry.value.text.trim();
              }
              final substituted = template.substitute(values);
              Navigator.of(ctx).pop();
              Navigator.of(context).pop();
              widget.onSelectPrompt(substituted);
            },
          ),
        ],
      ),
    );
  }

  void _showNewTemplateDialog() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;

    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final textCtrl = TextEditingController();
    String category = 'Strategy';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          backgroundColor: isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurface,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.lgBorderRadius,
            side: BorderSide(color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
          ),
          title: Text(
            'Create Prompt Template',
            style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.w700, color: textColor),
          ),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: titleCtrl,
                    style: GoogleFonts.inter(color: textColor),
                    decoration: const InputDecoration(labelText: 'Title', hintText: 'e.g. M&A Diligence Synthesis'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    controller: descCtrl,
                    style: GoogleFonts.inter(color: textColor),
                    decoration: const InputDecoration(labelText: 'Description', hintText: 'Short summary of purpose'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    dropdownColor: isDark ? AppColors.onyxSurface : AppColors.pearlSurface,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: _categories.where((c) => c != 'All').map((c) {
                      return DropdownMenuItem(value: c, child: Text(c, style: GoogleFonts.inter(color: textColor)));
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setDlgState(() => category = val);
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    controller: textCtrl,
                    maxLines: 4,
                    style: GoogleFonts.inter(color: textColor),
                    decoration: const InputDecoration(
                      labelText: 'Template Text (Use {variable} for inputs)',
                      hintText: 'Conduct an executive audit on {target} focused on {dimension}. Tone: {tone}.',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            GhostButton(text: 'Cancel', onPressed: () => Navigator.of(ctx).pop()),
            GoldButton(
              text: 'Save Template',
              onPressed: () async {
                if (titleCtrl.text.trim().isEmpty || textCtrl.text.trim().isEmpty) return;
                final nav = Navigator.of(ctx);
                await ref.read(promptLibraryServiceProvider).createTemplate(
                      title: titleCtrl.text.trim(),
                      description: descCtrl.text.trim(),
                      templateText: textCtrl.text.trim(),
                      category: category,
                    );
                if (!mounted) return;
                nav.pop();
                _loadTemplates();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _exportJson() async {
    final jsonStr = await ref.read(promptLibraryServiceProvider).exportToJson();
    await Clipboard.setData(ClipboardData(text: jsonStr));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Prompt Library JSON copied to clipboard'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _importJson() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;
    final importCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurface,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.lgBorderRadius),
        title: Text('Import Templates from JSON', style: GoogleFonts.playfairDisplay(color: textColor)),
        content: SizedBox(
          width: 500,
          child: TextField(
            controller: importCtrl,
            maxLines: 8,
            style: GoogleFonts.firaCode(fontSize: 11.5, color: textColor),
            decoration: const InputDecoration(
              hintText: 'Paste prompt templates JSON array here…',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        actions: [
          GhostButton(text: 'Cancel', onPressed: () => Navigator.of(ctx).pop()),
          GoldButton(
            text: 'Import',
            onPressed: () async {
              final nav = Navigator.of(ctx);
              final messenger = ScaffoldMessenger.of(context);
              final count = await ref.read(promptLibraryServiceProvider).importFromJson(importCtrl.text.trim());
              if (!mounted) return;
              nav.pop();
              _loadTemplates();
              messenger.showSnackBar(
                SnackBar(
                  content: Text('Successfully imported $count prompt template${count == 1 ? "" : "s"}.'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;
    final subtextColor = isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText;
    final borderColor = isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight;

    var filtered = _templates;
    if (_selectedCategory != 'All') {
      filtered = filtered.where((t) => t.category == _selectedCategory).toList();
    }
    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.trim().toLowerCase();
      filtered = filtered.where((t) => t.title.toLowerCase().contains(q) || t.templateText.toLowerCase().contains(q)).toList();
    }

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(AppSpacing.md),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720.0, maxHeight: 680.0),
          child: GlassCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8.0),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: goldColor.withValues(alpha: 0.15),
                      ),
                      child: Icon(Icons.auto_stories_rounded, color: goldColor, size: 22.0),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Executive Prompt Library',
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 20.0,
                              fontWeight: FontWeight.w700,
                              color: textColor,
                            ),
                          ),
                          Text(
                            'Reusable prompt templates with variable interpolation & JSON portability',
                            style: GoogleFonts.inter(fontSize: 12.0, color: subtextColor),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // Search & Actions bar
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        onChanged: (val) => setState(() => _searchQuery = val),
                        style: GoogleFonts.inter(fontSize: 13, color: textColor),
                        decoration: InputDecoration(
                          hintText: 'Search templates by keyword or variable…',
                          prefixIcon: Icon(Icons.search_rounded, size: 18, color: goldColor),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          border: OutlineInputBorder(
                            borderRadius: AppRadius.pillBorderRadius,
                            borderSide: BorderSide(color: borderColor),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    GoldButton(
                      text: 'New',
                      icon: Icons.add_rounded,
                      onPressed: _showNewTemplateDialog,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    IconButton(
                      icon: const Icon(Icons.file_upload_outlined, size: 20),
                      tooltip: 'Import JSON',
                      onPressed: _importJson,
                    ),
                    IconButton(
                      icon: const Icon(Icons.file_download_outlined, size: 20),
                      tooltip: 'Export JSON',
                      onPressed: _exportJson,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),

                // Category chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _categories.map((cat) {
                      final isSelected = _selectedCategory == cat;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6.0),
                        child: ChoiceChip(
                          label: Text(cat),
                          selected: isSelected,
                          onSelected: (_) => setState(() => _selectedCategory = cat),
                          selectedColor: goldColor.withValues(alpha: 0.2),
                          backgroundColor: Colors.transparent,
                          side: BorderSide(
                            color: isSelected ? goldColor : borderColor.withValues(alpha: 0.5),
                          ),
                          labelStyle: GoogleFonts.inter(
                            fontSize: 11.5,
                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isSelected ? goldColor : subtextColor,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Divider(color: borderColor, height: 1.0),
                const SizedBox(height: AppSpacing.sm),

                // Template list
                Expanded(
                  child: _isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : filtered.isEmpty
                          ? Center(
                              child: Text(
                                'No matching prompt templates found',
                                style: GoogleFonts.inter(color: subtextColor),
                              ),
                            )
                          : ListView.separated(
                              itemCount: filtered.length,
                              separatorBuilder: (_, __) => Divider(color: borderColor.withValues(alpha: 0.3), height: 1.0),
                              itemBuilder: (context, index) {
                                final template = filtered[index];
                                final vars = template.variables;

                                return ListTile(
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                                  leading: IconButton(
                                    icon: Icon(
                                      template.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                                      color: template.isPinned ? goldColor : subtextColor,
                                      size: 18.0,
                                    ),
                                    onPressed: () async {
                                      await ref.read(promptLibraryServiceProvider).togglePin(template.id);
                                      _loadTemplates();
                                    },
                                  ),
                                  title: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          template.title,
                                          style: GoogleFonts.inter(
                                            fontSize: 14.0,
                                            fontWeight: FontWeight.w600,
                                            color: textColor,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
                                        decoration: BoxDecoration(
                                          color: goldColor.withValues(alpha: 0.1),
                                          borderRadius: AppRadius.pillBorderRadius,
                                        ),
                                        child: Text(
                                          template.category.toUpperCase(),
                                          style: GoogleFonts.inter(
                                            fontSize: 9.0,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 0.5,
                                            color: goldColor,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const SizedBox(height: 2),
                                      Text(
                                        template.description,
                                        style: GoogleFonts.inter(fontSize: 12.0, color: subtextColor),
                                      ),
                                      if (vars.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Wrap(
                                          spacing: 4,
                                          children: vars.map((v) {
                                            return Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                              decoration: BoxDecoration(
                                                color: Colors.black26,
                                                borderRadius: AppRadius.smBorderRadius,
                                                border: Border.all(color: goldColor.withValues(alpha: 0.3)),
                                              ),
                                              child: Text(
                                                '{$v}',
                                                style: GoogleFonts.firaCode(fontSize: 9.5, color: goldColor),
                                              ),
                                            );
                                          }).toList(),
                                        ),
                                      ],
                                    ],
                                  ),
                                  trailing: Icon(Icons.arrow_forward_ios_rounded, size: 14, color: goldColor),
                                  onTap: () => _onTemplateTap(template),
                                );
                              },
                            ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
