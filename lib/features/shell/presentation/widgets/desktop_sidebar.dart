import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/localization/app_localizations.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/core/theme/theme_provider.dart';
import 'package:hitech/data/repositories/conversation_repository.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';
import 'package:hitech/shared/widgets/luxury_text_field.dart';
import 'package:hitech/shared/widgets/wordmark.dart';

import 'package:hitech/features/briefing/presentation/widgets/notifications_panel.dart';
import 'package:hitech/features/briefing/state/notifications_controller.dart';
import 'package:hitech/features/chat/state/chat_controller.dart';
import 'package:hitech/features/chat/state/conversation_list_controller.dart';
import 'package:hitech/features/vault/state/vault_controller.dart';
import 'package:hitech/models/conversation.dart';
import 'package:hitech/shared/widgets/gold_button.dart';
import 'package:hitech/shared/widgets/geometric_clover_logo.dart';

final desktopSidebarWidthProvider = StateProvider<double>((ref) => 270.0);
final desktopSidebarCollapsedProvider = StateProvider<bool>((ref) => false);

class NavItemData {
  final String label;
  final String route;
  final IconData icon;
  final IconData activeIcon;

  const NavItemData({
    required this.label,
    required this.route,
    required this.icon,
    required this.activeIcon,
  });
}

const List<NavItemData> kNavItems = [
  NavItemData(
    label: 'Briefing',
    route: '/briefing',
    icon: Icons.dashboard_outlined,
    activeIcon: Icons.dashboard_rounded,
  ),
  NavItemData(
    label: 'Markets',
    route: '/markets',
    icon: Icons.candlestick_chart_rounded,
    activeIcon: Icons.candlestick_chart_rounded,
  ),
  NavItemData(
    label: 'Forex Calendar',
    route: '/forex-calendar',
    icon: Icons.show_chart_rounded,
    activeIcon: Icons.show_chart_rounded,
  ),
  NavItemData(
    label: 'Documents',
    route: '/documents',
    icon: Icons.folder_copy_outlined,
    activeIcon: Icons.folder_copy_rounded,
  ),
  NavItemData(
    label: 'Vault',
    route: '/vault',
    icon: Icons.account_balance_wallet_outlined,
    activeIcon: Icons.account_balance_wallet_rounded,
  ),
  NavItemData(
    label: 'Image Studio',
    route: '/image-studio',
    icon: Icons.auto_awesome_outlined,
    activeIcon: Icons.auto_awesome_rounded,
  ),
  NavItemData(
    label: 'Workflows',
    route: '/workflows',
    icon: Icons.shopping_bag_outlined,
    activeIcon: Icons.shopping_bag_rounded,
  ),
  NavItemData(
    label: 'Chat',
    route: '/chat',
    icon: Icons.chat_bubble_outline_rounded,
    activeIcon: Icons.chat_bubble_rounded,
  ),
  NavItemData(
    label: 'Settings',
    route: '/settings',
    icon: Icons.tune_rounded,
    activeIcon: Icons.tune_rounded,
  ),
];

class DesktopSidebar extends ConsumerWidget {
  final String currentRoute;

  const DesktopSidebar({
    super.key,
    required this.currentRoute,
  });

  void _showRenameDialog(BuildContext context, WidgetRef ref, Conversation conv) {
    final textController = TextEditingController(text: conv.title);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.mdBorderRadius,
          side: BorderSide(color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
        ),
        title: Text(
          'Rename Conversation',
          style: GoogleFonts.playfairDisplay(
            fontWeight: FontWeight.w700,
            color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LuxuryTextField(
              controller: textController,
              autofocus: true,
              hintText: 'Enter new title...',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.champagneGold,
              foregroundColor: Colors.black,
            ),
            onPressed: () {
              final newTitle = textController.text.trim();
              if (newTitle.isNotEmpty) {
                ref.read(conversationRepositoryProvider).updateTitle(conv.id, newTitle);
              }
              Navigator.of(ctx).pop();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(themeModeProvider);
    final convList = ref.watch(conversationListControllerProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final width = ref.watch(desktopSidebarWidthProvider);
    final isCollapsed = ref.watch(desktopSidebarCollapsedProvider);

    final appTheme = context.appTheme;
    final bgColor = appTheme.surface;
    final borderColor = appTheme.border;
    final goldColor = appTheme.primary;
    final langCode = ref.watch(settingsControllerProvider.select((s) => s.language));
    final loc = AppLocalizations.of(context, settingCode: langCode);

    const routeLocKeys = <String, String>{
      '/briefing': 'nav_briefing',
      '/forex-calendar': 'nav_forex',
      '/documents': 'nav_documents',
      '/vault': 'nav_vault',
      '/image-studio': 'nav_image_studio',
      '/workflows': 'nav_workflows',
      '/chat': 'nav_chat',
      '/settings': 'nav_settings',
    };

    final actualWidth = isCollapsed ? 74.0 : width;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: AppDurations.fast,
          width: actualWidth,
          margin: isCollapsed
              ? const EdgeInsets.fromLTRB(16.0, 16.0, 6.0, 16.0)
              : EdgeInsets.zero,
          decoration: isCollapsed
              ? BoxDecoration(
                  color: const Color(0xFF141318).withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(28.0),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 1.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.45),
                      blurRadius: 24.0,
                      offset: const Offset(0, 10),
                    ),
                  ],
                )
              : BoxDecoration(
                  color: bgColor,
                  border: Border(
                    right: BorderSide(color: borderColor, width: 1.0),
                  ),
                ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Header Row (Branding & Collapse Toggle)
              Padding(
                padding: isCollapsed
                    ? const EdgeInsets.fromLTRB(0, 20.0, 0, 14.0)
                    : const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.lg, AppSpacing.sm, AppSpacing.sm),
                child: isCollapsed
                    ? const Center(child: GeometricCloverLogo(size: 26.0, color: Colors.white))
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Expanded(
                            child: Wordmark(
                              fontSize: 20.0,
                              monogramSize: 28.0,
                              letterSpacing: 2.2,
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.chevron_left_rounded,
                              size: 20.0,
                              color: goldColor,
                            ),
                            tooltip: 'Collapse Sidebar (Ctrl+B)',
                            onPressed: () {
                              ref.read(desktopSidebarCollapsedProvider.notifier).state = true;
                            },
                          ),
                        ],
                      ),
              ),

              // New Chat Action (Shown when expanded)
              if (!isCollapsed)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                  child: GoldButton(
                    text: loc.tr('chat_new'),
                    icon: Icons.add_rounded,
                    width: double.infinity,
                    height: 40.0,
                    onPressed: () {
                      ref.read(conversationListControllerProvider.notifier).clearSelection();
                      ref.read(chatControllerProvider.notifier).newChat();
                      context.go('/chat');
                    },
                  ),
                ),
              if (!isCollapsed) const SizedBox(height: AppSpacing.sm),

              // Core Navigation Items
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                child: Column(
                  children: kNavItems.map((item) {
                    final isActive = currentRoute.startsWith(item.route);
                    final key = routeLocKeys[item.route];
                    final localizedItem = key == null
                        ? item
                        : NavItemData(
                            label: key == 'nav_briefing' && langCode == 'auto'
                                ? 'Briefing'
                                : loc.tr(key),
                            route: item.route,
                            icon: item.icon,
                            activeIcon: item.activeIcon,
                          );
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: _SidebarItem(
                        data: localizedItem,
                        isActive: isActive,
                        isCollapsed: isCollapsed,
                        onTap: () => context.go(item.route),
                      ),
                    );
                  }).toList(),
                ),
              ),

              const SizedBox(height: AppSpacing.sm),
              Divider(color: borderColor, height: 1),
              const SizedBox(height: AppSpacing.sm),

              // Recent Chats Section (Hidden when collapsed)
              if (!isCollapsed) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'RECENT CHATS',
                        style: GoogleFonts.inter(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                          color: goldColor,
                        ),
                      ),
                      Text(
                        '${convList.conversations.length}',
                        style: GoogleFonts.inter(
                          fontSize: 11.0,
                          fontWeight: FontWeight.w500,
                          color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Expanded(
                  child: convList.conversations.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Text(
                              'No saved chats yet',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                          itemCount: convList.conversations.length,
                          itemBuilder: (context, index) {
                            final conv = convList.conversations[index];
                            final isSelected = currentRoute.startsWith('/chat') &&
                                conv.id == convList.activeConversationId;
                            return _ConversationItem(
                              conv: conv,
                              isSelected: isSelected,
                              onTap: () {
                                ref.read(conversationListControllerProvider.notifier).selectConversation(conv.id);
                                context.go('/chat');
                              },
                              onRename: () => _showRenameDialog(context, ref, conv),
                              onDelete: () {
                                final isCurrentlyActive = convList.activeConversationId == conv.id;
                                ref.read(conversationListControllerProvider.notifier).deleteConversation(conv.id);
                                if (isCurrentlyActive) {
                                  ref.read(chatControllerProvider.notifier).newChat();
                                }
                              },
                              onMoveToVault: () {
                                ref.read(vaultControllerProvider.notifier).moveToVault(conv.id);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Conversation moved to encrypted Private Vault'),
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                ),
              ] else ...[
                const Spacer(),
              ],

              // Bottom Dock Controls & Theme Status
              if (isCollapsed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12.0),
                  child: Column(
                    children: [
                      // Notification Bell with Live Unread Badge
                      Tooltip(
                        message: 'Notifications & Alerts',
                        child: InkWell(
                          onTap: () => NotificationsPanel.show(context),
                          borderRadius: BorderRadius.circular(14.0),
                          child: Container(
                            width: 44.0,
                            height: 44.0,
                            decoration: BoxDecoration(
                              color: Colors.transparent,
                              borderRadius: BorderRadius.circular(14.0),
                            ),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Icon(
                                  Icons.notifications_none_rounded,
                                  color: ref.watch(unreadNotificationsCountProvider) > 0
                                      ? goldColor
                                      : const Color(0xFF94A3B8),
                                  size: 21.0,
                                ),
                                if (ref.watch(unreadNotificationsCountProvider) > 0)
                                  Positioned(
                                    top: 10.0,
                                    right: 12.0,
                                    child: Container(
                                      width: 7.0,
                                      height: 7.0,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: goldColor,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8.0),
                      // Expand chevron toggle (single Settings stays in top icon rail)
                      Tooltip(
                        message: 'Expand Sidebar (Ctrl+B)',
                        child: InkWell(
                          onTap: () {
                            ref.read(desktopSidebarCollapsedProvider.notifier).state = false;
                          },
                          borderRadius: BorderRadius.circular(14.0),
                          child: const SizedBox(
                            width: 44.0,
                            height: 28.0,
                            child: Center(
                              child: Icon(
                                Icons.chevron_right_rounded,
                                color: Color(0xFF64748B),
                                size: 18.0,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: InkWell(
                        onTap: () => context.go('/settings'),
                        borderRadius: AppRadius.mdBorderRadius,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 8.0),
                          decoration: BoxDecoration(
                            color: isDark ? appTheme.surfaceHigh : const Color(0xFFF0F2F8),
                            borderRadius: AppRadius.mdBorderRadius,
                            border: Border.all(color: borderColor, width: 0.8),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 8.0,
                                height: 8.0,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: appTheme.brandGradient,
                                  boxShadow: [
                                    BoxShadow(
                                      color: goldColor.withValues(alpha: 0.5),
                                      blurRadius: 4.0,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  appTheme.themeId.displayName,
                                  style: GoogleFonts.inter(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: appTheme.text,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Icon(Icons.palette_outlined, size: 14.0, color: goldColor),
                            ],
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),

        // Draggable Vertical Divider Handle
        if (!isCollapsed)
          MouseRegion(
            cursor: SystemMouseCursors.resizeColumn,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragUpdate: (details) {
                final current = ref.read(desktopSidebarWidthProvider);
                final updated = (current + details.delta.dx).clamp(210.0, 420.0);
                ref.read(desktopSidebarWidthProvider.notifier).state = updated;
              },
              child: Container(
                width: 6.0,
                color: Colors.transparent,
                alignment: Alignment.center,
                child: Container(
                  width: 1.0,
                  color: borderColor,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SidebarItem extends StatefulWidget {
  final NavItemData data;
  final bool isActive;
  final bool isCollapsed;
  final VoidCallback onTap;

  const _SidebarItem({
    required this.data,
    required this.isActive,
    this.isCollapsed = false,
    required this.onTap,
  });

  @override
  State<_SidebarItem> createState() => _SidebarItemState();
}

class _SidebarItemState extends State<_SidebarItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;

    Color itemBg = Colors.transparent;
    if (widget.isActive) {
      itemBg = isDark
          ? AppColors.champagneGold.withValues(alpha: 0.14)
          : AppColors.champagneGoldDeep.withValues(alpha: 0.12);
    } else if (_isHovered) {
      itemBg = isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurfaceElevated;
    }

    final textColor = widget.isActive
        ? (isDark ? AppColors.ivoryText : AppColors.darkCharcoalText)
        : (isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText);

    if (widget.isCollapsed) {
      final isItemActive = widget.isActive;
      Widget collapsedBtn = AnimatedContainer(
        duration: AppDurations.fast,
        width: 44.0,
        height: 44.0,
        decoration: BoxDecoration(
          color: isItemActive
              ? Colors.white.withValues(alpha: 0.08)
              : (_isHovered ? Colors.white.withValues(alpha: 0.05) : Colors.transparent),
          borderRadius: BorderRadius.circular(14.0),
          border: isItemActive
              ? Border.all(color: Colors.white.withValues(alpha: 0.22), width: 1.0)
              : (_isHovered
                  ? Border.all(color: Colors.white.withValues(alpha: 0.10), width: 1.0)
                  : null),
        ),
        child: Center(
          child: Icon(
            widget.isActive ? widget.data.activeIcon : widget.data.icon,
            size: 20.0,
            color: isItemActive ? Colors.white : const Color(0xFF94A3B8),
          ),
        ),
      );

      return Tooltip(
        message: widget.data.label,
        waitDuration: const Duration(milliseconds: 250),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _isHovered = true),
          onExit: (_) => setState(() => _isHovered = false),
          child: GestureDetector(
            onTap: widget.onTap,
            child: collapsedBtn,
          ),
        ),
      );
    }

    Widget content = AnimatedContainer(
      duration: AppDurations.fast,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 10.0,
      ),
      decoration: BoxDecoration(
        color: itemBg,
        borderRadius: AppRadius.mdBorderRadius,
        border: widget.isActive
            ? Border.all(color: goldColor.withValues(alpha: 0.35), width: 1.0)
            : null,
      ),
      child: Row(
        children: [
          Icon(
            widget.isActive ? widget.data.activeIcon : widget.data.icon,
            size: 20.0,
            color: widget.isActive ? goldColor : textColor,
          ),
          const SizedBox(width: AppSpacing.md),
          Text(
            widget.data.label,
            style: GoogleFonts.inter(
              fontSize: 14.0,
              fontWeight: widget.isActive ? FontWeight.w600 : FontWeight.w400,
              color: textColor,
              letterSpacing: 0.2,
            ),
          ),
          const Spacer(),
          if (widget.isActive)
            Container(
              width: 4.0,
              height: 14.0,
              decoration: BoxDecoration(
                color: goldColor,
                borderRadius: AppRadius.pillBorderRadius,
              ),
            ),
        ],
      ),
    );

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: content,
      ),
    );
  }
}

class _ConversationItem extends StatefulWidget {
  final Conversation conv;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onRename;
  final VoidCallback onDelete;
  final VoidCallback? onMoveToVault;

  const _ConversationItem({
    required this.conv,
    required this.isSelected,
    required this.onTap,
    required this.onRename,
    required this.onDelete,
    this.onMoveToVault,
  });

  @override
  State<_ConversationItem> createState() => _ConversationItemState();
}

class _ConversationItemState extends State<_ConversationItem> {
  bool _isHovered = false;

  void _showContextMenu(BuildContext context, Offset position) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;

    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        position.dx,
        position.dy,
        position.dx + 1,
        position.dy + 1,
      ),
      color: isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.mdBorderRadius,
        side: BorderSide(color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
      ),
      items: [
        PopupMenuItem(
          value: 'rename',
          child: Row(
            children: [
              Icon(Icons.edit_outlined, size: 16.0, color: goldColor),
              const SizedBox(width: AppSpacing.sm),
              const Text('Rename'),
            ],
          ),
        ),
        if (widget.onMoveToVault != null)
          PopupMenuItem(
            value: 'vault',
            child: Row(
              children: [
                Icon(Icons.shield_outlined, size: 16.0, color: goldColor),
                const SizedBox(width: AppSpacing.sm),
                const Text('Move to Vault'),
              ],
            ),
          ),
        const PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              Icon(Icons.delete_outline_rounded, size: 16.0, color: Color(0xFFC62828)),
              SizedBox(width: AppSpacing.sm),
              Text('Delete', style: TextStyle(color: Color(0xFFC62828))),
            ],
          ),
        ),
      ],
    ).then((choice) {
      if (choice == 'rename') widget.onRename();
      if (choice == 'vault') widget.onMoveToVault?.call();
      if (choice == 'delete') widget.onDelete();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;

    Color bg = Colors.transparent;
    if (widget.isSelected) {
      bg = isDark
          ? AppColors.champagneGold.withValues(alpha: 0.12)
          : AppColors.champagneGoldDeep.withValues(alpha: 0.10);
    } else if (_isHovered) {
      bg = isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurfaceElevated;
    }

    final textColor = widget.isSelected
        ? (isDark ? AppColors.ivoryText : AppColors.darkCharcoalText)
        : (isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        onSecondaryTapDown: (details) => _showContextMenu(context, details.globalPosition),
        child: AnimatedContainer(
          duration: AppDurations.fast,
          margin: const EdgeInsets.only(bottom: 2.0),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 8.0),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(8.0),
            border: widget.isSelected
                ? Border.all(color: goldColor.withValues(alpha: 0.3), width: 0.8)
                : null,
          ),
          child: Row(
            children: [
              Icon(
                Icons.chat_bubble_outline_rounded,
                size: 14.0,
                color: widget.isSelected ? goldColor : textColor.withValues(alpha: 0.6),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  widget.conv.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: widget.isSelected ? FontWeight.w600 : FontWeight.w400,
                    color: textColor,
                  ),
                ),
              ),
              if (_isHovered || widget.isSelected) ...[
                if (widget.onMoveToVault != null)
                  Tooltip(
                    message: 'Move to Private Vault',
                    child: GestureDetector(
                      onTap: widget.onMoveToVault,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 4.0),
                        child: Icon(Icons.shield_outlined, size: 13.5, color: goldColor),
                      ),
                    ),
                  ),
                GestureDetector(
                  onTap: widget.onDelete,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 4.0),
                    child: Icon(
                      Icons.close_rounded,
                      size: 14.0,
                      color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
