import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/image_studio/presentation/widgets/image_editor_view.dart';
import 'package:hitech/features/image_studio/presentation/widgets/image_enhancer_view.dart';
import 'package:hitech/features/image_studio/presentation/widgets/image_generator_view.dart';
import 'package:hitech/features/image_studio/state/image_studio_controller.dart';
import 'package:hitech/shared/widgets/h_monogram_logo.dart';

class ImageStudioScreen extends ConsumerWidget {
  const ImageStudioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appTheme = context.appTheme;
    final state = ref.watch(imageStudioControllerProvider);
    final notifier = ref.read(imageStudioControllerProvider.notifier);

    return Scaffold(
      backgroundColor: appTheme.bg,
      body: SafeArea(
        child: Column(
          children: [
            // ─── Studio Top Header ───
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
              decoration: BoxDecoration(
                color: appTheme.surface,
                border: Border(
                  bottom: BorderSide(color: appTheme.border),
                ),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 760;
                  final tabBar = Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: appTheme.surfaceHigh,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: appTheme.border),
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildTabButton(
                            label: 'AI Generator',
                            icon: Icons.auto_awesome_rounded,
                            index: 0,
                            currentIndex: state.activeTab,
                            appTheme: appTheme,
                            onTap: () => notifier.setTab(0),
                          ),
                          _buildTabButton(
                            label: 'Clear & Enhance',
                            icon: Icons.auto_fix_high_rounded,
                            index: 1,
                            currentIndex: state.activeTab,
                            appTheme: appTheme,
                            onTap: () => notifier.setTab(1),
                          ),
                          _buildTabButton(
                            label: 'Creative Editor',
                            icon: Icons.tune_rounded,
                            index: 2,
                            currentIndex: state.activeTab,
                            appTheme: appTheme,
                            onTap: () => notifier.setTab(2),
                          ),
                        ],
                      ),
                    ),
                  );

                  final titleBlock = Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const HMonogramLogo(size: 32),
                      const SizedBox(width: AppSpacing.sm),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'HiTech Image Studio',
                            style: (appTheme.isDark ? GoogleFonts.playfairDisplay : GoogleFonts.inter)(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: appTheme.text,
                            ),
                          ),
                          Text(
                            'Generate • Clear & Enhance • Creative Edit',
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              color: appTheme.primary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  );

                  if (compact) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        titleBlock,
                        const SizedBox(height: 12),
                        tabBar,
                      ],
                    );
                  }

                  return Row(
                    children: [
                      titleBlock,
                      const Spacer(),
                      Flexible(child: Align(alignment: Alignment.centerRight, child: tabBar)),
                    ],
                  );
                },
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
    required AppThemeExtension appTheme,
    required VoidCallback onTap,
  }) {
    final isSelected = index == currentIndex;
    final selectedFg = ThemeData.estimateBrightnessForColor(appTheme.primary) == Brightness.dark
        ? Colors.white
        : Colors.black;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? appTheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? selectedFg : appTheme.mutedText,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? selectedFg : appTheme.mutedText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
