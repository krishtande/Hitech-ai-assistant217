import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/shared/widgets/ghost_button.dart';
import 'package:hitech/shared/widgets/glass_card.dart';

class ShortcutsCheatSheetDialog extends StatelessWidget {
  const ShortcutsCheatSheetDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (context) => const ShortcutsCheatSheetDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;
    final subtextColor = isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText;
    final isMac = !kIsWeb && Platform.isMacOS;
    final mod = isMac ? '⌘' : 'Ctrl';

    final shortcuts = [
      _ShortcutItem('New Conversation', '$mod + N', Icons.add_comment_outlined, 'Start fresh chat session'),
      _ShortcutItem('Quick Ask (Sentinel)', isMac ? '⌥ + Space' : 'Ctrl + Space', Icons.bolt_rounded, 'Open floating mini consultation'),
      _ShortcutItem('Toggle Sidebar', '$mod + B', Icons.view_sidebar_outlined, 'Expand or collapse navigation rail'),
      _ShortcutItem('Lock Private Vault', '$mod + L', Icons.shield_outlined, 'Immediately encrypt and lock vault'),
      _ShortcutItem('Voice Consultation', '$mod + M', Icons.mic_none_rounded, 'Toggle neural speech interface'),
      _ShortcutItem('Cycle Assistant Persona', '$mod + P', Icons.psychology_outlined, 'Advisor ↔ Strategist ↔ Operator'),
      _ShortcutItem('Search Conversations', '$mod + K', Icons.search_rounded, 'Jump to search bar or filter chats'),
      _ShortcutItem('Screen-Aware Help', '$mod + Shift + S', Icons.screenshot_monitor_rounded, 'One-shot desktop screen analysis & redaction'),
      _ShortcutItem('Universal Capture', '$mod + Shift + C', Icons.content_paste_go_rounded, 'Clip system clipboard or share text'),
      _ShortcutItem('Open Settings', '$mod + ,', Icons.tune_rounded, 'Preferences, privacy & theme controls'),
      _ShortcutItem('Shortcuts Cheat-Sheet', '$mod + /', Icons.keyboard_outlined, 'Show this command reference'),
      const _ShortcutItem('Dismiss / Cancel', 'Esc', Icons.close_rounded, 'Close modals or stop generation'),
    ];

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xl),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640.0, maxHeight: 600.0),
        child: GlassCard(
          blur: 24.0,
          padding: const EdgeInsets.all(AppSpacing.xl),
          borderRadius: AppRadius.lgBorderRadius,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          width: 36.0,
                          height: 36.0,
                          decoration: BoxDecoration(
                            color: goldColor.withValues(alpha: 0.15),
                            borderRadius: AppRadius.smBorderRadius,
                            border: Border.all(color: goldColor.withValues(alpha: 0.3)),
                          ),
                          child: Icon(Icons.keyboard_outlined, color: goldColor, size: 20.0),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'HITECH KEYBOARD SHORTCUTS',
                                style: GoogleFonts.inter(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.2,
                                  color: goldColor,
                                ),
                              ),
                              Text(
                                'Desktop Keyboard Shortcuts',
                                style: GoogleFonts.playfairDisplay(
                                  fontSize: 18.0,
                                  fontWeight: FontWeight.w700,
                                  color: textColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    color: subtextColor,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Accelerate strategic execution and consultation speed with global and in-app key bindings.',
                style: GoogleFonts.inter(fontSize: 12.5, color: subtextColor),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Shortcuts List
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: shortcuts.length,
                  separatorBuilder: (_, __) => Divider(
                    color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                    height: 1,
                  ),
                  itemBuilder: (context, index) {
                    final item = shortcuts[index];
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8.0),
                      child: Row(
                        children: [
                          Icon(item.icon, size: 18.0, color: goldColor),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  style: GoogleFonts.inter(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: textColor,
                                  ),
                                ),
                                Text(
                                  item.description,
                                  style: GoogleFonts.inter(
                                    fontSize: 11.5,
                                    color: subtextColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
                            decoration: BoxDecoration(
                              color: isDark ? Colors.black45 : Colors.black12,
                              borderRadius: AppRadius.smBorderRadius,
                              border: Border.all(
                                color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                              ),
                            ),
                            child: Text(
                              item.keyCombo,
                              style: GoogleFonts.firaCode(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: goldColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: AppSpacing.lg),
              Align(
                alignment: Alignment.centerRight,
                child: GhostButton(
                  text: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShortcutItem {
  final String title;
  final String keyCombo;
  final IconData icon;
  final String description;

  const _ShortcutItem(this.title, this.keyCombo, this.icon, this.description);
}
