import 'dart:io';
import 'dart:math' as math;
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/core/utils/image_download_helper.dart';
import 'package:hitech/features/chat/state/chat_controller.dart';
import 'package:hitech/features/image_studio/services/ai_design_composite_service.dart';
import 'package:hitech/features/image_studio/services/image_filter_service.dart';
import 'package:hitech/features/image_studio/services/sample_image_provider.dart';
import 'package:hitech/features/image_studio/state/image_studio_controller.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/gold_button.dart';

class ImageEditorView extends ConsumerStatefulWidget {
  const ImageEditorView({super.key});

  @override
  ConsumerState<ImageEditorView> createState() => _ImageEditorViewState();
}

class _ImageEditorViewState extends ConsumerState<ImageEditorView> {
  List<Offset> _currentStrokePoints = [];
  bool _isDragging = false;
  bool _isLoadingSample = false;
  final TextEditingController _textOverlayController = TextEditingController();
  final TextEditingController _aiDesignPromptController = TextEditingController();
  bool _isApplyingAiDesign = false;
  Uint8List? _previousImageBackup;
  final Set<AiDesignElement> _selectedDesignElements = {};

  @override
  void dispose() {
    _textOverlayController.dispose();
    _aiDesignPromptController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      FilePickerResult? result;
      try {
        result = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['png', 'jpg', 'jpeg', 'webp', 'bmp'],
          withData: true,
        );
      } catch (_) {
        result = await FilePicker.pickFiles(
          type: FileType.image,
          withData: true,
        );
      }
      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;
        Uint8List? bytes = file.bytes;

        // On Windows and desktop platforms, file.bytes can be null even if withData: true.
        // We reliably read bytes directly from file.path.
        if ((bytes == null || bytes.isEmpty) && file.path != null && !kIsWeb) {
          final ioFile = File(file.path!);
          if (await ioFile.exists()) {
            bytes = await ioFile.readAsBytes();
          }
        }

        if (bytes != null && bytes.isNotEmpty) {
          ref.read(imageStudioControllerProvider.notifier).setEditorImage(bytes);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Row(
                  children: [
                    const Icon(Icons.check_circle_rounded, color: AppColors.champagneGold, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      'Photo loaded into Creative Editor (${(bytes.length / 1024).toStringAsFixed(1)} KB)',
                      style: GoogleFonts.inter(fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
                backgroundColor: const Color(0xFF1B1B26),
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 2),
              ),
            );
          }
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Could not read image file data.'),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error picking image: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _loadSample(SamplePhoto sample) async {
    setState(() => _isLoadingSample = true);
    try {
      final bytes = await SampleImageProvider.loadSampleBytes(sample);
      if (bytes.isNotEmpty) {
        ref.read(imageStudioControllerProvider.notifier).setEditorImage(bytes);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.auto_awesome_rounded, color: AppColors.champagneGold, size: 18),
                  const SizedBox(width: 8),
                  Text('Loaded sample: ${sample.title}', style: GoogleFonts.inter(fontWeight: FontWeight.w500)),
                ],
              ),
              backgroundColor: const Color(0xFF1B1B26),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading sample: $e'), behavior: SnackBarBehavior.floating),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingSample = false);
    }
  }

  Future<void> _saveImage(Uint8List bytes, {String format = 'png'}) async {
    try {
      final fileName = 'HiTech_Creative_${DateTime.now().millisecondsSinceEpoch}.$format';
      final savedPath = await downloadImageBytes(bytes, fileName: fileName, format: format);
      if (!mounted) return;
      if (savedPath != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.download_done_rounded, color: AppColors.champagneGold, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text('Edited visual saved & downloaded! ($savedPath)', style: GoogleFonts.inter())),
              ],
            ),
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFF1B1B26),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error saving image: $e'), behavior: SnackBarBehavior.floating),
      );
    }
  }

  void _sendToChat(Uint8List bytes) {
    ref.read(chatControllerProvider.notifier).sendMessage(
      'Here is the edited image customized in the HiTech Creative Studio.',
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: AppColors.champagneGold, size: 18),
            const SizedBox(width: 8),
            Text(
              'Edited image shared to Chat!',
              style: GoogleFonts.inter(fontWeight: FontWeight.w500),
            ),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF181824),
      ),
    );
  }

  Future<void> _applyAiDesign() async {
    final state = ref.read(imageStudioControllerProvider);
    if (state.editorImageBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pehle koi photo upload karein ya sample photo chunein!'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final promptText = _aiDesignPromptController.text.trim();
    final parsed = AiDesignCompositeService.parsePromptToElements(promptText);
    final combinedElements = {...parsed, ..._selectedDesignElements};

    if (combinedElements.isEmpty && promptText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Kripya batayein photo me kya design add karna hai (e.g. Zari Border, Peacock Motif, Floral Embroidery)!'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isApplyingAiDesign = true);
    try {
      _previousImageBackup = state.editorImageBytes;
      final compositedBytes = await AiDesignCompositeService.applyDesignElements(
        sourceBytes: state.editorImageBytes!,
        elements: combinedElements,
        customBrandText: (promptText.contains('brand') || promptText.contains('text') || promptText.contains('naam')) ? promptText : null,
      );

      ref.read(imageStudioControllerProvider.notifier).setEditorImage(compositedBytes);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.auto_awesome_rounded, color: AppColors.champagneGold, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '✨ AI Design Successfully Applied to Photo! (डिज़ाइन जुड़ गया)',
                    style: GoogleFonts.inter(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF1B1B26),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Design apply error: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isApplyingAiDesign = false);
    }
  }

  void _undoAiDesign() {
    if (_previousImageBackup != null) {
      ref.read(imageStudioControllerProvider.notifier).setEditorImage(_previousImageBackup!);
      setState(() => _previousImageBackup = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Previous photo restored (Undo complete).'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _toggleDesignElement(AiDesignElement elem) {
    setState(() {
      if (_selectedDesignElements.contains(elem)) {
        _selectedDesignElements.remove(elem);
      } else {
        _selectedDesignElements.add(elem);
      }
    });
  }

  Alignment _getAlignment(String pos) {
    switch (pos) {
      case 'topCenter':
        return Alignment.topCenter;
      case 'center':
        return Alignment.center;
      case 'bottomCenter':
      default:
        return Alignment.bottomCenter;
    }
  }

  double? _getAspectRatioValue(String preset) {
    switch (preset) {
      case '1:1 Square':
        return 1.0;
      case '4:5 Portrait':
        return 4.0 / 5.0;
      case '9:16 Reel':
        return 9.0 / 16.0;
      case '16:9 Wide':
        return 16.0 / 9.0;
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final state = ref.watch(imageStudioControllerProvider);
    final notifier = ref.read(imageStudioControllerProvider.notifier);

    final matrix = ImageFilterService.composeMatrix(
      filter: state.editorFilter,
      brightness: state.brightness,
      contrast: state.contrast,
      saturation: state.saturation,
      warmth: state.warmth,
      clarity: state.clarity,
    );

    return DropTarget(
      onDragEntered: (_) => setState(() => _isDragging = true),
      onDragExited: (_) => setState(() => _isDragging = false),
      onDragDone: (detail) async {
        setState(() => _isDragging = false);
        if (detail.files.isNotEmpty) {
          try {
            final xFile = detail.files.first;
            final bytes = await xFile.readAsBytes();
            if (bytes.isNotEmpty) {
              notifier.setEditorImage(bytes);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Row(
                      children: [
                        const Icon(Icons.check_circle_rounded, color: AppColors.champagneGold, size: 18),
                        const SizedBox(width: 8),
                        Text('Image dropped and loaded into Editor!', style: GoogleFonts.inter()),
                      ],
                    ),
                    backgroundColor: const Color(0xFF1B1B26),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            }
          } catch (e) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Error dropping file: $e'), behavior: SnackBarBehavior.floating),
              );
            }
          }
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          border: _isDragging
              ? Border.all(color: goldColor, width: 3)
              : Border.all(color: Colors.transparent, width: 3),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1050),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ─── Header Info Card ───
                  GlassCard(
                    borderRadius: BorderRadius.circular(16),
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: goldColor.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: goldColor.withValues(alpha: 0.3)),
                          ),
                          child: Icon(Icons.tune_rounded, color: goldColor, size: 26),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Creative Photo Studio & Pro Editor',
                                style: GoogleFonts.playfairDisplay(
                                  fontSize: 19,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Filters, color grading, vignette shadow, text watermark, social media aspect ratio fit, aur drawing tools se photo customize karein.',
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // ─── Instant Sample Photos Bar ───
                  GlassCard(
                    borderRadius: BorderRadius.circular(16),
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.bolt_rounded, color: goldColor, size: 16),
                            const SizedBox(width: 6),
                            Text(
                              'Instant 1-Click Test Photos (Quick Demo):',
                              style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                            if (_isLoadingSample) ...[
                              const SizedBox(width: 10),
                              const SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: SampleImageProvider.samples.map((sample) {
                            return ActionChip(
                              avatar: CircleAvatar(
                                backgroundColor: sample.previewColor,
                                child: Text(sample.tag[0], style: const TextStyle(fontSize: 10, color: Colors.white)),
                              ),
                              label: Text('${sample.title} (${sample.tag})'),
                              labelStyle: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w500),
                              backgroundColor: isDark ? const Color(0xFF161622) : const Color(0xFFF0F0F4),
                              side: BorderSide(color: isDark ? Colors.white12 : Colors.black12),
                              onPressed: _isLoadingSample ? null : () => _loadSample(sample),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  if (state.editorImageBytes != null) ...[
                    // ─── AI Prompt-to-Design Studio (फोटो में जो बोलोगे वो जुड़ेगा) ───
                    _buildAiDesignPromptCard(isDark, goldColor, state),
                    const SizedBox(height: AppSpacing.md),

                    // ─── Canvas View with live filtering, vignette, text & drawing ───
                    GlassCard(
                      borderRadius: BorderRadius.circular(16),
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        children: [
                          // Geometry & Action Toolbar
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Wrap(
                                spacing: 4,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.rotate_left_rounded),
                                    tooltip: 'Rotate 90° CCW',
                                    onPressed: notifier.rotateCounterClockwise,
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.rotate_right_rounded),
                                    tooltip: 'Rotate 90° CW',
                                    onPressed: notifier.rotateClockwise,
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      Icons.flip_rounded,
                                      color: state.flipHorizontal ? goldColor : null,
                                    ),
                                    tooltip: 'Flip Horizontal',
                                    onPressed: notifier.toggleFlipHorizontal,
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      Icons.swap_vert_rounded,
                                      color: state.flipVertical ? goldColor : null,
                                    ),
                                    tooltip: 'Flip Vertical',
                                    onPressed: notifier.toggleFlipVertical,
                                  ),
                                ],
                              ),
                              Wrap(
                                spacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  IconButton(
                                    icon: Icon(
                                      Icons.draw_rounded,
                                      color: state.isDrawingActive ? goldColor : null,
                                    ),
                                    tooltip: 'Toggle Drawing Pen',
                                    onPressed: notifier.toggleDrawingMode,
                                  ),
                                  if (state.strokes.isNotEmpty)
                                    IconButton(
                                      icon: const Icon(Icons.undo_rounded),
                                      tooltip: 'Undo Stroke',
                                      onPressed: notifier.undoStroke,
                                    ),
                                  TextButton.icon(
                                    icon: const Icon(Icons.restart_alt_rounded, size: 16),
                                    label: const Text('Reset All'),
                                    style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
                                    onPressed: () {
                                      _textOverlayController.clear();
                                      notifier.resetEditorAdjustments();
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          // Drawing Pen Palette (when active)
                          if (state.isDrawingActive) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF14141E) : const Color(0xFFECECEE),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  const Text('Pen Color:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                  const SizedBox(width: 8),
                                  ...[
                                    AppColors.champagneGold,
                                    Colors.cyanAccent,
                                    Colors.redAccent,
                                    Colors.greenAccent,
                                    Colors.white,
                                    Colors.black,
                                  ].map((c) {
                                    final isSelected = state.activeBrushColor == c;
                                    return GestureDetector(
                                      onTap: () => notifier.setBrushColor(c),
                                      child: Container(
                                        margin: const EdgeInsets.symmetric(horizontal: 4),
                                        width: 22,
                                        height: 22,
                                        decoration: BoxDecoration(
                                          color: c,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: isSelected ? Colors.white : Colors.white24,
                                            width: isSelected ? 2.5 : 1,
                                          ),
                                        ),
                                      ),
                                    );
                                  }),
                                  const Spacer(),
                                  const Text('Size:', style: TextStyle(fontSize: 12)),
                                  SizedBox(
                                    width: 100,
                                    child: Slider(
                                      value: state.activeBrushWidth,
                                      min: 2.0,
                                      max: 16.0,
                                      activeColor: goldColor,
                                      onChanged: (w) => notifier.setBrushWidth(w),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],

                          // Canvas with RepaintBoundary
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              color: Colors.black,
                              child: Center(
                                child: AspectRatio(
                                  aspectRatio: _getAspectRatioValue(state.activeAspectRatio) ?? 1.5,
                                  child: GestureDetector(
                                    onPanStart: state.isDrawingActive
                                        ? (details) {
                                            setState(() {
                                              _currentStrokePoints = [details.localPosition];
                                            });
                                          }
                                        : null,
                                    onPanUpdate: state.isDrawingActive
                                        ? (details) {
                                            setState(() {
                                              _currentStrokePoints.add(details.localPosition);
                                            });
                                          }
                                        : null,
                                    onPanEnd: state.isDrawingActive
                                        ? (_) {
                                            if (_currentStrokePoints.isNotEmpty) {
                                              notifier.addDrawingStroke(
                                                DrawingStroke(
                                                  points: List.from(_currentStrokePoints),
                                                  color: state.activeBrushColor,
                                                  strokeWidth: state.activeBrushWidth,
                                                ),
                                              );
                                              setState(() {
                                                _currentStrokePoints = [];
                                              });
                                            }
                                          }
                                        : null,
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        // 1. Transformed Filtered Image
                                        Transform(
                                          alignment: Alignment.center,
                                          transform: Matrix4.identity()
                                            ..rotateZ(state.rotationTurns * math.pi / 2)
                                            ..multiply(Matrix4.diagonal3Values(
                                              state.flipHorizontal ? -1.0 : 1.0,
                                              state.flipVertical ? -1.0 : 1.0,
                                              1.0,
                                            )),
                                          child: ColorFiltered(
                                            colorFilter: ColorFilter.matrix(matrix),
                                            child: Image.memory(
                                              state.editorImageBytes!,
                                              fit: BoxFit.contain,
                                            ),
                                          ),
                                        ),

                                        // 2. Cinematic Vignette Overlay
                                        if (state.vignetteIntensity > 0.0)
                                          Positioned.fill(
                                            child: IgnorePointer(
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  gradient: RadialGradient(
                                                    center: Alignment.center,
                                                    radius: 0.85,
                                                    colors: [
                                                      Colors.transparent,
                                                      Colors.black.withValues(
                                                        alpha: state.vignetteIntensity * 0.90,
                                                      ),
                                                    ],
                                                    stops: const [0.45, 1.0],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),

                                        // 3. Render Completed Drawing Strokes
                                        Positioned.fill(
                                          child: CustomPaint(
                                            painter: _StrokesPainter(
                                              strokes: state.strokes,
                                              currentPoints: _currentStrokePoints,
                                              currentColor: state.activeBrushColor,
                                              currentWidth: state.activeBrushWidth,
                                            ),
                                          ),
                                        ),

                                        // 4. Luxury Custom Text Overlay
                                        if (state.overlayText.isNotEmpty)
                                          Positioned(
                                            left: 20,
                                            right: 20,
                                            top: state.overlayTextPosition == 'topCenter' ? 24 : null,
                                            bottom: state.overlayTextPosition == 'bottomCenter' ? 24 : null,
                                            child: Align(
                                              alignment: _getAlignment(state.overlayTextPosition),
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                                decoration: BoxDecoration(
                                                  color: Colors.black.withValues(alpha: 0.45),
                                                  borderRadius: BorderRadius.circular(8),
                                                  border: Border.all(color: Colors.white24),
                                                ),
                                                child: Text(
                                                  state.overlayText,
                                                  textAlign: TextAlign.center,
                                                  style: GoogleFonts.playfairDisplay(
                                                    fontSize: state.overlayTextSize,
                                                    fontWeight: FontWeight.bold,
                                                    color: state.overlayTextColor,
                                                    shadows: [
                                                      BoxShadow(
                                                        color: Colors.black.withValues(alpha: 0.8),
                                                        blurRadius: 6,
                                                        offset: const Offset(1, 2),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),

                                        // 5. Luxury Watermark Badge
                                        if (state.showWatermark)
                                          Positioned(
                                            right: 14,
                                            bottom: 14,
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                              decoration: BoxDecoration(
                                                color: Colors.black87,
                                                borderRadius: BorderRadius.circular(20),
                                                border: Border.all(color: goldColor, width: 1.2),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: goldColor.withValues(alpha: 0.3),
                                                    blurRadius: 8,
                                                  ),
                                                ],
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(Icons.diamond_rounded, color: goldColor, size: 14),
                                                  const SizedBox(width: 5),
                                                  Text(
                                                    'HiTech Studio',
                                                    style: GoogleFonts.inter(
                                                      fontSize: 10.5,
                                                      fontWeight: FontWeight.bold,
                                                      color: goldColor,
                                                      letterSpacing: 0.8,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // ─── AI Prompt-to-Design Studio (Photo me design jodo) ───
                    _buildAiDesignPromptCard(isDark, goldColor, state),
                    const SizedBox(height: AppSpacing.md),

                    // ─── Social Media Aspect Ratio Fitting ───
                    GlassCard(
                      borderRadius: BorderRadius.circular(16),
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.crop_rounded, color: goldColor, size: 18),
                              const SizedBox(width: 8),
                              Text(
                                '📐 Social Media Aspect Ratio Canvas Fit:',
                                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              'Original',
                              '1:1 Square',
                              '4:5 Portrait',
                              '9:16 Reel',
                              '16:9 Wide',
                            ].map((preset) {
                              final isSelected = state.activeAspectRatio == preset;
                              return ChoiceChip(
                                label: Text(preset),
                                selected: isSelected,
                                selectedColor: goldColor,
                                labelStyle: TextStyle(
                                  color: isSelected ? Colors.black : (isDark ? Colors.white70 : Colors.black87),
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                  fontSize: 11.5,
                                ),
                                onSelected: (_) => notifier.setActiveAspectRatio(preset),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // ─── Filter Presets Carousel ───
                    GlassCard(
                      borderRadius: BorderRadius.circular(16),
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '🎨 Artistic Color Filters:',
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                            ),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 40,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: StudioImageFilter.values.length,
                              separatorBuilder: (_, __) => const SizedBox(width: 8),
                              itemBuilder: (context, idx) {
                                final filter = StudioImageFilter.values[idx];
                                final isSelected = state.editorFilter == filter;
                                final label = _filterName(filter);

                                return ChoiceChip(
                                  label: Text(
                                    label,
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                                      color: isSelected ? Colors.black : (isDark ? Colors.white70 : Colors.black87),
                                    ),
                                  ),
                                  selected: isSelected,
                                  selectedColor: goldColor,
                                  backgroundColor: isDark ? const Color(0xFF1B1B24) : const Color(0xFFECECEE),
                                  side: BorderSide(
                                    color: isSelected ? goldColor : (isDark ? Colors.white12 : Colors.black12),
                                  ),
                                  onSelected: (_) => notifier.setFilter(filter),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // ─── Luxury Typography & Text Overlay Card ───
                    GlassCard(
                      borderRadius: BorderRadius.circular(16),
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.text_fields_rounded, color: goldColor, size: 18),
                                  const SizedBox(width: 8),
                                  Text(
                                    '✍️ Text on Photo & Watermark Overlay:',
                                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                              Row(
                                children: [
                                  Text('Watermark Badge', style: GoogleFonts.inter(fontSize: 11)),
                                  Switch(
                                    value: state.showWatermark,
                                    activeThumbColor: goldColor,
                                    onChanged: (_) => notifier.toggleWatermark(),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _textOverlayController,
                                  decoration: InputDecoration(
                                    hintText: 'Apna text, quote, caption ya watermark likhein...',
                                    hintStyle: GoogleFonts.inter(fontSize: 12, color: Colors.grey),
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    isDense: true,
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                    suffixIcon: IconButton(
                                      icon: const Icon(Icons.clear, size: 16),
                                      onPressed: () {
                                        _textOverlayController.clear();
                                        notifier.setOverlayText('');
                                      },
                                    ),
                                  ),
                                  style: GoogleFonts.inter(fontSize: 13),
                                  onChanged: (text) => notifier.setOverlayText(text),
                                ),
                              ),
                              const SizedBox(width: 10),
                              DropdownButton<String>(
                                value: state.overlayTextPosition,
                                underline: const SizedBox(),
                                items: const [
                                  DropdownMenuItem(value: 'topCenter', child: Text('Top')),
                                  DropdownMenuItem(value: 'center', child: Text('Center')),
                                  DropdownMenuItem(value: 'bottomCenter', child: Text('Bottom')),
                                ],
                                onChanged: (pos) {
                                  if (pos != null) notifier.setOverlayTextPosition(pos);
                                },
                              ),
                            ],
                          ),
                          if (state.overlayText.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Text('Text Color:', style: TextStyle(fontSize: 12)),
                                const SizedBox(width: 8),
                                ...[
                                  AppColors.champagneGold,
                                  Colors.white,
                                  Colors.black,
                                  Colors.cyanAccent,
                                  Colors.amberAccent,
                                ].map((c) {
                                  final isSelected = state.overlayTextColor == c;
                                  return GestureDetector(
                                    onTap: () => notifier.setOverlayTextColor(c),
                                    child: Container(
                                      margin: const EdgeInsets.symmetric(horizontal: 4),
                                      width: 20,
                                      height: 20,
                                      decoration: BoxDecoration(
                                        color: c,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: isSelected ? Colors.white : Colors.white24,
                                          width: isSelected ? 2.5 : 1,
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                                const Spacer(),
                                const Text('Size:', style: TextStyle(fontSize: 12)),
                                SizedBox(
                                  width: 110,
                                  child: Slider(
                                    value: state.overlayTextSize,
                                    min: 14.0,
                                    max: 42.0,
                                    activeColor: goldColor,
                                    onChanged: (s) => notifier.setOverlayTextSize(s),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // ─── Granular Adjustment Sliders ───
                    GlassCard(
                      borderRadius: BorderRadius.circular(16),
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '⚙️ Fine Adjustments & Cinematic Vignette:',
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Vignette Intensity Slider
                          _buildSliderRow('🎬 Cinematic Vignette', state.vignetteIntensity, 0.0, 1.0, goldColor, isDark, (v) => notifier.setVignette(v)),
                          // Brightness
                          _buildSliderRow('☀️ Brightness', state.brightness, -1.0, 1.0, goldColor, isDark, (v) => notifier.setBrightness(v)),
                          // Contrast
                          _buildSliderRow('🌗 Contrast', state.contrast, -1.0, 1.0, goldColor, isDark, (v) => notifier.setContrast(v)),
                          // Saturation
                          _buildSliderRow('🌈 Saturation', state.saturation, 0.0, 2.0, goldColor, isDark, (v) => notifier.setSaturation(v)),
                          // Warmth
                          _buildSliderRow('🔥 Warmth', state.warmth, -1.0, 1.0, goldColor, isDark, (v) => notifier.setWarmth(v)),
                          // Clarity
                          _buildSliderRow('✨ Sharpness', state.clarity, 0.0, 1.0, goldColor, isDark, (v) => notifier.setClarity(v)),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // ─── Action Buttons ───
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        ElevatedButton.icon(
                          icon: const Icon(Icons.download_rounded, size: 16),
                          label: const Text('Download Edited (PNG)'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: goldColor,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: () => _saveImage(state.editorImageBytes!, format: 'png'),
                        ),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.file_download_outlined, size: 16),
                          label: const Text('JPG Format'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: goldColor,
                            side: BorderSide(color: goldColor),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: () => _saveImage(state.editorImageBytes!, format: 'jpg'),
                        ),
                        ElevatedButton.icon(
                          icon: const Icon(Icons.add_photo_alternate_rounded, size: 16),
                          label: const Text('Change Photo'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1B1B26),
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white24),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: _pickImage,
                        ),
                        ElevatedButton.icon(
                          icon: const Icon(Icons.auto_fix_high_rounded, size: 16),
                          label: const Text('Send to Enhancer'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1B1B26),
                            foregroundColor: AppColors.champagneGold,
                            side: const BorderSide(color: AppColors.champagneGold),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: () {
                            notifier.transferToEnhancer(state.editorImageBytes!);
                          },
                        ),
                        ElevatedButton.icon(
                          icon: const Icon(Icons.send_rounded, size: 16),
                          label: const Text('Share to Chat'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1F2438),
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white24),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: () => _sendToChat(state.editorImageBytes!),
                        ),
                      ],
                    ),
                  ] else ...[
                    // Empty state when no photo is loaded
                    GlassCard(
                      borderRadius: BorderRadius.circular(16),
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Column(
                        children: [
                          Icon(Icons.auto_awesome_rounded, size: 58, color: goldColor.withValues(alpha: 0.8)),
                          const SizedBox(height: 14),
                          Text(
                            'AI Prompt-to-Design Studio & Creative Editor',
                            style: GoogleFonts.playfairDisplay(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Apni device se koi bhi photo/saree upload karein ya neeche demo photo chunein.\nUpload karne ke baad aap jo bolenge (Zari Border, Peacock Motif, Floral Embroidery, Diamond Sparkle, Custom Brand Logo), AI wahi design is photo me add kar dega!',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(fontSize: 13, color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          Wrap(
                            spacing: 12,
                            runSpacing: 10,
                            alignment: WrapAlignment.center,
                            children: [
                              ElevatedButton.icon(
                                icon: const Icon(Icons.upload_file_rounded),
                                label: const Text('Pick Image from Device (फोटो अपलोड करें)'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: goldColor,
                                  foregroundColor: Colors.black,
                                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: _pickImage,
                              ),
                              OutlinedButton.icon(
                                icon: const Icon(Icons.style_rounded),
                                label: const Text('Demo: Indian Silk Saree'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: goldColor,
                                  side: BorderSide(color: goldColor),
                                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () => _loadSample(SampleImageProvider.samples[4]),
                              ),
                              OutlinedButton.icon(
                                icon: const Icon(Icons.dashboard_customize_rounded),
                                label: const Text('Demo: AI Website UI/UX'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.cyanAccent,
                                  side: const BorderSide(color: Colors.cyanAccent),
                                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () => _loadSample(SampleImageProvider.samples[5]),
                              ),
                              OutlinedButton.icon(
                                icon: const Icon(Icons.directions_car_rounded),
                                label: const Text('Demo: Supercar'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: isDark ? Colors.white70 : Colors.black87,
                                  side: BorderSide(color: isDark ? Colors.white24 : Colors.black26),
                                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () => _loadSample(SampleImageProvider.samples[3]),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAiDesignPromptCard(bool isDark, Color goldColor, ImageStudioState state) {
    final promptText = _aiDesignPromptController.text.trim();
    final autoDetected = AiDesignCompositeService.parsePromptToElements(promptText);
    final activeCombined = {...autoDetected, ..._selectedDesignElements};

    return GlassCard(
      borderRadius: BorderRadius.circular(20),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      goldColor.withValues(alpha: 0.35),
                      const Color(0xFFD4AF37).withValues(alpha: 0.15),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: goldColor.withValues(alpha: 0.4)),
                ),
                child: Icon(Icons.auto_awesome_rounded, color: goldColor, size: 24),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '✨ AI Prompt-to-Design Studio (फोटो में जो बोलोगे वो जुड़ेगा)',
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 16.5,
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Apni pasand ka design likhein ya click karein — Zari Border, Peacock Motif, Floral Embroidery, AI Tech HUD, Cyberpunk Glow, Silk Buti etc. is photo me instantly jud jayenge!',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Quick Presets Row
          Text(
            '💡 Popular Quick Presets (Click to apply):',
            style: GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: goldColor),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildQuickPresetChip('🌟 Golden Zari + Peacock Motif', 'Is photo me golden zari border aur royal peacock motif add kar do', isDark, goldColor),
                const SizedBox(width: 8),
                _buildQuickPresetChip('⚡ AI Website Tech HUD + Cyber Glow', 'Add futuristic AI website tech hud cards, spline graphs and cyberpunk neon glow', isDark, goldColor),
                const SizedBox(width: 8),
                _buildQuickPresetChip('💎 Silk Buti + Diamond Sparkles', 'Traditional silk buti pattern aur sparkling diamond glints add karo', isDark, goldColor),
                const SizedBox(width: 8),
                _buildQuickPresetChip('🌸 Floral Vines + Emerald Hue', 'Floral zari vines aur royal emerald green tint add karo', isDark, goldColor),
                const SizedBox(width: 8),
                _buildQuickPresetChip('☀️ Golden Sunlight Warm Glow', 'Add warm golden sunlight rim glow overlay', isDark, goldColor),
                const SizedBox(width: 8),
                _buildQuickPresetChip('👑 Royal Brand Crest Watermark', 'Add luxury brand crest watermark with HiTech Royal Couture', isDark, goldColor),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Text Input Box with Live Sensing
          Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF13131D) : const Color(0xFFF4F4F8),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: goldColor.withValues(alpha: 0.45),
                width: 1.3,
              ),
            ),
            child: Row(
              children: [
                const SizedBox(width: 12),
                Icon(Icons.brush_rounded, color: goldColor, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _aiDesignPromptController,
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                    decoration: InputDecoration(
                      hintText: 'e.g. "Is photo me golden zari border aur peacock motif add kar do..."',
                      hintStyle: GoogleFonts.inter(
                        fontSize: 12.5,
                        color: isDark ? Colors.white38 : Colors.black38,
                      ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
                    ),
                    onChanged: (text) => setState(() {}),
                    onSubmitted: (_) => _applyAiDesign(),
                  ),
                ),
                if (_aiDesignPromptController.text.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () {
                      _aiDesignPromptController.clear();
                      setState(() {});
                    },
                  ),
              ],
            ),
          ),

          // Auto-Detected Real-time Pills
          if (activeCombined.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '🎯 Active Design Elements to Apply:',
                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: goldColor),
                ),
                ...activeCombined.map((elem) {
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: goldColor.withValues(alpha: 0.20),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: goldColor.withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(elem.icon, size: 12, color: goldColor),
                        const SizedBox(width: 4),
                        Text(
                          elem.label,
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ],
          const SizedBox(height: 12),

          // 1-Click Design Badges
          Row(
            children: [
              Icon(Icons.touch_app_rounded, color: goldColor, size: 14),
              const SizedBox(width: 6),
              Text(
                'Manual 1-Click Design Badges (Toggle on/off):',
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: goldColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: AiDesignElement.values.map((elem) {
              final isSelected = activeCombined.contains(elem);
              return FilterChip(
                avatar: Icon(elem.icon, size: 14, color: isSelected ? Colors.black : goldColor),
                label: Text('${elem.label} (${elem.hindiLabel})'),
                selected: isSelected,
                selectedColor: goldColor,
                backgroundColor: isDark ? const Color(0xFF1A1A26) : const Color(0xFFEAEAEE),
                labelStyle: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? Colors.black : (isDark ? Colors.white70 : Colors.black87),
                ),
                side: BorderSide(
                  color: isSelected ? goldColor : (isDark ? Colors.white12 : Colors.black12),
                ),
                onSelected: (_) => _toggleDesignElement(elem),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.md),

          // Action Buttons Row
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              GoldButton(
                text: _isApplyingAiDesign ? 'Adding Design to Photo...' : '✨ Apply AI Design (डिज़ाइन जोड़ें)',
                icon: _isApplyingAiDesign ? Icons.hourglass_top_rounded : Icons.auto_awesome_rounded,
                isLoading: _isApplyingAiDesign,
                onPressed: _isApplyingAiDesign ? null : _applyAiDesign,
              ),
              if (_previousImageBackup != null)
                OutlinedButton.icon(
                  icon: const Icon(Icons.undo_rounded, size: 16),
                  label: const Text('Undo Design (पहले जैसा करें)'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.amberAccent,
                    side: const BorderSide(color: Colors.amberAccent),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: _undoAiDesign,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickPresetChip(String label, String prompt, bool isDark, Color goldColor) {
    return ActionChip(
      label: Text(label, style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600)),
      backgroundColor: isDark ? const Color(0xFF181824) : const Color(0xFFEFEFF2),
      side: BorderSide(color: goldColor.withValues(alpha: 0.35)),
      onPressed: () {
        _aiDesignPromptController.text = prompt;
        setState(() {});
      },
    );
  }

  Widget _buildSliderRow(
    String label,
    double value,
    double min,
    double max,
    Color goldColor,
    bool isDark,
    ValueChanged<double> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 135,
            child: Text(
              label,
              style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ),
          Text(
            value.toStringAsFixed(2),
            style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: goldColor),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Slider(
              value: value,
              min: min,
              max: max,
              activeColor: goldColor,
              inactiveColor: isDark ? Colors.white12 : Colors.black12,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }

  String _filterName(StudioImageFilter filter) {
    switch (filter) {
      case StudioImageFilter.none:
        return 'Original';
      case StudioImageFilter.champagneGold:
        return '✨ Champagne Gold';
      case StudioImageFilter.noir:
        return '🖤 Noir B&W';
      case StudioImageFilter.cyberpunk:
        return '🌆 Cyberpunk';
      case StudioImageFilter.vintageWarm:
        return '📻 Vintage Sepia';
      case StudioImageFilter.vividHdr:
        return '🌈 Vivid HDR';
      case StudioImageFilter.coldGlacier:
        return '❄️ Cold Glacier';
      case StudioImageFilter.emeraldForest:
        return '🌲 Emerald';
    }
  }
}

class _StrokesPainter extends CustomPainter {
  final List<DrawingStroke> strokes;
  final List<Offset> currentPoints;
  final Color currentColor;
  final double currentWidth;

  _StrokesPainter({
    required this.strokes,
    required this.currentPoints,
    required this.currentColor,
    required this.currentWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (final stroke in strokes) {
      final paint = Paint()
        ..color = stroke.color
        ..strokeWidth = stroke.strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;

      for (int i = 0; i < stroke.points.length - 1; i++) {
        canvas.drawLine(stroke.points[i], stroke.points[i + 1], paint);
      }
    }

    if (currentPoints.length > 1) {
      final paint = Paint()
        ..color = currentColor
        ..strokeWidth = currentWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;

      for (int i = 0; i < currentPoints.length - 1; i++) {
        canvas.drawLine(currentPoints[i], currentPoints[i + 1], paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _StrokesPainter oldDelegate) => true;
}
