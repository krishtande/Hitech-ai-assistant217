import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/capture/models/captured_item.dart';
import 'package:hitech/features/capture/services/capture_service.dart';
import 'package:hitech/features/chat/state/chat_controller.dart';
import 'package:hitech/features/memory/models/memory_item.dart';
import 'package:hitech/features/memory/state/memory_controller.dart';
import 'package:hitech/shared/widgets/ghost_button.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/gold_button.dart';

/// Luxury floating modal for universal capture from clipboard or executive scratchpad
class QuickCaptureDialog extends ConsumerStatefulWidget {
  final String? initialText;
  final CaptureSource initialSource;
  final void Function(String prompt)? onAnalyze;

  const QuickCaptureDialog({
    super.key,
    this.initialText,
    this.initialSource = CaptureSource.clipboard,
    this.onAnalyze,
  });

  static Future<void> show(
    BuildContext context, {
    String? initialText,
    CaptureSource initialSource = CaptureSource.clipboard,
    void Function(String prompt)? onAnalyze,
  }) {
    return showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (_) => QuickCaptureDialog(
        initialText: initialText,
        initialSource: initialSource,
        onAnalyze: onAnalyze,
      ),
    );
  }

  @override
  ConsumerState<QuickCaptureDialog> createState() => _QuickCaptureDialogState();
}

class _QuickCaptureDialogState extends ConsumerState<QuickCaptureDialog> {
  late final TextEditingController _textCtrl;
  late CaptureSource _source;
  String? _clipboardPreview;
  List<CapturedItem> _recentCaptures = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _textCtrl = TextEditingController(text: widget.initialText ?? '');
    _source = widget.initialSource;
    _checkClipboard();
    _loadRecents();
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  Future<void> _checkClipboard() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text?.trim();
      if (text != null && text.isNotEmpty && text != _textCtrl.text) {
        if (mounted) {
          setState(() => _clipboardPreview = text);
        }
      }
    } catch (_) {}
  }

  Future<void> _loadRecents() async {
    final list = await ref.read(captureServiceProvider).getRecentCaptures();
    if (mounted) {
      setState(() => _recentCaptures = list);
    }
  }

  void _pasteFromClipboard() {
    if (_clipboardPreview != null) {
      setState(() {
        _textCtrl.text = _clipboardPreview!;
        _source = CaptureSource.clipboard;
      });
    }
  }

  void _sendToChat(String instruction) async {
    final clean = _textCtrl.text.trim();
    if (clean.isEmpty) return;

    setState(() => _isLoading = true);
    final item = await ref.read(captureServiceProvider).createManualCapture(clean, source: _source);

    final prompt = item.toAugmentedPrompt(instruction: instruction);
    if (!mounted) return;

    Navigator.of(context).pop();
    if (widget.onAnalyze != null) {
      widget.onAnalyze!(prompt);
    } else {
      ref.read(chatControllerProvider.notifier).sendMessage(prompt);
      context.go('/chat');
    }
  }

  void _saveToMemory() async {
    final clean = _textCtrl.text.trim();
    if (clean.isEmpty) return;

    setState(() => _isLoading = true);
    await ref.read(captureServiceProvider).createManualCapture(clean, source: _source);

    await ref.read(memoryControllerProvider.notifier).addMemory(
          text: clean,
          category: MemoryCategory.fact,
        );

    if (!mounted) return;
    Navigator.of(context).pop();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.memory_rounded, color: AppColors.champagneGold, size: 18),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                'Captured text saved to Sovereign Memory',
                style: GoogleFonts.inter(fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;
    final subtextColor = isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 720),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: GlassCard(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10.0),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: goldColor.withValues(alpha: 0.15),
                        border: Border.all(color: goldColor.withValues(alpha: 0.4)),
                      ),
                      child: Icon(Icons.auto_awesome_rounded, color: goldColor, size: 22.0),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Universal Executive Capture',
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 20.0,
                              fontWeight: FontWeight.w700,
                              color: textColor,
                            ),
                          ),
                          Text(
                            'Instant intake from system clipboard, share sheets, and quick scratchpad',
                            style: GoogleFonts.inter(fontSize: 12.0, color: subtextColor),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 20.0),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // Clipboard Quick Paste Chip
                if (_clipboardPreview != null && _clipboardPreview != _textCtrl.text)
                  InkWell(
                    onTap: _pasteFromClipboard,
                    borderRadius: AppRadius.mdBorderRadius,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
                      decoration: BoxDecoration(
                        color: goldColor.withValues(alpha: 0.1),
                        borderRadius: AppRadius.mdBorderRadius,
                        border: Border.all(color: goldColor.withValues(alpha: 0.35)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.content_paste_rounded, size: 16.0, color: goldColor),
                          const SizedBox(width: 8.0),
                          Expanded(
                            child: Text(
                              'Paste from Clipboard: "${_clipboardPreview!.replaceAll("\n", " ").trim()}"',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 12.0,
                                fontWeight: FontWeight.w600,
                                color: goldColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6.0),
                          Icon(Icons.arrow_forward_ios_rounded, size: 12.0, color: goldColor),
                        ],
                      ),
                    ),
                  ),

                const SizedBox(height: AppSpacing.md),

                // Capture Input Text Area
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: (isDark ? AppColors.onyxBackground : AppColors.pearlBackground).withValues(alpha: 0.6),
                      borderRadius: AppRadius.mdBorderRadius,
                      border: Border.all(
                        color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                      ),
                    ),
                    child: TextField(
                      controller: _textCtrl,
                      maxLines: null,
                      expands: true,
                      style: GoogleFonts.inter(fontSize: 13.5, color: textColor, height: 1.5),
                      decoration: InputDecoration(
                        hintText: 'Paste or type notes, meeting takeaways, term sheet terms, or strategic ideas…',
                        hintStyle: GoogleFonts.inter(fontSize: 13.0, color: subtextColor),
                        contentPadding: const EdgeInsets.all(AppSpacing.md),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: AppSpacing.sm),

                // Recent Clips Carousel (if any)
                if (_recentCaptures.isNotEmpty) ...[
                  SizedBox(
                    height: 32.0,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _recentCaptures.take(5).length,
                      separatorBuilder: (_, __) => const SizedBox(width: 6.0),
                      itemBuilder: (context, idx) {
                        final cap = _recentCaptures[idx];
                        return ActionChip(
                          avatar: Text(cap.source.icon, style: const TextStyle(fontSize: 12)),
                          label: Text(
                            cap.text.replaceAll('\n', ' ').trim(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(fontSize: 11.0, color: textColor),
                          ),
                          backgroundColor: Colors.transparent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(
                              color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                            ),
                          ),
                          onPressed: () {
                            setState(() {
                              _textCtrl.text = cap.text;
                              _source = cap.source;
                            });
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],

                // Action Bar
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (_isLoading) ...[
                      const SizedBox(
                        width: 16.0,
                        height: 16.0,
                        child: CircularProgressIndicator(strokeWidth: 2.0, color: AppColors.champagneGold),
                      ),
                      const SizedBox(width: AppSpacing.md),
                    ],
                    GhostButton(
                      text: 'Save to Memory',
                      icon: Icons.memory_rounded,
                      onPressed: _isLoading ? null : _saveToMemory,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    GhostButton(
                      text: 'Extract Actions',
                      icon: Icons.task_alt_rounded,
                      onPressed: _isLoading
                          ? null
                          : () => _sendToChat(
                                'Extract all executive action items, deadlines, owners, and strategic decisions from this captured text in a clean markdown table.',
                              ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    GoldButton(
                      text: 'Analyze in Chat',
                      icon: Icons.chat_bubble_outline_rounded,
                      onPressed: _isLoading
                          ? null
                          : () => _sendToChat(
                                'Please provide an executive assessment of this captured text, highlighting core risks, strategic implications, and next steps.',
                              ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
