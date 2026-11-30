import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/screen_help/models/redaction_rect.dart';
import 'package:hitech/features/screen_help/models/screen_capture_payload.dart';
import 'package:hitech/features/screen_help/presentation/widgets/screen_redaction_canvas.dart';
import 'package:hitech/features/screen_help/services/screen_vision_service.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/gold_button.dart';
import 'package:hitech/shared/widgets/ghost_button.dart';

class ScreenRedactionDialog extends StatefulWidget {
  final ScreenCapturePayload initialPayload;
  final Function(ScreenCapturePayload finalizedPayload) onConfirm;

  const ScreenRedactionDialog({
    super.key,
    required this.initialPayload,
    required this.onConfirm,
  });

  static Future<void> show({
    required BuildContext context,
    required ScreenCapturePayload payload,
    required Function(ScreenCapturePayload finalizedPayload) onConfirm,
  }) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => ScreenRedactionDialog(
        initialPayload: payload,
        onConfirm: onConfirm,
      ),
    );
  }

  @override
  State<ScreenRedactionDialog> createState() => _ScreenRedactionDialogState();
}

class _ScreenRedactionDialogState extends State<ScreenRedactionDialog> {
  late Rect _normalizedCrop;
  late List<RedactionRect> _redactions;
  late TextEditingController _instructionController;
  RedactionCanvasMode _mode = RedactionCanvasMode.redact;
  ScreenVisionPreset _selectedPreset = ScreenVisionPreset.executiveBluf;
  bool _isProcessing = false;

  final ScreenVisionService _visionService = ScreenVisionService();

  @override
  void initState() {
    super.initState();
    _normalizedCrop = widget.initialPayload.normalizedCrop;
    _redactions = List.from(widget.initialPayload.redactions);
    _instructionController = TextEditingController(text: _selectedPreset.instruction);
  }

  @override
  void dispose() {
    _instructionController.dispose();
    super.dispose();
  }

  void _onPresetChanged(ScreenVisionPreset preset) {
    setState(() {
      _selectedPreset = preset;
      _instructionController.text = preset.instruction;
    });
  }

  Future<void> _handleConfirm() async {
    setState(() => _isProcessing = true);
    try {
      final updatedPayload = widget.initialPayload.copyWith(
        normalizedCrop: _normalizedCrop,
        redactions: _redactions,
        userInstruction: _instructionController.text.trim(),
      );

      final finalized = await _visionService.finalizePayload(payload: updatedPayload);
      if (mounted) {
        Navigator.of(context).pop();
        widget.onConfirm(finalized);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to process screen redactions: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;
    final subtextColor = isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960, maxHeight: 840),
        child: GlassCard(
          borderRadius: BorderRadius.circular(16.0),
          borderColor: goldColor.withValues(alpha: 0.4),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8.0),
                      decoration: BoxDecoration(
                        color: goldColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10.0),
                        border: Border.all(color: goldColor.withValues(alpha: 0.3)),
                      ),
                      child: Icon(Icons.screenshot_monitor_rounded, color: goldColor, size: 22.0),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'Screen-Aware Executive Intelligence',
                                style: GoogleFonts.playfairDisplay(
                                  fontSize: 18.0,
                                  fontWeight: FontWeight.bold,
                                  color: textColor,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 2.0),
                                decoration: BoxDecoration(
                                  color: goldColor.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(12.0),
                                  border: Border.all(color: goldColor.withValues(alpha: 0.4)),
                                ),
                                child: Text(
                                  'ONE-SHOT SNAPSHOT',
                                  style: GoogleFonts.inter(
                                    fontSize: 9.0,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.8,
                                    color: goldColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2.0),
                          Text(
                            'Review, crop, and redact sensitive credentials on-device before visual analysis.',
                            style: GoogleFonts.inter(fontSize: 12.0, color: subtextColor),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: subtextColor),
                      onPressed: () => Navigator.of(context).pop(),
                      tooltip: 'Discard Snapshot',
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // Tool Controls Bar
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF14141C) : const Color(0xFFF2F2F7),
                    borderRadius: BorderRadius.circular(10.0),
                    border: Border.all(color: goldColor.withValues(alpha: 0.2)),
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8.0,
                    runSpacing: 8.0,
                    children: [
                      // Mode Selector
                      SegmentedButton<RedactionCanvasMode>(
                        segments: const [
                          ButtonSegment(
                            value: RedactionCanvasMode.redact,
                            icon: Icon(Icons.block_rounded, size: 16.0),
                            label: Text('Redact Sensitive'),
                          ),
                          ButtonSegment(
                            value: RedactionCanvasMode.crop,
                            icon: Icon(Icons.crop_rounded, size: 16.0),
                            label: Text('Crop Region'),
                          ),
                        ],
                        selected: {_mode},
                        onSelectionChanged: (val) {
                          setState(() => _mode = val.first);
                        },
                        style: ButtonStyle(
                          visualDensity: VisualDensity.compact,
                          textStyle: WidgetStatePropertyAll(
                            GoogleFonts.inter(fontSize: 12.0, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),

                      // Tool Actions
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_redactions.isNotEmpty) ...[
                            TextButton.icon(
                              onPressed: () {
                                setState(() {
                                  _redactions.removeLast();
                                });
                              },
                              icon: const Icon(Icons.undo_rounded, size: 16.0),
                              label: Text('Undo Redaction (${_redactions.length})'),
                              style: TextButton.styleFrom(
                                foregroundColor: goldColor,
                                visualDensity: VisualDensity.compact,
                                textStyle: GoogleFonts.inter(fontSize: 12.0),
                              ),
                            ),
                            const SizedBox(width: 4.0),
                            TextButton(
                              onPressed: () {
                                setState(() => _redactions.clear());
                              },
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.redAccent,
                                visualDensity: VisualDensity.compact,
                                textStyle: GoogleFonts.inter(fontSize: 12.0),
                              ),
                              child: const Text('Clear All'),
                            ),
                          ],
                          if (_normalizedCrop.left > 0.001 ||
                              _normalizedCrop.top > 0.001 ||
                              _normalizedCrop.width < 0.999 ||
                              _normalizedCrop.height < 0.999) ...[
                            const SizedBox(width: 4.0),
                            TextButton.icon(
                              onPressed: () {
                                setState(() {
                                  _normalizedCrop = const Rect.fromLTWH(0, 0, 1, 1);
                                });
                              },
                              icon: const Icon(Icons.refresh_rounded, size: 16.0),
                              label: const Text('Reset Crop'),
                              style: TextButton.styleFrom(
                                foregroundColor: subtextColor,
                                visualDensity: VisualDensity.compact,
                                textStyle: GoogleFonts.inter(fontSize: 12.0),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Interactive Redaction Canvas
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(10.0),
                      border: Border.all(color: goldColor.withValues(alpha: 0.3)),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ScreenRedactionCanvas(
                      imageBytes: widget.initialPayload.rawImageBytes,
                      originalWidth: widget.initialPayload.width,
                      originalHeight: widget.initialPayload.height,
                      normalizedCrop: _normalizedCrop,
                      redactions: _redactions,
                      mode: _mode,
                      onCropChanged: (crop) => setState(() => _normalizedCrop = crop),
                      onRedactionsChanged: (reds) => setState(() => _redactions = reds),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Presets & Directives
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      'Executive Directive:',
                      style: GoogleFonts.inter(fontSize: 12.0, fontWeight: FontWeight.bold, color: textColor),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: ScreenVisionPreset.values.map((preset) {
                            final isSelected = _selectedPreset == preset;
                            return Padding(
                              padding: const EdgeInsets.only(right: 6.0),
                              child: ChoiceChip(
                                label: Text(preset.title),
                                selected: isSelected,
                                onSelected: (_) => _onPresetChanged(preset),
                                visualDensity: VisualDensity.compact,
                                labelStyle: GoogleFonts.inter(
                                  fontSize: 11.0,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                  color: isSelected ? Colors.black : textColor,
                                ),
                                selectedColor: goldColor,
                                backgroundColor: isDark ? const Color(0xFF1E1E28) : const Color(0xFFE5E5EA),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),

                TextField(
                  controller: _instructionController,
                  maxLines: 2,
                  style: GoogleFonts.inter(fontSize: 12.0, color: textColor),
                  decoration: InputDecoration(
                    hintText: 'Enter specific directive or query for screen analysis...',
                    hintStyle: GoogleFonts.inter(fontSize: 12.0, color: subtextColor),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 10.0),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8.0),
                      borderSide: BorderSide(color: goldColor.withValues(alpha: 0.3)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8.0),
                      borderSide: BorderSide(color: goldColor, width: 1.5),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),

                // Transparency Disclaimer Banner
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 6.0),
                  decoration: BoxDecoration(
                    color: goldColor.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(6.0),
                    border: Border.all(color: goldColor.withValues(alpha: 0.2)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.shield_outlined, color: goldColor, size: 16.0),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          'Sovereign Guard: Redacted regions are masked in local memory before network transmission. Visual payload will be processed via Gemini Vision. Vault exclusion enforced.',
                          style: GoogleFonts.inter(
                            fontSize: 10.5,
                            color: subtextColor,
                            height: 1.25,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Action Buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    GhostButton(
                      text: 'Discard',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    GoldButton(
                      text: _isProcessing ? 'Rasterizing...' : 'Analyze in HiTech',
                      icon: Icons.auto_awesome_rounded,
                      onPressed: _isProcessing ? null : _handleConfirm,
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
