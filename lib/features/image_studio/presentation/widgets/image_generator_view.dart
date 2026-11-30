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
import 'package:hitech/features/image_studio/presentation/widgets/inpainting_mask_editor.dart';
import 'package:hitech/features/image_studio/services/image_generator_service.dart';
import 'package:hitech/features/image_studio/state/image_studio_controller.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/gold_button.dart';

class ImageGeneratorView extends ConsumerStatefulWidget {
  const ImageGeneratorView({super.key});

  @override
  ConsumerState<ImageGeneratorView> createState() => _ImageGeneratorViewState();
}

class _ImageGeneratorViewState extends ConsumerState<ImageGeneratorView> {
  final TextEditingController _promptController = TextEditingController();
  bool _isFinalPromptExpanded = false;
  bool _isEditHistoryExpanded = false;

  @override
  void initState() {
    super.initState();
    final currentPrompt = ref.read(imageStudioControllerProvider).prompt;
    if (currentPrompt.isNotEmpty) {
      _promptController.text = currentPrompt;
    }
  }

  @override
  void dispose() {
    _promptController.dispose();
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
                'Image uploaded! Type instructions below (e.g. "make background sunny beach" or "chehre pe smile lao").',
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

  void _submit() {
    final text = _promptController.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a description or instruction!'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    ref.read(imageStudioControllerProvider.notifier).setPrompt(text);
    ref.read(imageStudioControllerProvider.notifier).submitAction();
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
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '• All requests are processed via your local sovereign backend proxy (port 8000).\n'
              '• Zero API keys are stored in the Flutter application bundle.\n'
              '• Prompts in English, Hindi, and Hinglish are faithfully enhanced without altering specific subjects or names.\n'
              '• Sovereign Vault documents and encrypted keys are strictly isolated and never transmitted to image providers.',
              style: TextStyle(color: appTheme.mutedText, fontSize: 13, height: 1.5),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: appTheme.surfaceHigh,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: appTheme.border),
              ),
              child: Text(
                'Free Tier Notice: Providers have daily limits (50/day). If limits are reached, the system will seamlessly failover down your configured fallback chain or simulate via Mock mode.',
                style: TextStyle(color: appTheme.primary, fontSize: 11.5),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Understood', style: TextStyle(color: appTheme.primary, fontWeight: FontWeight.bold)),
          ),
        ],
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
                    'Image saved successfully! ($savedPath)',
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
                  tooltip: 'Download High-Res',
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

  void _sendToChat(String prompt, Uint8List bytes) {
    ref.read(chatControllerProvider.notifier).sendMessage(
      'Here is the generated image from Image Studio for "$prompt":\n\n'
      '*(High-resolution visual generated via sovereign backend proxy)*',
    );
    final appTheme = context.appTheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Sent to Sovereign Chat!', style: TextStyle(color: appTheme.text)),
        behavior: SnackBarBehavior.floating,
        backgroundColor: appTheme.surfaceHigh,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
                      // Active Mode Chip
                      _buildModeChip(state.detectedIntent, appTheme),
                      const SizedBox(width: 8),

                      // Quota indicator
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
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: appTheme.text),
                            ),
                          ],
                        ),
                      ),

                      const Spacer(),

                      // Privacy Info button
                      IconButton(
                        icon: const Icon(Icons.privacy_tip_outlined, size: 18),
                        color: appTheme.mutedText,
                        tooltip: 'Privacy & Policy',
                        onPressed: _showPrivacyNotice,
                      ),

                      // Debug Telemetry Toggle
                      IconButton(
                        icon: Icon(
                          Icons.bug_report_rounded,
                          size: 18,
                          color: state.showDebugPanel ? primaryColor : appTheme.mutedText,
                        ),
                        tooltip: 'Toggle AI Telemetry Overlay',
                        onPressed: () => notifier.toggleDebugPanel(),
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
                        // Viewport Header with Action Buttons
                        Row(
                          children: [
                            Text(
                              state.showBeforeAfter
                                  ? 'Before & After Comparison'
                                  : state.showInpaintingEditor
                                      ? 'Inpainting Region Brush'
                                      : state.variantsList.length > 1
                                          ? 'Generated Variants (Select one)'
                                          : hasTarget
                                              ? 'Active Studio Canvas'
                                              : 'AI Visual Generation & Editing Studio',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: appTheme.text,
                              ),
                            ),
                            const Spacer(),

                            if (hasTarget && !state.showInpaintingEditor && !state.showBeforeAfter) ...[
                              // New Canvas / Clear
                              TextButton.icon(
                                icon: Icon(Icons.restart_alt_rounded, size: 15, color: primaryColor),
                                label: Text('New Canvas', style: TextStyle(color: primaryColor, fontSize: 12)),
                                onPressed: () {
                                  notifier.resetCanvas();
                                  _promptController.clear();
                                },
                              ),

                              // Describe with AI Vision
                              TextButton.icon(
                                icon: Icon(Icons.remove_red_eye_rounded, size: 15, color: appTheme.mutedText),
                                label: Text('Describe', style: TextStyle(color: appTheme.mutedText, fontSize: 12)),
                                onPressed: () async {
                                  await notifier.describeActiveImage();
                                  _promptController.text = ref.read(imageStudioControllerProvider).prompt;
                                },
                              ),

                              // Inpainting Brush
                              TextButton.icon(
                                icon: Icon(Icons.brush_rounded, size: 15, color: appTheme.mutedText),
                                label: Text('Inpaint', style: TextStyle(color: appTheme.mutedText, fontSize: 12)),
                                onPressed: () => notifier.toggleInpainting(),
                              ),

                              // Compare Before/After
                              if (state.originalBeforeBytes != null && state.lastGeneratedBytes != null)
                                TextButton.icon(
                                  icon: Icon(Icons.compare_rounded, size: 15, color: appTheme.mutedText),
                                  label: Text('Compare', style: TextStyle(color: appTheme.mutedText, fontSize: 12)),
                                  onPressed: () => notifier.toggleBeforeAfter(),
                                ),

                              // Fullscreen Zoom
                              IconButton(
                                icon: Icon(Icons.fullscreen_rounded, size: 20, color: appTheme.mutedText),
                                tooltip: 'Fullscreen',
                                onPressed: () => _showZoomDialog(context, activeBytes!),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 10),

                        // Viewport Body
                        ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 360, maxHeight: 520),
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

                        // Visible Mock Watermark Banner (Displayed if provider is mock)
                        if (state.isMock && hasTarget) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF262010) : const Color(0xFFFFFBEB),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isDark
                                    ? const Color(0xFFFFC107).withValues(alpha: 0.6)
                                    : const Color(0xFFFDE68A),
                                width: 1.0,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.info_outline_rounded,
                                  color: isDark ? const Color(0xFFFFD54F) : const Color(0xFFD97706),
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Simulation Mode active. Set GEMINI_API_KEY in backend/.env for multimodal editing, or click "Generate New Image" for live AI generation.',
                                    style: TextStyle(
                                      color: isDark ? const Color(0xFFFFECB3) : const Color(0xFF92400E),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () {
                                    notifier.resetCanvas();
                                    _promptController.clear();
                                  },
                                  child: Text(
                                    'Reset Canvas',
                                    style: TextStyle(
                                      color: isDark ? const Color(0xFFFFD54F) : const Color(0xFFD97706),
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        // Quick Export / Action Toolbar
                        if (hasTarget && !state.showInpaintingEditor && !state.showBeforeAfter) ...[
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              ElevatedButton.icon(
                                icon: const Icon(Icons.download_rounded, size: 16),
                                label: const Text('Download PNG'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: primaryColor,
                                  foregroundColor: onPrimary,
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () => _downloadImage(activeBytes!, format: 'png'),
                              ),
                              OutlinedButton.icon(
                                icon: const Icon(Icons.file_download_outlined, size: 16),
                                label: const Text('JPG Format'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: primaryColor,
                                  side: BorderSide(color: primaryColor),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () => _downloadImage(activeBytes!, format: 'jpg'),
                              ),
                              ElevatedButton.icon(
                                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
                                label: const Text('Send to Chat'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: appTheme.surfaceHigh,
                                  foregroundColor: appTheme.text,
                                  side: BorderSide(color: appTheme.border),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () => _sendToChat(state.prompt, activeBytes!),
                              ),
                              ElevatedButton.icon(
                                icon: const Icon(Icons.auto_fix_high_rounded, size: 16),
                                label: const Text('Clear & Enhance'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: appTheme.surfaceHigh,
                                  foregroundColor: primaryColor,
                                  side: BorderSide(color: primaryColor.withValues(alpha: 0.6), width: 0.9),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () => notifier.transferToEnhancer(activeBytes!),
                              ),
                              ElevatedButton.icon(
                                icon: const Icon(Icons.tune_rounded, size: 16),
                                label: const Text('Creative Canvas'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: appTheme.surfaceHigh,
                                  foregroundColor: appTheme.text,
                                  side: BorderSide(color: appTheme.border),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () => notifier.transferToEditor(activeBytes!),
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
                                  'Magic Prompt Expansion & Translation Details',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: primaryColor),
                                ),
                                const Spacer(),
                                Icon(
                                  _isFinalPromptExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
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

                  // ─── Edit History Conversation Accordion ───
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
                                Icon(Icons.history_rounded, size: 16, color: isDark ? Colors.cyanAccent : primaryColor),
                                const SizedBox(width: 8),
                                Text(
                                  'Edit History Steps (${state.editSteps.length} modifications)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: isDark ? Colors.cyanAccent : primaryColor,
                                  ),
                                ),
                                const Spacer(),
                                Icon(
                                  _isEditHistoryExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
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
                                        child: Text('#$idx', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: appTheme.text)),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          step.instruction,
                                          style: TextStyle(fontSize: 12, color: appTheme.text),
                                        ),
                                      ),
                                      Text(
                                        '${step.latencyMs}ms',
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

                  // ─── Unified Prompt & Edit Input Bar ───
                  GlassCard(
                    borderRadius: BorderRadius.circular(18),
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // If source image attached, show mini chip preview
                        if (state.sourceReferenceImageBytes != null)
                          Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF181C26) : appTheme.surfaceHigh,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: (isDark ? Colors.cyanAccent : primaryColor).withValues(alpha: 0.4),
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
                                        'Target Image Loaded',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                          color: isDark ? Colors.cyanAccent : primaryColor,
                                        ),
                                      ),
                                      Text(
                                        'Type instructions below in English or Hinglish to edit this image.',
                                        style: TextStyle(fontSize: 11, color: appTheme.mutedText),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: Icon(Icons.close_rounded, size: 18, color: appTheme.mutedText),
                                  onPressed: () => notifier.clearSourceImage(),
                                  tooltip: 'Remove attached image',
                                ),
                              ],
                            ),
                          ),

                        // Text Input
                        TextField(
                          controller: _promptController,
                          maxLines: 3,
                          minLines: 2,
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            color: appTheme.text,
                          ),
                          decoration: InputDecoration(
                            hintText: state.sourceReferenceImageBytes != null
                                ? 'Describe edits (e.g. "make background sunny beach", "chehre pe smile lao", "change car color to red")...'
                                : 'Describe image in English or Hindi/Hinglish (e.g. "Royal Enfield motorcycle on mountain highway" or "give me a mumbai city photo")...',
                            hintStyle: GoogleFonts.inter(
                              fontSize: 13,
                              color: appTheme.mutedText,
                            ),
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
                        const SizedBox(height: 10),

                        // Controls Row: Attach Image, Magic Prompt Switch, Style, Aspect, Variants
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            // Attach Image Button
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: appTheme.text,
                                side: BorderSide(color: appTheme.border),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              onPressed: _pickImageForEdit,
                              icon: const Icon(Icons.add_photo_alternate_outlined, size: 16),
                              label: const Text('Upload Image to Edit', style: TextStyle(fontSize: 11)),
                            ),

                            // Magic Prompt Switch
                            FilterChip(
                              label: Text(
                                '✨ Magic Prompt',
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

                            // Style Dropdown
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              decoration: BoxDecoration(
                                color: appTheme.surfaceHigh,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: appTheme.border),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<AiImageStyle>(
                                  value: state.selectedStyle,
                                  dropdownColor: appTheme.surface,
                                  iconEnabledColor: appTheme.mutedText,
                                  style: TextStyle(fontSize: 11, color: appTheme.text, fontWeight: FontWeight.w500),
                                  items: AiImageStyle.values.map((s) {
                                    return DropdownMenuItem(value: s, child: Text(s.label));
                                  }).toList(),
                                  onChanged: (s) {
                                    if (s != null) notifier.setStyle(s);
                                  },
                                ),
                              ),
                            ),

                            // Aspect Ratio Dropdown
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              decoration: BoxDecoration(
                                color: appTheme.surfaceHigh,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: appTheme.border),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<AiAspectRatio>(
                                  value: state.selectedAspectRatio,
                                  dropdownColor: appTheme.surface,
                                  iconEnabledColor: appTheme.mutedText,
                                  style: TextStyle(fontSize: 11, color: appTheme.text, fontWeight: FontWeight.w500),
                                  items: AiAspectRatio.values.map((r) {
                                    return DropdownMenuItem(value: r, child: Text(r.label));
                                  }).toList(),
                                  onChanged: (r) {
                                    if (r != null) notifier.setAspectRatio(r);
                                  },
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
                                    DropdownMenuItem(value: 1, child: Text('1 Variant')),
                                    DropdownMenuItem(value: 4, child: Text('4 Variants Grid')),
                                  ],
                                  onChanged: (v) {
                                    if (v != null) notifier.setVariants(v);
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Action Submit Button
                        if (hasTarget && !state.isGenerating && !state.isEditing) ...[
                          Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: GoldButton(
                                  text: 'Generate New Image',
                                  icon: Icons.auto_awesome_rounded,
                                  onPressed: () {
                                    final text = _promptController.text.trim();
                                    if (text.isEmpty) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(content: Text('Please enter a description!'), behavior: SnackBarBehavior.floating),
                                      );
                                      return;
                                    }
                                    ref.read(imageStudioControllerProvider.notifier).setPrompt(text);
                                    ref.read(imageStudioControllerProvider.notifier).generateImage();
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 2,
                                child: OutlinedButton.icon(
                                  icon: Icon(Icons.auto_fix_high_rounded, size: 16, color: primaryColor),
                                  label: Text('Apply AI Edit', style: TextStyle(color: primaryColor, fontSize: 12, fontWeight: FontWeight.w600)),
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(color: primaryColor),
                                    padding: const EdgeInsets.symmetric(vertical: 14),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                  onPressed: () {
                                    final text = _promptController.text.trim();
                                    if (text.isEmpty) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(content: Text('Please enter what to edit!'), behavior: SnackBarBehavior.floating),
                                      );
                                      return;
                                    }
                                    ref.read(imageStudioControllerProvider.notifier).setPrompt(text);
                                    ref.read(imageStudioControllerProvider.notifier).editCurrentImage();
                                  },
                                ),
                              ),
                            ],
                          ),
                        ] else ...[
                          GoldButton(
                            text: state.isGenerating
                                ? 'Synthesizing Generative Image...'
                                : state.isEditing
                                    ? 'Applying Multimodal AI Edit...'
                                    : 'Generate Image',
                            icon: state.isGenerating || state.isEditing
                                ? Icons.hourglass_top_rounded
                                : Icons.auto_awesome_rounded,
                            isLoading: state.isGenerating || state.isEditing,
                            onPressed: (state.isGenerating || state.isEditing) ? null : _submit,
                          ),
                        ],

                        if (state.generationError != null) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: appTheme.error.withValues(alpha: isDark ? 0.22 : 0.08),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: appTheme.error, width: 0.9),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.error_outline_rounded, color: appTheme.error, size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    state.generationError!,
                                    style: TextStyle(color: appTheme.error, fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  // Prompt Ideas Carousel
                  const SizedBox(height: 14),
                  Text(
                    '✨ Popular Ideas (Click to try):',
                    style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: primaryColor),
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
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),

        // Debug Overlay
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
            onClose: () => notifier.toggleDebugPanel(),
          ),
      ],
    );
  }

  Widget _buildModeChip(String intent, AppThemeExtension appTheme) {
    final isDark = appTheme.isDark;
    Color bg;
    Color border;
    IconData icon;
    String label;

    switch (intent) {
      case 'EDIT_UPLOADED':
        border = isDark ? Colors.cyanAccent : const Color(0xFF0284C7);
        bg = border.withValues(alpha: 0.12);
        icon = Icons.drive_file_rename_outline_rounded;
        label = 'EDIT UPLOADED IMAGE';
        break;
      case 'CONTINUE_EDIT':
        border = isDark ? const Color(0xFF00E676) : const Color(0xFF059669);
        bg = border.withValues(alpha: 0.12);
        icon = Icons.auto_fix_normal_rounded;
        label = 'REFINE CURRENT IMAGE';
        break;
      default:
        border = appTheme.primary;
        bg = border.withValues(alpha: 0.12);
        icon = Icons.auto_awesome_rounded;
        label = 'GENERATE NEW';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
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
            style: TextStyle(color: border, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.8),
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
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 44,
              height: 44,
              child: CircularProgressIndicator(color: primaryColor, strokeWidth: 3),
            ),
            const SizedBox(height: 16),
            Text(
              state.isEditing ? 'Multimodal AI is modifying your visual...' : 'Synthesizing High-Resolution AI Image...',
              style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: appTheme.text),
            ),
            const SizedBox(height: 6),
            Text(
              'Running via sovereign backend proxy • Zero API keys in client',
              style: TextStyle(fontSize: 11, color: appTheme.mutedText),
            ),
          ],
        ),
      );
    }

    // 1. Before/After Split Mode
    if (state.showBeforeAfter && state.originalBeforeBytes != null && state.lastGeneratedBytes != null) {
      return BeforeAfterSlider(
        beforeBytes: state.originalBeforeBytes!,
        afterBytes: state.lastGeneratedBytes!,
        onClose: () => notifier.toggleBeforeAfter(),
      );
    }

    // 2. Inpainting Mode
    if (state.showInpaintingEditor && (state.lastGeneratedBytes != null || state.sourceReferenceImageBytes != null)) {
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
        onCancel: () => notifier.toggleInpainting(),
      );
    }

    // 3. Multi-variant Grid (2x2)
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

    // 4. Single Image Display
    final displayBytes = state.lastGeneratedBytes ?? state.sourceReferenceImageBytes;
    if (displayBytes != null) {
      return Image.memory(displayBytes, fit: BoxFit.contain);
    }

    // 5. Empty State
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
              'Enter any prompt to generate a new image, or upload an existing photo to edit it automatically.',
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
