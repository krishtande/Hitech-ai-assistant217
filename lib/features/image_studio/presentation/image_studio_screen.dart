import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/image_studio/presentation/widgets/image_editor_view.dart';
import 'package:hitech/features/image_studio/presentation/widgets/image_enhancer_view.dart';
import 'package:hitech/features/image_studio/presentation/widgets/image_generator_view.dart';
import 'package:hitech/features/image_studio/state/image_studio_controller.dart';
import 'package:hitech/shared/widgets/h_monogram_logo.dart';

class ImageStudioScreen extends ConsumerWidget {
  const ImageStudioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final state = ref.watch(imageStudioControllerProvider);
    final notifier = ref.read(imageStudioControllerProvider.notifier);

    return Scaffold(
      backgroundColor: isDark ? AppColors.onyxBackground : AppColors.pearlBackground,
      body: SafeArea(
        child: Column(
          children: [
            // ─── Studio Top Header ───
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
              decoration: BoxDecoration(
                color: isDark ? AppColors.onyxSurface : AppColors.pearlSurface,
                border: Border(
                  bottom: BorderSide(
                    color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                  ),
                ),
              ),
              child: Row(
                children: [
                  const HMonogramLogo(size: 32),
                  const SizedBox(width: AppSpacing.sm),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'HiTech Image Studio',
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                        ),
                      ),
                      Text(
                        'Generate • Clear & Enhance • Creative Edit',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: goldColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),

                  // ─── Luxury Tab Selector ───
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF13131A) : const Color(0xFFE8E8EC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isDark ? Colors.white10 : Colors.black12,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildTabButton(
                          label: 'AI Generator',
                          icon: Icons.auto_awesome_rounded,
                          index: 0,
                          currentIndex: state.activeTab,
                          goldColor: goldColor,
                          isDark: isDark,
                          onTap: () => notifier.setTab(0),
                        ),
                        _buildTabButton(
                          label: 'Clear & Enhance',
                          icon: Icons.auto_fix_high_rounded,
                          index: 1,
                          currentIndex: state.activeTab,
                          goldColor: goldColor,
                          isDark: isDark,
                          onTap: () => notifier.setTab(1),
                        ),
                        _buildTabButton(
                          label: 'Creative Editor',
                          icon: Icons.tune_rounded,
                          index: 2,
                          currentIndex: state.activeTab,
                          goldColor: goldColor,
                          isDark: isDark,
                          onTap: () => notifier.setTab(2),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ─── Tab Content View ───
            Expanded(
              child: IndexedStack(
                index: state.activeTab,
                children: const [
                  ImageGeneratorView(),
                  ImageEnhancerView(),
                  ImageEditorView(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabButton({
    required String label,
    required IconData icon,
    required int index,
    required int currentIndex,
    required Color goldColor,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    final isSelected = index == currentIndex;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? goldColor : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected
                  ? Colors.black
                  : (isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected
                    ? Colors.black
                    : (isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
