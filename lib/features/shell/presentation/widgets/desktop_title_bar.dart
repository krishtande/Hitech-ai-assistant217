import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:window_manager/window_manager.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/desktop/desktop_service.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/core/theme/theme_provider.dart';
import 'package:hitech/shared/widgets/h_monogram_logo.dart';

/// Luxury custom title bar for desktop platforms with drag area and controls
class DesktopTitleBar extends ConsumerWidget {
  final VoidCallback? onQuickAskTap;
  final VoidCallback? onShortcutsTap;

  const DesktopTitleBar({
    super.key,
    this.onQuickAskTap,
    this.onShortcutsTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!DesktopService.isDesktop) {
      return const SizedBox.shrink();
    }

    final appTheme = context.appTheme;
    final isDark = appTheme.isDark;
    final goldColor = appTheme.primary;
    final borderColor = appTheme.border;
    final bgColor = appTheme.surface;

    return Container(
      height: 38.0,
      decoration: BoxDecoration(
        color: bgColor,
        border: Border(
          bottom: BorderSide(color: borderColor, width: 1.0),
        ),
      ),
      child: Row(
        children: [
          // Branding Header
          Padding(
            padding: const EdgeInsets.only(left: AppSpacing.md, right: AppSpacing.sm),
            child: Row(
              children: [
                const HMonogramLogo(size: 18.0, showGlow: false),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'HITECH',
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2.0,
                    color: goldColor,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Container(
                  width: 1.0,
                  height: 12.0,
                  color: borderColor,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'Personal AI Workspace',
                  style: GoogleFonts.inter(
                    fontSize: 11.0,
                    fontWeight: FontWeight.w400,
                    color: appTheme.mutedText,
                  ),
                ),
              ],
            ),
          ),

          // Central Draggable Area
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onDoubleTap: () => DesktopService.instance.toggleMaximizeWindow(),
              child: const DragToMoveArea(
                child: SizedBox(
                  height: double.infinity,
                  width: double.infinity,
                ),
              ),
            ),
          ),

          // Utility Actions & Window Controls
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Quick Ask Trigger
              _TitleBarIconButton(
                icon: Icons.bolt_rounded,
                tooltip: 'Quick Ask (Ctrl+Space)',
                iconColor: goldColor,
                onTap: onQuickAskTap,
              ),

              // Keyboard Shortcuts Helper
              _TitleBarIconButton(
                icon: Icons.keyboard_outlined,
                tooltip: 'Shortcuts Cheat-Sheet (Ctrl+/)',
                iconColor: appTheme.mutedText,
                onTap: onShortcutsTap,
              ),

              // Theme Quick Toggle
              _TitleBarIconButton(
                icon: isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
                iconColor: appTheme.mutedText,
                onTap: () => ref.read(themeModeProvider.notifier).toggleTheme(),
              ),

              const SizedBox(width: 4.0),
              Container(width: 1.0, height: 16.0, color: borderColor),
              const SizedBox(width: 4.0),

              // Window Minimize
              _TitleBarIconButton(
                icon: Icons.remove_rounded,
                tooltip: 'Minimize',
                iconColor: appTheme.text,
                onTap: () => DesktopService.instance.minimizeWindow(),
              ),

              // Window Maximize / Restore
              _TitleBarIconButton(
                icon: DesktopService.instance.isMaximized
                    ? Icons.filter_none_rounded
                    : Icons.crop_square_rounded,
                iconSize: 13.0,
                tooltip: DesktopService.instance.isMaximized ? 'Restore' : 'Maximize',
                iconColor: appTheme.text,
                onTap: () => DesktopService.instance.toggleMaximizeWindow(),
              ),

              // Window Close
              _TitleBarIconButton(
                icon: Icons.close_rounded,
                tooltip: 'Close',
                isCloseButton: true,
                iconColor: appTheme.text,
                onTap: () => DesktopService.instance.closeWindow(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TitleBarIconButton extends StatefulWidget {
  final IconData icon;
  final String tooltip;
  final Color iconColor;
  final double iconSize;
  final bool isCloseButton;
  final VoidCallback? onTap;

  const _TitleBarIconButton({
    required this.icon,
    required this.tooltip,
    required this.iconColor,
    this.iconSize = 15.0,
    this.isCloseButton = false,
    this.onTap,
  });

  @override
  State<_TitleBarIconButton> createState() => _TitleBarIconButtonState();
}

class _TitleBarIconButtonState extends State<_TitleBarIconButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    Color bg = Colors.transparent;
    Color iconColor = widget.iconColor;

    if (_isHovered) {
      if (widget.isCloseButton) {
        bg = const Color(0xFFC62828);
        iconColor = Colors.white;
      } else {
        bg = Theme.of(context).brightness == Brightness.dark
            ? Colors.white.withValues(alpha: 0.10)
            : Colors.black.withValues(alpha: 0.08);
      }
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: Tooltip(
        message: widget.tooltip,
        waitDuration: const Duration(milliseconds: 400),
        child: GestureDetector(
          onTap: widget.onTap,
          child: Container(
            width: widget.isCloseButton ? 44.0 : 36.0,
            height: 38.0,
            color: bg,
            alignment: Alignment.center,
            child: Icon(
              widget.icon,
              size: widget.iconSize,
              color: iconColor,
            ),
          ),
        ),
      ),
    );
  }
}
