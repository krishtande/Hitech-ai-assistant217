import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:file_picker/file_picker.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/core/utils/image_download_helper.dart';
import 'package:hitech/features/chat/state/chat_controller.dart';
import 'package:hitech/features/image_studio/presentation/widgets/before_after_slider.dart';
import 'package:hitech/features/image_studio/presentation/widgets/debug_panel_overlay.dart';
import 'package:hitech/features/image_studio/presentation/widgets/history_gallery_section.dart';
import 'package:hitech/features/image_studio/presentation/widgets/inpainting_mask_editor.dart';
import 'package:hitech/features/image_studio/presentation/widgets/prompt_composer_card.dart';
import 'package:hitech/features/image_studio/presentation/widgets/studio_progress_and_error.dart';
import 'package:hitech/features/image_studio/services/image_generator_service.dart';
import 'package:hitech/features/image_studio/state/image_studio_controller.dart';
import 'package:hitech/shared/widgets/glass_card.dart';

class ImageGeneratorView extends ConsumerStatefulWidget {
  const ImageGeneratorView({super.key});

  @override
  ConsumerState<ImageGeneratorView> createState() => _ImageGeneratorViewState();
}

class _ImageGeneratorViewState extends ConsumerState<ImageGeneratorView> {
  final TextEditingController _promptController = TextEditingController();
  final TextEditingController _enhancedController = TextEditingController();
  final TextEditingController _seedController = TextEditingController();
  final TextEditingController _historySearchController = TextEditingController();

  bool _isFinalPromptExpanded = false;
  bool _isEditHistoryExpanded = false;

  @override
  void initState() {
    super.initState();
    final initial = ref.read(imageStudioControllerProvider);
    if (initial.prompt.isNotEmpty) {
      _promptController.text = initial.prompt;
    }
    if (initial.enhancedPromptPreview.isNotEmpty) {
      _enhancedController.text = initial.enhancedPromptPreview;
    }
    if (initial.customSeed != null) {
      _seedController.text = initial.customSeed.toString();
    }
    if (initial.historySearchQuery.isNotEmpty) {
      _historySearchController.text = initial.historySearchQuery;
    }
  }

  @override
  void dispose() {
    _promptController.dispose();
    _enhancedController.dispose();
    _seedController.dispose();
    _historySearchController.dispose();
    super.dispose();
  }

  Future<void> _pickImageForEdit() async {
    try {
      FilePickerResult? result;
      try {
        result = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['png', 'jpg', 'jpeg', 'webp'],
          withData: true,
        );
      } catch (_) {
        result = await FilePicker.pickFiles(type: FileType.image, withData: true);
      }

      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;
        Uint8List? bytes = file.bytes;

        if ((bytes == null || bytes.isEmpty) && file.path != null && !kIsWeb) {
          bytes = await File(file.path!).readAsBytes();
        }

        if (bytes != null && bytes.isNotEmpty) {
          ref.read(imageStudioControllerProvider.notifier).setSourceReferenceImage(bytes);
          if (!mounted) return;
          final appTheme = context.appTheme;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Image loaded! Describe what you want to change below.',
                style: TextStyle(color: appTheme.text),
              ),
              behavior: SnackBarBehavior.floating,
              backgroundColor: appTheme.surfaceHigh,
            ),
          );
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load image: $e')),
      );
    }
  }

  void _syncPromptInputsToNotifier() {
    final notifier = ref.read(imageStudioControllerProvider.notifier);
    notifier.setPrompt(_promptController.text.trim());
    final enhancedText = _enhancedController.text.trim();
    if (enhancedText.isNotEmpty) {
      notifier.setEnhancedPromptPreview(enhancedText);
    }
    final seedText = _seedController.text.trim();
    notifier.setCustomSeed(seedText.isEmpty ? null : int.tryParse(seedText));
  }

  void _submit() {
    final promptText = _promptController.text.trim();
    final enhancedText = _enhancedController.text.trim();
    if (promptText.isEmpty && enhancedText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter an image description or instruction.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    _syncPromptInputsToNotifier();
    ref.read(imageStudioControllerProvider.notifier).submitAction();
  }

  void _generateNew() {
    final promptText = _promptController.text.trim();
    final enhancedText = _enhancedController.text.trim();
    if (promptText.isEmpty && enhancedText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter an image description.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    _syncPromptInputsToNotifier();
    ref.read(imageStudioControllerProvider.notifier).generateImage();
  }

  void _applyEdit() {
    final text = _promptController.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please describe what to edit on this image.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    _syncPromptInputsToNotifier();
    ref.read(imageStudioControllerProvider.notifier).editCurrentImage();
  }

  void _enhancePreview() {
    final text = _promptController.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a prompt first to preview its enhanced English version.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    _syncPromptInputsToNotifier();
    ref.read(imageStudioControllerProvider.notifier).enhancePromptPreview();
  }

  Future<void> _copyPrompt(ImageStudioState state) async {
    final toCopy = state.finalPrompt.trim().isNotEmpty
        ? state.finalPrompt.trim()
        : (state.enhancedPromptPreview.trim().isNotEmpty
            ? state.enhancedPromptPreview.trim()
            : state.prompt.trim());
    if (toCopy.isEmpty) return;

    await Clipboard.setData(ClipboardData(text: toCopy));
    if (!mounted) return;
    final appTheme = context.appTheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Prompt copied to clipboard!',
          style: TextStyle(color: appTheme.text),
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: appTheme.surfaceHigh,
      ),
    );
  }

  Future<void> _downloadImage(Uint8List bytes, {String format = 'png'}) async {
    try {
      final fileName = 'HiTech_Studio_${DateTime.now().millisecondsSinceEpoch}.$format';
      final savedPath = await downloadImageBytes(bytes, fileName: fileName, format: format);
      if (!mounted) return;
      if (savedPath != null) {
        final appTheme = context.appTheme;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.download_done_rounded, color: appTheme.primary, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Image saved! ($savedPath)',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w500, color: appTheme.text),
                  ),
                ),
              ],
            ),
            backgroundColor: appTheme.surfaceHigh,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Download failed: $e'), behavior: SnackBarBehavior.floating),
      );
    }
  }

  void _showPrivacyNotice() {
    final appTheme = context.appTheme;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: appTheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: appTheme.border, width: 1.0),
        ),
        title: Row(
          children: [
            Icon(Icons.shield_rounded, color: appTheme.primary, size: 22),
            const SizedBox(width: 10),
            Text(
              'Privacy & Sovereign Policy',
              style: (appTheme.isDark ? GoogleFonts.playfairDisplay : GoogleFonts.inter)(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: appTheme.text,
              ),
            ),
          ],
        ),
        content: Text(
          '• Image requests route through your local sovereign backend proxy.\n'
          '• Zero API keys are stored in the Flutter app bundle.\n'
          '• Hindi and Hinglish prompts are translated and expanded cleanly without transmitting Vault contents.',
          style: TextStyle(color: appTheme.mutedText, fontSize: 13, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Understood',
              style: TextStyle(color: appTheme.primary, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  void _showZoomDialog(BuildContext context, Uint8List imageBytes) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.9),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          alignment: Alignment.center,
          children: [
            InteractiveViewer(
              panEnabled: true,
              minScale: 0.8,
              maxScale: 4.0,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.memory(imageBytes, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 10,
              right: 60,
              child: Container(
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
                child: IconButton(
                  icon: const Icon(Icons.download_rounded, color: Colors.white, size: 26),
                  tooltip: 'Download',
                  onPressed: () => _downloadImage(imageBytes),
                ),
              ),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: Container(
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
                child: IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white, size: 26),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _sendToChat(String prompt) {
    ref.read(chatControllerProvider.notifier).sendMessage(
          'Generated in Image Studio for "$prompt".',
        );
    final appTheme = context.appTheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Sent prompt summary to Chat!', style: TextStyle(color: appTheme.text)),
        behavior: SnackBarBehavior.floating,
        backgroundColor: appTheme.surfaceHigh,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<ImageStudioState>(imageStudioControllerProvider, (prev, next) {
      if (prev?.prompt != next.prompt && _promptController.text != next.prompt) {
        _promptController.text = next.prompt;
      }
      if (prev?.enhancedPromptPreview != next.enhancedPromptPreview &&
          _enhancedController.text != next.enhancedPromptPreview) {
        _enhancedController.text = next.enhancedPromptPreview;
      }
      final seedStr = next.customSeed?.toString() ?? '';
      if (prev?.customSeed != next.customSeed && _seedController.text != seedStr) {
        _seedController.text = seedStr;
      }
      if (prev?.historySearchQuery != next.historySearchQuery &&
          _historySearchController.text != next.historySearchQuery) {
        _historySearchController.text = next.historySearchQuery;
      }
    });

    final appTheme = context.appTheme;
    final isDark = appTheme.isDark;
    final primaryColor = appTheme.primary;
    final onPrimary = ThemeData.estimateBrightnessForColor(primaryColor) == Brightness.dark
        ? Colors.white
        : Colors.black;
    final state = ref.watch(imageStudioControllerProvider);
    final notifier = ref.read(imageStudioControllerProvider.notifier);

    final hasTarget = state.lastGeneratedBytes != null || state.sourceReferenceImageBytes != null;
    final activeBytes = state.lastGeneratedBytes ?? state.sourceReferenceImageBytes;
    final isBusy = state.isGenerating || state.isEditing;

    return Stack(
      children: [
        SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1060),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ─── Studio Top Status Bar ───
                  Row(
                    children: [
                      _buildModeChip(state.detectedIntent, appTheme),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: appTheme.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: appTheme.border),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.bolt_rounded, size: 14, color: primaryColor),
                            const SizedBox(width: 4),
                            Text(
                              'Quota: ${state.quotaRemaining ?? 50}/50 today',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: appTheme.text,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.privacy_tip_outlined, size: 18),
                        color: appTheme.mutedText,
                        tooltip: 'Privacy & Policy',
                        onPressed: _showPrivacyNotice,
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.bug_report_rounded,
                          size: 18,
                          color: state.showDebugPanel ? primaryColor : appTheme.mutedText,
                        ),
                        tooltip: 'Toggle AI Telemetry Overlay',
                        onPressed: notifier.toggleDebugPanel,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // ─── Main Viewport / Canvas ───
                  GlassCard(
                    borderRadius: BorderRadius.circular(20),
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            Text(
                              state.showBeforeAfter
                                  ? 'Before & After Comparison'
                                  : state.showInpaintingEditor
                                      ? 'Inpainting Region Brush'
                                      : state.variantsList.length > 1
                                          ? 'Generated Variants (Select one)'
                                          : hasTarget
                                              ? 'Active Studio Result'
                                              : 'AI Visual Generation & Editing Studio',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: appTheme.text,
                              ),
                            ),
                            if (hasTarget && !state.showInpaintingEditor && !state.showBeforeAfter)
                              Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 4,
                                runSpacing: 4,
                                children: [
                                  TextButton.icon(
                                    icon: Icon(Icons.restart_alt_rounded, size: 15, color: primaryColor),
                                    label: Text('New Canvas', style: TextStyle(color: primaryColor, fontSize: 12)),
                                    onPressed: () {
                                      notifier.resetCanvas();
                                      _promptController.clear();
                                      _enhancedController.clear();
                                    },
                                  ),
                                  TextButton.icon(
                                    icon: Icon(Icons.brush_rounded, size: 15, color: appTheme.mutedText),
                                    label: Text('Inpaint', style: TextStyle(color: appTheme.mutedText, fontSize: 12)),
                                    onPressed: notifier.toggleInpainting,
                                  ),
                                  if (state.originalBeforeBytes != null && state.lastGeneratedBytes != null)
                                    TextButton.icon(
                                      icon: Icon(Icons.compare_rounded, size: 15, color: appTheme.mutedText),
                                      label: Text('Compare', style: TextStyle(color: appTheme.mutedText, fontSize: 12)),
                                      onPressed: notifier.toggleBeforeAfter,
                                    ),
                                  IconButton(
                                    icon: Icon(Icons.fullscreen_rounded, size: 20, color: appTheme.mutedText),
                                    tooltip: 'Fullscreen',
                                    onPressed: () => _showZoomDialog(context, activeBytes!),
                                  ),
                                ],
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // Viewport Body
                        ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 340, maxHeight: 500),
                          child: Container(
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF0F0F15) : appTheme.surfaceHigh,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: appTheme.border),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: _buildViewportContent(state, notifier, appTheme),
                            ),
                          ),
                        ),

                        // Model Attribution Bar (Requirement 7)
                        if (state.lastGeneratedBytes != null &&
                            !isBusy &&
                            !state.showInpaintingEditor) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: primaryColor.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: primaryColor.withValues(alpha: 0.4)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.memory_rounded, size: 14, color: primaryColor),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Model: ${state.activeModel} · ${GenerationProgressCard.formatProvider(state.activeProvider)}',
                                      style: GoogleFonts.inter(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: primaryColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (state.activeSeed > 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: appTheme.surfaceHigh,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: appTheme.border),
                                  ),
                                  child: Text(
                                    'Seed: ${state.activeSeed}',
                                    style: GoogleFonts.jetBrainsMono(
                                      fontSize: 10.5,
                                      color: appTheme.mutedText,
                                    ),
                                  ),
                                ),
                              if (state.latencyMs > 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: appTheme.surfaceHigh,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: appTheme.border),
                                  ),
                                  child: Text(
                                    '${(state.latencyMs / 1000).toStringAsFixed(1)}s',
                                    style: GoogleFonts.inter(
                                      fontSize: 10.5,
                                      color: appTheme.mutedText,
                                    ),
                                  ),
                                ),
                              if (state.cachedResult)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: appTheme.success.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: appTheme.success.withValues(alpha: 0.4)),
                                  ),
                                  child: Text(
                                    'Cached Seed',
                                    style: GoogleFonts.inter(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: appTheme.success,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],

                        // Result Actions Bar (Requirement 4: Download, Copy prompt, Regenerate, Make variation, Edit)
                        if (hasTarget && !isBusy && !state.showInpaintingEditor && !state.showBeforeAfter) ...[
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              ElevatedButton.icon(
                                icon: const Icon(Icons.download_rounded, size: 16),
                                label: const Text('Download'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: primaryColor,
                                  foregroundColor: onPrimary,
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () => _downloadImage(activeBytes!, format: 'png'),
                              ),
                              OutlinedButton.icon(
                                icon: const Icon(Icons.copy_rounded, size: 16),
                                label: const Text('Copy prompt'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: appTheme.text,
                                  side: BorderSide(color: appTheme.border),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () => _copyPrompt(state),
                              ),
                              OutlinedButton.icon(
                                icon: const Icon(Icons.refresh_rounded, size: 16),
                                label: const Text('Regenerate'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: primaryColor,
                                  side: BorderSide(color: primaryColor.withValues(alpha: 0.7)),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () {
                                  _syncPromptInputsToNotifier();
                                  notifier.regenerate();
                                },
                              ),
                              OutlinedButton.icon(
                                icon: const Icon(Icons.auto_awesome_motion_rounded, size: 16),
                                label: const Text('Make variation'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: appTheme.text,
                                  side: BorderSide(color: appTheme.border),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () {
                                  _syncPromptInputsToNotifier();
                                  notifier.makeVariation();
                                },
                              ),
                              OutlinedButton.icon(
                                icon: const Icon(Icons.edit_rounded, size: 16),
                                label: const Text('Edit'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: primaryColor,
                                  side: BorderSide(color: primaryColor),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () {
                                  notifier.startEditingCurrentImage();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Edit mode active! Type your edit instruction below.',
                                        style: TextStyle(color: appTheme.text),
                                      ),
                                      behavior: SnackBarBehavior.floating,
                                      backgroundColor: appTheme.surfaceHigh,
                                    ),
                                  );
                                },
                              ),
                              IconButton(
                                tooltip: 'Creative Filters & Crop',
                                icon: Icon(Icons.tune_rounded, size: 19, color: appTheme.mutedText),
                                onPressed: () => notifier.transferToEditor(activeBytes!),
                              ),
                              IconButton(
                                tooltip: 'Clear & Enhance',
                                icon: Icon(Icons.auto_fix_normal_rounded, size: 19, color: appTheme.mutedText),
                                onPressed: () => notifier.transferToEnhancer(activeBytes!),
                              ),
                              IconButton(
                                tooltip: 'Send to Chat',
                                icon: Icon(Icons.chat_bubble_outline_rounded, size: 19, color: appTheme.mutedText),
                                onPressed: () => _sendToChat(state.prompt),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),

                  // ─── Collapsible Final Prompt Card ───
                  if (state.finalPrompt.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    GlassCard(
                      borderRadius: BorderRadius.circular(12),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InkWell(
                            onTap: () => setState(() => _isFinalPromptExpanded = !_isFinalPromptExpanded),
                            child: Row(
                              children: [
                                Icon(Icons.auto_awesome_rounded, size: 15, color: primaryColor),
                                const SizedBox(width: 8),
                                Text(
                                  'Used Prompt Details',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: primaryColor,
                                  ),
                                ),
                                const Spacer(),
                                Icon(
                                  _isFinalPromptExpanded
                                      ? Icons.expand_less_rounded
                                      : Icons.expand_more_rounded,
                                  size: 18,
                                  color: appTheme.mutedText,
                                ),
                              ],
                            ),
                          ),
                          if (_isFinalPromptExpanded) ...[
                            Divider(color: appTheme.border, height: 16),
                            Text(
                              state.finalPrompt,
                              style: TextStyle(fontSize: 12, color: appTheme.text, height: 1.4),
                            ),
                            if (state.negativePrompt.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Negative: ${state.negativePrompt}',
                                style: TextStyle(fontSize: 11, color: appTheme.mutedText),
                              ),
                            ],
                          ],
                        ],
                      ),
                    ),
                  ],

                  // ─── Edit History Accordion ───
                  if (state.editSteps.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    GlassCard(
                      borderRadius: BorderRadius.circular(12),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InkWell(
                            onTap: () => setState(() => _isEditHistoryExpanded = !_isEditHistoryExpanded),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.history_rounded,
                                  size: 16,
                                  color: isDark ? Colors.cyanAccent : primaryColor,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Edit History Steps (${state.editSteps.length})',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: isDark ? Colors.cyanAccent : primaryColor,
                                  ),
                                ),
                                const Spacer(),
                                Icon(
                                  _isEditHistoryExpanded
                                      ? Icons.expand_less_rounded
                                      : Icons.expand_more_rounded,
                                  size: 18,
                                  color: appTheme.mutedText,
                                ),
                              ],
                            ),
                          ),
                          if (_isEditHistoryExpanded) ...[
                            Divider(color: appTheme.border, height: 16),
                            Column(
                              children: state.editSteps.asMap().entries.map((entry) {
                                final idx = entry.key + 1;
                                final step = entry.value;
                                return Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 4),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(6),
                                        decoration: BoxDecoration(
                                          color: appTheme.surfaceHigh,
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          '#$idx',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: appTheme.text,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          step.instruction,
                                          style: TextStyle(fontSize: 12, color: appTheme.text),
                                        ),
                                      ),
                                      Text(
                                        '${step.model} · ${step.latencyMs}ms',
                                        style: TextStyle(fontSize: 10, color: appTheme.mutedText),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 16),

                  // ─── Prompt Composer Card (Enhance Preview, Style Chips, Aspect, Seed, Errors) ───
                  PromptComposerCard(
                    promptController: _promptController,
                    enhancedController: _enhancedController,
                    seedController: _seedController,
                    state: state,
                    notifier: notifier,
                    hasTarget: hasTarget,
                    onPickImage: _pickImageForEdit,
                    onSubmit: _submit,
                    onGenerateNew: _generateNew,
                    onApplyEdit: _applyEdit,
                    onEnhancePreview: _enhancePreview,
                  ),

                  // ─── Popular Prompt Ideas ───
                  const SizedBox(height: 14),
                  Text(
                    'Quick Ideas (Tap to fill):',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: primaryColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: ImageGeneratorService.samplePrompts.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, idx) {
                        final sample = ImageGeneratorService.samplePrompts[idx];
                        return ActionChip(
                          label: Text(
                            sample,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(fontSize: 11.5, color: appTheme.text),
                          ),
                          backgroundColor: appTheme.surface,
                          side: BorderSide(color: appTheme.border),
                          onPressed: () {
                            _promptController.text = sample;
                            notifier.setPrompt(sample);
                            notifier.clearEnhancedPreview();
                          },
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 16),

                  // ─── Searchable Local History Gallery (Requirements 5 & 7) ───
                  HistoryGallerySection(
                    allItems: state.history,
                    filteredItems: state.filteredHistory,
                    searchController: _historySearchController,
                    onSearchChanged: notifier.setHistorySearchQuery,
                    onSelectItem: notifier.selectHistoryItem,
                    onDeleteItem: notifier.deleteHistoryItem,
                    onClearAll: notifier.clearHistory,
                  ),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),

        if (state.showDebugPanel)
          DebugPanelOverlay(
            provider: state.activeProvider,
            model: state.activeModel,
            seed: state.activeSeed,
            latencyMs: state.latencyMs,
            originalPrompt: state.prompt,
            finalPrompt: state.finalPrompt.isNotEmpty ? state.finalPrompt : state.prompt,
            negativePrompt: state.negativePrompt,
            isMock: state.isMock,
            onClose: notifier.toggleDebugPanel,
          ),
      ],
    );
  }

  Widget _buildModeChip(String intent, AppThemeExtension appTheme) {
    final isDark = appTheme.isDark;
    Color border;
    IconData icon;
    String label;

    switch (intent) {
      case 'EDIT_UPLOADED':
        border = isDark ? Colors.cyanAccent : const Color(0xFF0284C7);
        icon = Icons.drive_file_rename_outline_rounded;
        label = 'EDIT MODE';
        break;
      case 'CONTINUE_EDIT':
        border = isDark ? const Color(0xFF00E676) : const Color(0xFF059669);
        icon = Icons.auto_fix_normal_rounded;
        label = 'REFINE IMAGE';
        break;
      default:
        border = appTheme.primary;
        icon = Icons.auto_awesome_rounded;
        label = 'GENERATE NEW';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: border.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border.withValues(alpha: 0.45), width: 0.9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: border),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: border,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildViewportContent(
    ImageStudioState state,
    ImageStudioNotifier notifier,
    AppThemeExtension appTheme,
  ) {
    final isDark = appTheme.isDark;
    final primaryColor = appTheme.primary;
    final onPrimary = ThemeData.estimateBrightnessForColor(primaryColor) == Brightness.dark
        ? Colors.white
        : Colors.black;

    if (state.isGenerating || state.isEditing) {
      return GenerationProgressCard(
        stage: state.generationStage,
        providerName: state.progressProvider,
        modelName: state.progressModel,
        isEditing: state.isEditing,
      );
    }

    if (state.showBeforeAfter && state.originalBeforeBytes != null && state.lastGeneratedBytes != null) {
      return BeforeAfterSlider(
        beforeBytes: state.originalBeforeBytes!,
        afterBytes: state.lastGeneratedBytes!,
        onClose: notifier.toggleBeforeAfter,
      );
    }

    if (state.showInpaintingEditor &&
        (state.lastGeneratedBytes != null || state.sourceReferenceImageBytes != null)) {
      final img = state.lastGeneratedBytes ?? state.sourceReferenceImageBytes!;
      return InpaintingMaskEditor(
        imageBytes: img,
        onMaskExported: (mask) {
          notifier.setInpaintingMask(mask);
          notifier.toggleInpainting();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Mask saved! Now type instruction and hit Apply AI Edit.')),
          );
        },
        onCancel: notifier.toggleInpainting,
      );
    }

    if (state.variantsList.length > 1) {
      return GridView.builder(
        padding: const EdgeInsets.all(8),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
        ),
        itemCount: state.variantsList.length,
        itemBuilder: (context, idx) {
          final isSelected = state.selectedVariantIndex == idx;
          final bytes = state.variantsList[idx];
          return GestureDetector(
            onTap: () => notifier.selectVariant(idx),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected ? primaryColor : appTheme.border,
                  width: isSelected ? 3 : 1,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.memory(bytes, fit: BoxFit.cover),
                    if (isSelected)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(color: primaryColor, shape: BoxShape.circle),
                          child: Icon(Icons.check_rounded, size: 14, color: onPrimary),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    }

    final displayBytes = state.lastGeneratedBytes ?? state.sourceReferenceImageBytes;
    if (displayBytes != null) {
      return Image.memory(displayBytes, fit: BoxFit.contain);
    }

    if (state.structuredError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: FriendlyErrorCard(
              error: state.structuredError!,
              onRetry: notifier.retryLastAction,
            ),
          ),
        ),
      );
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: primaryColor.withValues(alpha: 0.10),
                shape: BoxShape.circle,
                border: Border.all(color: primaryColor.withValues(alpha: 0.24)),
              ),
              child: Icon(Icons.auto_awesome_rounded, size: 32, color: primaryColor),
            ),
            const SizedBox(height: 16),
            Text(
              'Your Creative AI Studio is Ready',
              style: (isDark ? GoogleFonts.playfairDisplay : GoogleFonts.inter)(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: appTheme.text,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Describe a scene in English, Hindi, or Hinglish, preview with Enhance, or upload an image to edit.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: appTheme.mutedText, height: 1.4),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              icon: const Icon(Icons.upload_file_rounded, size: 18),
              label: const Text('Upload Image to Edit'),
              style: OutlinedButton.styleFrom(
                foregroundColor: primaryColor,
                side: BorderSide(color: primaryColor.withValues(alpha: 0.7)),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: _pickImageForEdit,
            ),
          ],
        ),
      ),
    );
  }
}
