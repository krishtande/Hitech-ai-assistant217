import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/image_studio/presentation/widgets/studio_progress_and_error.dart';
import 'package:hitech/features/image_studio/services/image_generator_service.dart';
import 'package:hitech/features/image_studio/state/image_studio_controller.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/gold_button.dart';

/// Composer card containing prompt box, editable Enhance preview, style chips,
/// aspect ratio selector, optional seed, edit mode controls, and friendly error banner.
class PromptComposerCard extends StatelessWidget {
  final TextEditingController promptController;
  final TextEditingController enhancedController;
  final TextEditingController seedController;
  final ImageStudioState state;
  final ImageStudioNotifier notifier;
  final bool hasTarget;
  final VoidCallback onPickImage;
  final VoidCallback onSubmit;
  final VoidCallback onGenerateNew;
  final VoidCallback onApplyEdit;
  final VoidCallback onEnhancePreview;

  const PromptComposerCard({
    super.key,
    required this.promptController,
    required this.enhancedController,
    required this.seedController,
    required this.state,
    required this.notifier,
    required this.hasTarget,
    required this.onPickImage,
    required this.onSubmit,
    required this.onGenerateNew,
    required this.onApplyEdit,
    required this.onEnhancePreview,
  });

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final isDark = appTheme.isDark;
    final primaryColor = appTheme.primary;
    final isBusy = state.isGenerating || state.isEditing;

    return GlassCard(
      borderRadius: BorderRadius.circular(18),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Attached reference / Edit mode notice
          if (state.sourceReferenceImageBytes != null)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF181C26) : appTheme.surfaceHigh,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: (isDark ? Colors.cyanAccent : primaryColor).withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Image.memory(
                      state.sourceReferenceImageBytes!,
                      width: 44,
                      height: 44,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          state.isEditComposerActive
                              ? 'Editing Current Image'
                              : 'Target Image Loaded',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: isDark ? Colors.cyanAccent : primaryColor,
                          ),
                        ),
                        Text(
                          'Describe what to change below in English or Hinglish (e.g. "add golden sunset glow").',
                          style: TextStyle(fontSize: 11, color: appTheme.mutedText),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, size: 18, color: appTheme.mutedText),
                    onPressed: notifier.clearSourceImage,
                    tooltip: 'Exit edit mode',
                  ),
                ],
              ),
            ),

          // Main Prompt Field + Inline Enhance Button
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: promptController,
                  maxLines: 3,
                  minLines: 2,
                  onChanged: notifier.setPrompt,
                  style: GoogleFonts.inter(fontSize: 14, color: appTheme.text),
                  decoration: InputDecoration(
                    hintText: state.sourceReferenceImageBytes != null
                        ? 'Describe edits (e.g. "make background sunny beach", "chehre pe smile lao")...'
                        : 'Describe your image in English, Hindi, or Hinglish...',
                    hintStyle: GoogleFonts.inter(fontSize: 13, color: appTheme.mutedText),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: appTheme.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: appTheme.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: primaryColor, width: 1.5),
                    ),
                    filled: true,
                    fillColor: isDark ? const Color(0xFF13131A) : appTheme.surfaceHigh,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: primaryColor,
                  side: BorderSide(color: primaryColor.withValues(alpha: 0.7)),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: (isBusy || state.isEnhancingPrompt) ? null : onEnhancePreview,
                icon: state.isEnhancingPrompt
                    ? SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: primaryColor),
                      )
                    : const Icon(Icons.auto_fix_high_rounded, size: 17),
                label: Text(
                  state.isEnhancingPrompt ? 'Enhancing...' : 'Enhance',
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),

          // Editable Enhanced English Prompt Preview Card (Requirement 1)
          if (state.hasEnhancedPreview) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: primaryColor.withValues(alpha: isDark ? 0.10 : 0.06),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: primaryColor.withValues(alpha: 0.45)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.auto_awesome_rounded, size: 15, color: primaryColor),
                      const SizedBox(width: 6),
                      Text(
                        'Enhanced English Prompt (Editable)',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: primaryColor,
                        ),
                      ),
                      if (state.enhancedDetectedLanguage != null &&
                          state.enhancedDetectedLanguage!.toLowerCase() != 'english') ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: primaryColor.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${state.enhancedDetectedLanguage!.toUpperCase()} -> EN',
                            style: GoogleFonts.inter(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: primaryColor,
                            ),
                          ),
                        ),
                      ],
                      const Spacer(),
                      TextButton(
                        onPressed: () {
                          enhancedController.clear();
                          notifier.clearEnhancedPreview();
                        },
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          'Discard',
                          style: GoogleFonts.inter(fontSize: 11, color: appTheme.mutedText),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: enhancedController,
                    maxLines: 3,
                    minLines: 2,
                    onChanged: notifier.setEnhancedPromptPreview,
                    style: GoogleFonts.inter(fontSize: 12.5, color: appTheme.text, height: 1.35),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'Edit improved English prompt before generating...',
                      hintStyle: GoogleFonts.inter(fontSize: 12, color: appTheme.mutedText),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: appTheme.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: appTheme.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: primaryColor),
                      ),
                      filled: true,
                      fillColor: appTheme.surface,
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 12),

          // Style Chips (Requirement 2)
          Text(
            'Style Preset',
            style: GoogleFonts.inter(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: appTheme.mutedText,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: AiImageStyle.studioPresets.map((style) {
              final selected = state.selectedStyle.apiKey == style.apiKey;
              return ChoiceChip(
                label: Text(
                  style.label,
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? primaryColor : appTheme.text,
                  ),
                ),
                selected: selected,
                showCheckmark: false,
                backgroundColor: appTheme.surfaceHigh,
                selectedColor: primaryColor.withValues(alpha: 0.16),
                side: BorderSide(color: selected ? primaryColor : appTheme.border),
                onSelected: isBusy ? null : (_) => notifier.setStyle(style),
              );
            }).toList(),
          ),

          const SizedBox(height: 12),

          // Aspect Ratio Selector + Optional Seed + Controls (Requirement 2)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // Aspect ratio selector pills
              for (final ratio in AiAspectRatio.values)
                ChoiceChip(
                  avatar: Icon(
                    _aspectIcon(ratio),
                    size: 14,
                    color: state.selectedAspectRatio == ratio ? primaryColor : appTheme.mutedText,
                  ),
                  label: Text(
                    ratio.shortLabel,
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: state.selectedAspectRatio == ratio
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: state.selectedAspectRatio == ratio ? primaryColor : appTheme.text,
                    ),
                  ),
                  selected: state.selectedAspectRatio == ratio,
                  showCheckmark: false,
                  backgroundColor: appTheme.surfaceHigh,
                  selectedColor: primaryColor.withValues(alpha: 0.16),
                  side: BorderSide(
                    color: state.selectedAspectRatio == ratio ? primaryColor : appTheme.border,
                  ),
                  onSelected: isBusy ? null : (_) => notifier.setAspectRatio(ratio),
                ),

              // Optional numeric Seed field
              SizedBox(
                width: 158,
                child: TextField(
                  controller: seedController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: GoogleFonts.jetBrainsMono(fontSize: 11.5, color: appTheme.text),
                  onChanged: (val) {
                    final parsed = int.tryParse(val.trim());
                    notifier.setCustomSeed(parsed);
                  },
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                    labelText: 'Seed (optional)',
                    labelStyle: GoogleFonts.inter(fontSize: 11, color: appTheme.mutedText),
                    hintText: 'Auto',
                    hintStyle: GoogleFonts.inter(fontSize: 11, color: appTheme.mutedText),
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
                      borderSide: BorderSide(color: primaryColor),
                    ),
                    filled: true,
                    fillColor: appTheme.surfaceHigh,
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (seedController.text.isNotEmpty)
                          IconButton(
                            icon: Icon(Icons.close_rounded, size: 15, color: appTheme.mutedText),
                            tooltip: 'Clear seed',
                            visualDensity: VisualDensity.compact,
                            onPressed: () {
                              seedController.clear();
                              notifier.clearCustomSeed();
                            },
                          ),
                        IconButton(
                          icon: Icon(Icons.casino_outlined, size: 16, color: primaryColor),
                          tooltip: 'Random seed',
                          visualDensity: VisualDensity.compact,
                          onPressed: notifier.randomizeSeed,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Variants Dropdown (1 or 4)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: appTheme.surfaceHigh,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: appTheme.border),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: state.variants,
                    dropdownColor: appTheme.surface,
                    iconEnabledColor: appTheme.mutedText,
                    style: TextStyle(fontSize: 11, color: appTheme.text, fontWeight: FontWeight.w500),
                    items: const [
                      DropdownMenuItem(value: 1, child: Text('1 Image')),
                      DropdownMenuItem(value: 4, child: Text('4 Variants Grid')),
                    ],
                    onChanged: isBusy ? null : (v) => v != null ? notifier.setVariants(v) : null,
                  ),
                ),
              ),

              // Upload image to edit
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: appTheme.text,
                  side: BorderSide(color: appTheme.border),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: isBusy ? null : onPickImage,
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 16),
                label: const Text('Upload to Edit', style: TextStyle(fontSize: 11)),
              ),

              // Auto Magic Prompt toggle
              FilterChip(
                label: Text(
                  'Auto Enhance',
                  style: TextStyle(
                    fontSize: 11,
                    color: state.magicPrompt ? primaryColor : appTheme.text,
                    fontWeight: state.magicPrompt ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
                selected: state.magicPrompt,
                backgroundColor: appTheme.surfaceHigh,
                selectedColor: primaryColor.withValues(alpha: 0.14),
                checkmarkColor: primaryColor,
                side: BorderSide(color: state.magicPrompt ? primaryColor : appTheme.border),
                onSelected: (v) => notifier.setMagicPrompt(v),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Primary Generate / Edit buttons
          if (hasTarget && !isBusy) ...[
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: GoldButton(
                    text: 'Generate Image',
                    icon: Icons.auto_awesome_rounded,
                    onPressed: onGenerateNew,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: OutlinedButton.icon(
                    icon: Icon(Icons.auto_fix_high_rounded, size: 16, color: primaryColor),
                    label: Text(
                      'Apply AI Edit',
                      style: TextStyle(
                        color: primaryColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: primaryColor),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: onApplyEdit,
                  ),
                ),
              ],
            ),
          ] else ...[
            GoldButton(
              text: isBusy
                  ? '${state.generationStage.label}...'
                  : 'Generate Image',
              icon: isBusy ? Icons.hourglass_top_rounded : Icons.auto_awesome_rounded,
              isLoading: isBusy,
              onPressed: isBusy ? null : onSubmit,
            ),
          ],

          // Friendly Categorized Error Banner with Retry (Requirement 6)
          if (state.structuredError != null) ...[
            const SizedBox(height: 12),
            FriendlyErrorCard(
              error: state.structuredError!,
              onRetry: notifier.retryLastAction,
            ),
          ] else if (state.generationError != null) ...[
            const SizedBox(height: 12),
            FriendlyErrorCard(
              error: ImageStudioError.fromException(state.generationError!),
              onRetry: notifier.retryLastAction,
            ),
          ],
        ],
      ),
    );
  }

  static IconData _aspectIcon(AiAspectRatio ratio) {
    switch (ratio) {
      case AiAspectRatio.square:
        return Icons.crop_square_rounded;
      case AiAspectRatio.landscape:
        return Icons.crop_16_9_rounded;
      case AiAspectRatio.story:
        return Icons.stay_current_portrait_rounded;
      case AiAspectRatio.portrait:
        return Icons.crop_portrait_rounded;
    }
  }
}
