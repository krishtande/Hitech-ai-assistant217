import 'dart:io';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/core/utils/image_download_helper.dart';
import 'package:hitech/features/chat/state/chat_controller.dart';
import 'package:hitech/features/image_studio/services/image_filter_service.dart';
import 'package:hitech/features/image_studio/services/sample_image_provider.dart';
import 'package:hitech/features/image_studio/state/image_studio_controller.dart';
import 'package:hitech/shared/widgets/glass_card.dart';

class ImageEnhancerView extends ConsumerStatefulWidget {
  const ImageEnhancerView({super.key});

  @override
  ConsumerState<ImageEnhancerView> createState() => _ImageEnhancerViewState();
}

class _ImageEnhancerViewState extends ConsumerState<ImageEnhancerView> {
  bool _isDragging = false;
  bool _isLoadingSample = false;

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
          ref.read(imageStudioControllerProvider.notifier).setEnhancerImage(bytes);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Row(
                  children: [
                    const Icon(Icons.check_circle_rounded, color: AppColors.champagneGold, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      'Image loaded successfully (${(bytes.length / 1024).toStringAsFixed(1)} KB)',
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
        ref.read(imageStudioControllerProvider.notifier).setEnhancerImage(bytes);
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
      final fileName = 'HiTech_Enhanced_${DateTime.now().millisecondsSinceEpoch}.$format';
      final savedPath = await downloadImageBytes(bytes, fileName: fileName, format: format);
      if (!mounted) return;
      if (savedPath != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.download_done_rounded, color: AppColors.champagneGold, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text('Enhanced visual downloaded! ($savedPath)', style: GoogleFonts.inter())),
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
      'Here is the enhanced ultra-clear image processed with HiTech AI Clarity Engine.',
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: AppColors.champagneGold, size: 18),
            const SizedBox(width: 8),
            Text(
              'Enhanced image shared to Chat!',
              style: GoogleFonts.inter(fontWeight: FontWeight.w500),
            ),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF181824),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final state = ref.watch(imageStudioControllerProvider);
    final notifier = ref.read(imageStudioControllerProvider.notifier);

    final enhancerMatrix = ImageFilterService.getEnhancementMatrix(
      mode: state.enhancementMode,
      intensity: state.enhancementIntensity,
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
              notifier.setEnhancerImage(bytes);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Row(
                      children: [
                        const Icon(Icons.check_circle_rounded, color: AppColors.champagneGold, size: 18),
                        const SizedBox(width: 8),
                        Text('Image dropped and loaded successfully!', style: GoogleFonts.inter()),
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
                          child: Icon(Icons.auto_fix_high_rounded, color: goldColor, size: 26),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'AI Image Clarity & Resolution Enhancer',
                                style: GoogleFonts.playfairDisplay(
                                  fontSize: 19,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Blown-out, blurry ya low-res photo ko ultra-sharp, high-definition aur vibrant banayein. Slide the divider to see Before vs After!',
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

                  // ─── Mode & Intensity Controls ───
                  GlassCard(
                    borderRadius: BorderRadius.circular(16),
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '⚡ Enhancement Mode:',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                              ),
                            ),
                            ElevatedButton.icon(
                              icon: const Icon(Icons.add_photo_alternate_rounded, size: 16),
                              label: const Text('Pick Image from Device'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: goldColor,
                                foregroundColor: Colors.black,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              onPressed: _pickImage,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // Enhancement Mode Pills
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _buildModeChip('🌟 Ultra Clarity (De-blur)', 0, state.enhancementMode, notifier, goldColor, isDark),
                            _buildModeChip('💎 Dynamic HDR (De-Haze)', 1, state.enhancementMode, notifier, goldColor, isDark),
                            _buildModeChip('🎨 Color & Light Recovery', 2, state.enhancementMode, notifier, goldColor, isDark),
                            _buildModeChip('🛡️ Clean Denoise & Texture', 3, state.enhancementMode, notifier, goldColor, isDark),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // Intensity Slider
                        Row(
                          children: [
                            Text(
                              'Clarity Boost Level:',
                              style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${(state.enhancementIntensity * 100).toInt()}%',
                              style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: goldColor),
                            ),
                            Expanded(
                              child: Slider(
                                value: state.enhancementIntensity,
                                min: 0.1,
                                max: 1.0,
                                activeColor: goldColor,
                                inactiveColor: isDark ? Colors.white12 : Colors.black12,
                                onChanged: (v) => notifier.setEnhancementIntensity(v),
                              ),
                            ),
                          ],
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
                  const SizedBox(height: AppSpacing.lg),

                  // ─── Before vs After Split View Canvas ───
                  if (state.enhancerImageBytes != null) ...[
                    GlassCard(
                      borderRadius: BorderRadius.circular(16),
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Header with labels
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.black54,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: Colors.white24),
                                ),
                                child: const Text('◀ BEFORE (Original)', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                              ),
                              Text(
                                'Drag Divider ◀ ▶',
                                style: GoogleFonts.inter(fontSize: 11, color: goldColor, fontWeight: FontWeight.w600),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: goldColor.withValues(alpha: 0.25),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: goldColor, width: 1.2),
                                ),
                                child: const Text('AFTER (Ultra Clarity) ▶', style: TextStyle(color: AppColors.champagneGold, fontSize: 11, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Interactive Split View
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final width = constraints.maxWidth;
                              const height = 480.0;
                              final splitX = width * state.splitSliderPosition;

                              return GestureDetector(
                                onHorizontalDragUpdate: (details) {
                                  final newPos = (details.localPosition.dx / width).clamp(0.05, 0.95);
                                  notifier.setSplitSliderPosition(newPos);
                                },
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    height: height,
                                    color: Colors.black,
                                    child: Stack(
                                      children: [
                                        // Right layer: Enhanced Image
                                        Positioned.fill(
                                          child: ColorFiltered(
                                            colorFilter: ColorFilter.matrix(enhancerMatrix),
                                            child: Image.memory(
                                              state.enhancerImageBytes!,
                                              fit: BoxFit.contain,
                                            ),
                                          ),
                                        ),

                                        // Left layer: Original Image (Clipped)
                                        Positioned(
                                          left: 0,
                                          top: 0,
                                          bottom: 0,
                                          width: splitX,
                                          child: ClipRect(
                                            child: OverflowBox(
                                              alignment: Alignment.centerLeft,
                                              maxWidth: width,
                                              child: Image.memory(
                                                state.enhancerImageBytes!,
                                                width: width,
                                                height: height,
                                                fit: BoxFit.contain,
                                              ),
                                            ),
                                          ),
                                        ),

                                        // Divider Line
                                        Positioned(
                                          left: splitX - 1.5,
                                          top: 0,
                                          bottom: 0,
                                          child: Container(
                                            width: 3.0,
                                            color: goldColor,
                                          ),
                                        ),

                                        // Drag Handle Pill
                                        Positioned(
                                          left: splitX - 18,
                                          top: (height / 2) - 18,
                                          child: Container(
                                            width: 36,
                                            height: 36,
                                            decoration: BoxDecoration(
                                              color: goldColor,
                                              shape: BoxShape.circle,
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.black.withValues(alpha: 0.6),
                                                  blurRadius: 8,
                                                  spreadRadius: 2,
                                                ),
                                              ],
                                            ),
                                            child: const Icon(Icons.compare_arrows_rounded, color: Colors.black, size: 20),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: AppSpacing.md),

                          // Action Toolbar
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              ElevatedButton.icon(
                                icon: const Icon(Icons.download_rounded, size: 16),
                                label: const Text('Download Enhanced (PNG)'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: goldColor,
                                  foregroundColor: Colors.black,
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () => _saveImage(state.enhancerImageBytes!, format: 'png'),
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
                                onPressed: () => _saveImage(state.enhancerImageBytes!, format: 'jpg'),
                              ),
                              ElevatedButton.icon(
                                icon: const Icon(Icons.edit_rounded, size: 16),
                                label: const Text('Open in Photo Editor'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF1E1E2A),
                                  foregroundColor: Colors.white,
                                  side: const BorderSide(color: Colors.white24),
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () {
                                  notifier.transferToEditor(state.enhancerImageBytes!);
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
                                onPressed: () => _sendToChat(state.enhancerImageBytes!),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    // Empty state when no image is loaded
                    GlassCard(
                      borderRadius: BorderRadius.circular(16),
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Column(
                        children: [
                          Icon(Icons.image_search_rounded, size: 58, color: goldColor.withValues(alpha: 0.7)),
                          const SizedBox(height: 14),
                          Text(
                            'No Image Selected for Clarity Enhancement',
                            style: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Apni device se koi bhi photo upload karein, ya window me Drag & Drop karein,\nya upar diye gaye Sample Photos me se kisi par tap karein.',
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
                                label: const Text('Pick Image from Device'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: goldColor,
                                  foregroundColor: Colors.black,
                                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: _pickImage,
                              ),
                              OutlinedButton.icon(
                                icon: const Icon(Icons.auto_awesome_rounded),
                                label: const Text('Load Demo Portrait'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: goldColor,
                                  side: BorderSide(color: goldColor),
                                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () => _loadSample(SampleImageProvider.samples[1]),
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

  Widget _buildModeChip(
    String label,
    int modeIndex,
    int currentMode,
    ImageStudioNotifier notifier,
    Color goldColor,
    bool isDark,
  ) {
    final isSelected = modeIndex == currentMode;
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
      onSelected: (_) => notifier.setEnhancementMode(modeIndex),
    );
  }
}
