import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/briefing/models/briefing_interactive_models.dart';
import 'package:hitech/features/briefing/state/notifications_controller.dart';

/// Interactive Notifications Drawer / Sheet with Read & Unread tracking.
class NotificationsPanel extends ConsumerWidget {
  const NotificationsPanel({super.key});

  static Future<void> show(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final appTheme = context.appTheme;

    if (width >= 720) {
      return showGeneralDialog<void>(
        context: context,
        barrierDismissible: true,
        barrierLabel: 'Notifications',
        barrierColor: Colors.black.withValues(alpha: 0.45),
        transitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (ctx, _, __) {
          return Align(
            alignment: Alignment.centerRight,
            child: Material(
              color: Colors.transparent,
              child: Container(
                width: 400.0,
                height: double.infinity,
                decoration: BoxDecoration(
                  color: appTheme.surface,
                  border: Border(left: BorderSide(color: appTheme.border)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 28.0,
                    ),
                  ],
                ),
                child: const NotificationsPanel(),
              ),
            ),
          );
        },
        transitionBuilder: (_, anim, __, child) {
          final offset = Tween<Offset>(
            begin: const Offset(1.0, 0.0),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic));
          return SlideTransition(position: offset, child: child);
        },
      );
    }

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: appTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24.0)),
        side: BorderSide(color: appTheme.border),
      ),
      builder: (_) => const SizedBox(height: 520.0, child: NotificationsPanel()),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appTheme = context.appTheme;
    final state = ref.watch(notificationsControllerProvider);
    final notifier = ref.read(notificationsControllerProvider.notifier);
    final items = state.visibleItems;
    final chipTextSelected = appTheme.primary.computeLuminance() > 0.45
        ? const Color(0xFF0A0A0C)
        : Colors.white;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20.0, 18.0, 20.0, 18.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.notifications_active_outlined, color: appTheme.primary, size: 22.0),
                const SizedBox(width: 10.0),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Intelligence Alerts',
                        style: GoogleFonts.inter(
                          fontSize: 17.5,
                          fontWeight: FontWeight.w800,
                          color: appTheme.text,
                        ),
                      ),
                      Text(
                        '${state.unreadCount} unread notifications',
                        style: GoogleFonts.inter(fontSize: 12.0, color: appTheme.mutedText),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: appTheme.mutedText),
                ),
              ],
            ),
            const SizedBox(height: 12.0),

            // Filter + Mark all read row
            Wrap(
              spacing: 8.0,
              runSpacing: 8.0,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final filter in ['All', 'Unread'])
                  ChoiceChip(
                    label: Text(
                      filter == 'Unread' ? 'Unread (${state.unreadCount})' : 'All',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: state.filter == filter ? chipTextSelected : appTheme.text,
                      ),
                    ),
                    selected: state.filter == filter,
                    selectedColor: appTheme.primary,
                    backgroundColor: appTheme.surfaceHigh,
                    side: BorderSide(color: appTheme.border),
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => notifier.setFilter(filter),
                  ),
                TextButton(
                  onPressed: state.unreadCount > 0 ? () => notifier.markAllRead() : null,
                  child: Text(
                    'Mark all read',
                    style: GoogleFonts.inter(
                      fontSize: 12.0,
                      fontWeight: FontWeight.w700,
                      color: appTheme.primary,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: state.items.any((n) => n.isRead)
                      ? () => notifier.clearRead()
                      : null,
                  child: Text(
                    'Clear read',
                    style: GoogleFonts.inter(
                      fontSize: 12.0,
                      color: appTheme.mutedText,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12.0),
            Divider(color: appTheme.border, height: 1.0),
            const SizedBox(height: 12.0),

            Expanded(
              child: items.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.notifications_off_outlined,
                              size: 36.0, color: appTheme.mutedText),
                          const SizedBox(height: 10.0),
                          Text(
                            state.filter == 'Unread'
                                ? 'You are all caught up!'
                                : 'No notifications yet',
                            style: GoogleFonts.inter(
                              fontSize: 13.5,
                              color: appTheme.mutedText,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10.0),
                      itemBuilder: (context, idx) {
                        final notif = items[idx];
                        return _notificationTile(context, notif, appTheme, notifier);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _notificationTile(
    BuildContext context,
    BriefingNotificationItem notif,
    AppThemeExtension appTheme,
    NotificationsController notifier,
  ) {
    final Color catColor;
    final IconData catIcon;
    switch (notif.category) {
      case 'Signal':
        catColor = appTheme.primary;
        catIcon = Icons.bolt_rounded;
        break;
      case 'Task':
        catColor = appTheme.warning;
        catIcon = Icons.check_circle_outline_rounded;
        break;
      case 'Vault':
        catColor = appTheme.success;
        catIcon = Icons.verified_user_outlined;
        break;
      default:
        catColor = appTheme.secondary;
        catIcon = Icons.info_outline_rounded;
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          notifier.markRead(notif.id);
          final target = notif.routeTarget;
          if (target != null && target.isNotEmpty) {
            Navigator.of(context).pop();
            context.go(target);
          }
        },
        borderRadius: BorderRadius.circular(14.0),
        child: Container(
          padding: const EdgeInsets.all(14.0),
          decoration: BoxDecoration(
            color: notif.isRead
                ? appTheme.surfaceHigh.withValues(alpha: 0.45)
                : appTheme.primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14.0),
            border: Border.all(
              color: notif.isRead
                  ? appTheme.border.withValues(alpha: 0.6)
                  : appTheme.primary.withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34.0,
                height: 34.0,
                decoration: BoxDecoration(
                  color: catColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10.0),
                ),
                child: Icon(catIcon, color: catColor, size: 18.0),
              ),
              const SizedBox(width: 12.0),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (!notif.isRead)
                          Container(
                            width: 7.0,
                            height: 7.0,
                            margin: const EdgeInsets.only(right: 6.0),
                            decoration: BoxDecoration(
                              color: appTheme.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        Expanded(
                          child: Text(
                            notif.title,
                            style: GoogleFonts.inter(
                              fontSize: 13.0,
                              fontWeight: notif.isRead ? FontWeight.w600 : FontWeight.w700,
                              color: appTheme.text,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4.0),
                    Text(
                      notif.body,
                      style: GoogleFonts.inter(
                        fontSize: 12.0,
                        height: 1.4,
                        color: appTheme.mutedText,
                      ),
                    ),
                    const SizedBox(height: 6.0),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${notif.category} · ${notif.timeAgo}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 11.0,
                              color: appTheme.mutedText.withValues(alpha: 0.8),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8.0),
                        InkWell(
                          onTap: () => notifier.toggleRead(notif.id),
                          child: Text(
                            notif.isRead ? 'Mark unread' : 'Mark read',
                            style: GoogleFonts.inter(
                              fontSize: 11.0,
                              fontWeight: FontWeight.w600,
                              color: appTheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

