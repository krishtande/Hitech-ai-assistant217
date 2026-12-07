import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hitech/core/constants/motion_helper.dart';
import 'package:hitech/core/localization/app_localizations.dart';
import 'package:hitech/core/network/backend_health_controller.dart';
import 'package:hitech/core/network/offline_banner.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/briefing/presentation/widgets/notifications_panel.dart';
import 'package:hitech/features/briefing/state/notifications_controller.dart';
import 'package:hitech/features/image_studio/services/image_generator_service.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';

/// Design tokens inspired by the Obsidian Glassmorphism reference
class ObsidianThemeTokens {
  static const Color background = Color(0xFF0D0F15);
  static const Color surfaceDark = Color(0xFF141722);
  static const Color glassSurface = Color(0x331E2333);
  static const Color glassBorder = Color(0x1FFFFFFF);
  static const Color accentOrange = Color(0xFFFF6E1A);
  static const Color accentAmber = Color(0xFFFF9E2C);
  static const Color textPrimary = Color(0xFFF3F4F6);
  static const Color textSecondary = Color(0xFF8E95A5);
  static const Color activePillBg = Color(0x24FFFFFF);
}

class NavItemInfo {
  final String label;
  final String route;
  final IconData icon;

  const NavItemInfo({
    required this.label,
    required this.route,
    required this.icon,
  });
}

class AppShell extends ConsumerStatefulWidget {
  final GoRouterState? state;
  final Widget? child;

  const AppShell({
    super.key,
    this.state,
    this.child,
  });

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      final url = ref.read(settingsControllerProvider).backendUrl;
      ImageGeneratorService.setBackendUrl(url);
      ref.read(backendHealthProvider.notifier).checkHealth(overrideUrl: url);
    });
  }

  final List<({String key, String label, String route, IconData icon})> _localizedNavDefs = const [
    (key: 'nav_briefing', label: 'Dashboard', route: '/briefing', icon: Icons.grid_view_rounded),
    (key: 'nav_chat', label: 'AI Chat', route: '/chat', icon: Icons.chat_bubble_outline_rounded),
    (key: 'nav_documents', label: 'Documents', route: '/documents', icon: Icons.folder_copy_outlined),
    (key: 'nav_markets', label: 'Markets', route: '/markets', icon: Icons.candlestick_chart_rounded),
    (key: 'nav_forex', label: 'Forex Calendar', route: '/forex-calendar', icon: Icons.show_chart_rounded),
    (key: 'nav_vault', label: 'Vault', route: '/vault', icon: Icons.account_balance_wallet_outlined),
    (key: 'nav_image_studio', label: 'Image Studio', route: '/image-studio', icon: Icons.auto_awesome_rounded),
    (key: 'nav_workflows', label: 'Workflows', route: '/workflows', icon: Icons.all_inclusive_rounded),
    (key: 'nav_settings', label: 'Settings', route: '/settings', icon: Icons.settings_outlined),
  ];

  int _getSelectedIndex(String currentPath) {
    for (int i = 0; i < _localizedNavDefs.length; i++) {
      if (currentPath.startsWith(_localizedNavDefs[i].route)) {
        return i;
      }
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String>(
      settingsControllerProvider.select((s) => s.backendUrl),
      (prev, next) {
        if (prev != next) {
          ImageGeneratorService.setBackendUrl(next);
          ref.read(backendHealthProvider.notifier).checkHealth(overrideUrl: next);
        }
      },
    );

    final size = MediaQuery.of(context).size;
    final appTheme = context.appTheme;
    final currentPath = widget.state?.uri.path ?? '/briefing';
    final selectedIndex = _getSelectedIndex(currentPath);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final reduced = MotionHelper.isReduced(context, ref);
    final langCode = ref.watch(settingsControllerProvider.select((s) => s.language));
    final loc = AppLocalizations.of(context, settingCode: langCode);
    final localizedNavItems = _localizedNavDefs
        .map((d) => NavItemInfo(label: loc.tr(d.key), route: d.route, icon: d.icon))
        .toList();

    final orbPrimary = appTheme.orbColors.isNotEmpty ? appTheme.orbColors.first : appTheme.primary;
    final orbSecondary = appTheme.orbColors.length > 1 ? appTheme.orbColors[1] : appTheme.secondary;

    return Scaffold(
      backgroundColor: appTheme.bg,
      body: Stack(
        children: [
          // 1. Dynamic Theme Ambient Radial Glow (only in Dark mode with Reduce Motion off)
          if (!reduced && appTheme.isDark) ...[
            Positioned(
              top: size.height * 0.08,
              left: size.width * 0.32,
              child: RepaintBoundary(
                child: Container(
                  width: 580,
                  height: 580,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        orbPrimary.withValues(alpha: appTheme.isDark ? 0.18 : 0.12),
                        orbSecondary.withValues(alpha: 0.05),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.5, 1.0],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -60,
              right: size.width * 0.08,
              child: RepaintBoundary(
                child: Container(
                  width: 420,
                  height: 420,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        orbSecondary.withValues(alpha: appTheme.isDark ? 0.14 : 0.08),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.75],
                    ),
                  ),
                ),
              ),
            ),
          ],

          // 2. Main Page Layout (Responsive Mobile Bottom Bar vs Desktop Sidebar)
          SafeArea(
            child: size.width < 680
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(8.0, 8.0, 8.0, 6.0),
                    child: Column(
                      children: [
                        const OfflineStatusBanner(),
                        Expanded(
                          child: widget.child ?? _buildDefaultGlassDashboard(context),
                        ),
                        const SizedBox(height: 8),
                        _buildMobileBottomNav(context, selectedIndex, appTheme, localizedNavItems),
                      ],
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Floating Left Navigation Sidebar Dock
                        _buildFloatingSidebar(context, selectedIndex, unreadCount, appTheme, localizedNavItems),
                        const SizedBox(width: 20),

                        // Website Main Content Canvas
                        Expanded(
                          child: Column(
                            children: [
                              const OfflineStatusBanner(),
                              Expanded(
                                child: widget.child ?? _buildDefaultGlassDashboard(context),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  /// Compact horizontally scrollable glass pill nav bar for mobile viewports
  Widget _buildMobileBottomNav(
    BuildContext context,
    int selectedIndex,
    AppThemeExtension appTheme,
    List<NavItemInfo> navItems,
  ) {
    final reduced = MotionHelper.isReduced(context, ref);
    return ObsidianGlassCard(
      height: 60,
      borderRadius: BorderRadius.circular(24),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: navItems.asMap().entries.map((entry) {
          final index = entry.key;
          final item = entry.value;
          final isSelected = selectedIndex == index;
          return Tooltip(
            message: item.label,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => context.go(item.route),
              child: AnimatedContainer(
                duration: MotionHelper.duration(reduced, const Duration(milliseconds: 200)),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: isSelected
                      ? appTheme.primary.withValues(alpha: 0.16)
                      : Colors.transparent,
                  border: isSelected
                      ? Border.all(
                          color: appTheme.primary.withValues(alpha: 0.45),
                          width: 1,
                        )
                      : null,
                ),
                child: Icon(
                  item.icon,
                  size: 20,
                  color: isSelected ? appTheme.primary : appTheme.mutedText,
                ),
              ),
            ),
          );
        }).toList(),
        ),
      ),
    );
  }

  /// Responsive Sidebar: crisp labeled navigation on wide desktop (>=1080px),
  /// compact icon rail on tablet/small desktop (680-1079px).
  Widget _buildFloatingSidebar(
    BuildContext context,
    int selectedIndex,
    int unreadCount,
    AppThemeExtension appTheme,
    List<NavItemInfo> navItems,
  ) {
    final reduced = MotionHelper.isReduced(context, ref);
    final isExpandedDesktop = MediaQuery.of(context).size.width >= 1080;

    return ObsidianGlassCard(
      width: isExpandedDesktop ? 212 : 76,
      borderRadius: BorderRadius.circular(appTheme.isDark ? 28 : 20),
      padding: EdgeInsets.symmetric(
        vertical: 18,
        horizontal: isExpandedDesktop ? 12 : 10,
      ),
      child: Column(
        crossAxisAlignment:
            isExpandedDesktop ? CrossAxisAlignment.stretch : CrossAxisAlignment.center,
        children: [
          // Brand Header
          if (isExpandedDesktop)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      color: appTheme.primary.withValues(alpha: 0.12),
                      border: Border.all(
                        color: appTheme.primary.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Icon(
                      Icons.auto_awesome_mosaic_rounded,
                      color: appTheme.primary,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'HiTech',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                        color: appTheme.text,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: appTheme.primary.withValues(alpha: 0.12),
                border: Border.all(
                  color: appTheme.primary.withValues(alpha: 0.30),
                  width: 1,
                ),
              ),
              child: Icon(
                Icons.auto_awesome_mosaic_rounded,
                color: appTheme.primary,
                size: 22,
              ),
            ),
          SizedBox(height: isExpandedDesktop ? 18 : 26),

          // Navigation Items
          Expanded(
            child: ListView.separated(
              itemCount: navItems.length,
              separatorBuilder: (_, __) => SizedBox(height: isExpandedDesktop ? 6 : 12),
              itemBuilder: (context, index) {
                final item = navItems[index];
                final isSelected = selectedIndex == index;
                final tileRadius = BorderRadius.circular(isExpandedDesktop ? 12 : 18);

                if (isExpandedDesktop) {
                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: tileRadius,
                      onTap: () => context.go(item.route),
                      child: AnimatedContainer(
                        duration: MotionHelper.duration(reduced, const Duration(milliseconds: 180)),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          borderRadius: tileRadius,
                          color: isSelected
                              ? appTheme.primary.withValues(alpha: appTheme.isDark ? 0.18 : 0.10)
                              : Colors.transparent,
                          border: Border.all(
                            color: isSelected
                                ? appTheme.primary.withValues(alpha: appTheme.isDark ? 0.40 : 0.22)
                                : Colors.transparent,
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              item.icon,
                              size: 19,
                              color: isSelected ? appTheme.primary : appTheme.mutedText,
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 13.5,
                                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                  color: isSelected ? appTheme.primary : appTheme.text,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                return Tooltip(
                  message: item.label,
                  child: InkWell(
                    borderRadius: tileRadius,
                    onTap: () => context.go(item.route),
                    child: AnimatedContainer(
                      duration: MotionHelper.duration(reduced, const Duration(milliseconds: 200)),
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        borderRadius: tileRadius,
                        color: isSelected
                            ? appTheme.primary.withValues(alpha: 0.16)
                            : Colors.transparent,
                        border: Border.all(
                          color: isSelected
                              ? appTheme.primary.withValues(alpha: 0.40)
                              : Colors.transparent,
                          width: 1,
                        ),
                      ),
                      child: Icon(
                        item.icon,
                        size: 22,
                        color: isSelected ? appTheme.primary : appTheme.mutedText,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Notification Alerts button
          if (isExpandedDesktop)
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => NotificationsPanel.show(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: appTheme.surfaceHigh.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: appTheme.border),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.notifications_none_rounded,
                        color: unreadCount > 0 ? appTheme.primary : appTheme.mutedText,
                        size: 19,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Alerts',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: appTheme.text,
                          ),
                        ),
                      ),
                      if (unreadCount > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            color: appTheme.primary,
                          ),
                          child: Text(
                            unreadCount > 9 ? '9+' : '$unreadCount',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: appTheme.primary.computeLuminance() > 0.45
                                  ? Colors.black
                                  : Colors.white,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            )
          else
            Tooltip(
              message: unreadCount > 0
                  ? 'Notifications ($unreadCount unread)'
                  : 'Notifications',
              child: Stack(
                children: [
                  IconButton(
                    onPressed: () => NotificationsPanel.show(context),
                    icon: Icon(
                      Icons.notifications_none_rounded,
                      color: unreadCount > 0 ? appTheme.primary : appTheme.mutedText,
                      size: 22,
                    ),
                  ),
                  if (unreadCount > 0)
                    Positioned(
                      right: 8,
                      top: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          color: appTheme.primary,
                        ),
                        child: Text(
                          unreadCount > 9 ? '9+' : '$unreadCount',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: appTheme.primary.computeLuminance() > 0.45
                                ? Colors.black
                                : Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// Default Dashboard Canvas (Channel Analytics completely removed)
  Widget _buildDefaultGlassDashboard(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top Header Bar
        _buildHeader(context),
        const SizedBox(height: 20),

        // Main Content Area
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Row: Featured Hero Banner + Active Status Cards
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Large Hero Glass Card
                    Expanded(
                      flex: 6,
                      child: _buildHeroGlassCard(context),
                    ),
                    const SizedBox(width: 20),

                    // Side Cards: Status & Volume
                    Expanded(
                      flex: 4,
                      child: Column(
                        children: [
                          _buildActiveOverviewCard(),
                          const SizedBox(height: 20),
                          _buildVolumeStatsCard(),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Bottom Section: Active Projects (Frosted Glass Table)
                _buildRecentProjectsSection(context),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'HiTech',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: ObsidianThemeTokens.textPrimary,
                letterSpacing: -0.5,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'Personal AI & Daily Workflows',
              style: TextStyle(
                fontSize: 13,
                color: ObsidianThemeTokens.textSecondary,
              ),
            ),
          ],
        ),
        const Spacer(),

        // Header Actions Capsule
        ObsidianGlassCard(
          borderRadius: BorderRadius.circular(22),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              IconButton(
                constraints: const BoxConstraints(),
                padding: const EdgeInsets.all(8),
                onPressed: () => context.go('/chat'),
                icon: const Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 20,
                  color: ObsidianThemeTokens.textSecondary,
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                constraints: const BoxConstraints(),
                padding: const EdgeInsets.all(8),
                onPressed: () {},
                icon: const Icon(
                  Icons.search_rounded,
                  size: 20,
                  color: ObsidianThemeTokens.textSecondary,
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: ObsidianThemeTokens.accentOrange.withValues(alpha: 0.8),
                    width: 1.5,
                  ),
                  color: Colors.white10,
                ),
                child: const Icon(
                  Icons.person_rounded,
                  size: 20,
                  color: ObsidianThemeTokens.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHeroGlassCard(BuildContext context) {
    return ObsidianGlassCard(
      borderRadius: BorderRadius.circular(28),
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Text(
              'HiTech AI Workspace',
              style: TextStyle(
                fontSize: 12,
                color: ObsidianThemeTokens.accentAmber,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Optimize\nYour Workflow',
            style: TextStyle(
              fontSize: 38,
              fontWeight: FontWeight.w700,
              height: 1.15,
              color: ObsidianThemeTokens.textPrimary,
              letterSpacing: -1,
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => context.go('/chat'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              elevation: 0,
            ),
            child: const Text(
              'Launch Assistant',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
          ),
          const SizedBox(height: 44),

          // Translucent Pill Stats Bar inside Hero (photo style)
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.12),
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildPillMetric('76k', 'Tokens', Colors.blueAccent),
                    _buildDivider(),
                    _buildPillMetric('1.5m', 'Queries', Colors.purpleAccent),
                    _buildDivider(),
                    _buildPillMetric('\$3.6k', 'Compute', Colors.greenAccent),
                    _buildDivider(),
                    _buildPillMetric('47', 'Pipelines', Colors.orangeAccent),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPillMetric(String value, String label, Color dotColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: ObsidianThemeTokens.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(shape: BoxShape.circle, color: dotColor),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: ObsidianThemeTokens.textSecondary,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDivider() {
    return Container(
      width: 1,
      height: 32,
      color: Colors.white.withValues(alpha: 0.1),
    );
  }

  Widget _buildActiveOverviewCard() {
    return ObsidianGlassCard(
      borderRadius: BorderRadius.circular(24),
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Live Execution Pipeline',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: ObsidianThemeTokens.textSecondary,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black45,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.1),
                    width: 1,
                  ),
                ),
                child: const Text(
                  '59 Online',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: ObsidianThemeTokens.accentAmber,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 64,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(14, (i) {
                final height = 20.0 + ((i * 13) % 44);
                return Container(
                  width: 6,
                  height: height,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        ObsidianThemeTokens.accentOrange.withValues(alpha: 0.3),
                        ObsidianThemeTokens.accentAmber,
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVolumeStatsCard() {
    return ObsidianGlassCard(
      borderRadius: BorderRadius.circular(24),
      padding: const EdgeInsets.all(22),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'System Throughput',
                style: TextStyle(
                  fontSize: 13,
                  color: ObsidianThemeTokens.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                '\$ 586',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: ObsidianThemeTokens.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(
                    Icons.arrow_upward_rounded,
                    size: 14,
                    color: Colors.greenAccent,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '+14% this month',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.greenAccent.shade200,
                    ),
                  ),
                ],
              ),
            ],
          ),
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: Colors.white.withValues(alpha: 0.05),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.1),
                width: 1,
              ),
            ),
            child: const Icon(
              Icons.blur_on_rounded,
              size: 30,
              color: ObsidianThemeTokens.accentOrange,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentProjectsSection(BuildContext context) {
    return ObsidianGlassCard(
      borderRadius: BorderRadius.circular(28),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Active Workspace Modules',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: ObsidianThemeTokens.textPrimary,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: Colors.white.withValues(alpha: 0.05),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 1,
                  ),
                ),
                child: const Row(
                  children: [
                    Text(
                      'Filter',
                      style: TextStyle(
                        fontSize: 12,
                        color: ObsidianThemeTokens.textSecondary,
                      ),
                    ),
                    SizedBox(width: 4),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: ObsidianThemeTokens.textSecondary,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _buildProjectRow(
            title: 'Neural Core Model Generation',
            subtitle: 'AI Pipeline Engine',
            time: '12m ago',
            tag: 'Completed',
            tagColor: Colors.greenAccent,
          ),
          const SizedBox(height: 12),
          _buildProjectRow(
            title: 'Cloud Vector Storage Synchronization',
            subtitle: 'Database Sync',
            time: '45m ago',
            tag: 'In Progress',
            tagColor: ObsidianThemeTokens.accentAmber,
          ),
          const SizedBox(height: 12),
          _buildProjectRow(
            title: 'Modern Obsidian Glass Interface',
            subtitle: 'UI/UX Design Engine',
            time: 'Just now',
            tag: 'Live',
            tagColor: Colors.blueAccent,
          ),
        ],
      ),
    );
  }

  Widget _buildProjectRow({
    required String title,
    required String subtitle,
    required String time,
    required String tag,
    required Color tagColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.05),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: Colors.white.withValues(alpha: 0.06),
            ),
            child: const Icon(
              Icons.flash_on_rounded,
              color: ObsidianThemeTokens.accentOrange,
              size: 20,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: ObsidianThemeTokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: ObsidianThemeTokens.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: tagColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              tag,
              style: TextStyle(
                fontSize: 11,
                color: tagColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Text(
            time,
            style: const TextStyle(
              fontSize: 12,
              color: ObsidianThemeTokens.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Reusable Glass Card with Specular Border & Blur
class ObsidianGlassCard extends StatelessWidget {
  final Widget child;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry? padding;
  final BorderRadiusGeometry borderRadius;

  const ObsidianGlassCard({
    super.key,
    required this.child,
    this.width,
    this.height,
    this.padding,
    this.borderRadius = const BorderRadius.all(Radius.circular(24)),
  });

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final reduced = MotionHelper.isReduced(context);
    final surface = Container(
      width: width,
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        color: !appTheme.isDark
            ? appTheme.surface
            : (reduced ? appTheme.surface : appTheme.glassFill),
        borderRadius: borderRadius,
        border: Border.all(
          color: appTheme.border,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: appTheme.isDark ? 0.30 : 0.04),
            blurRadius: !appTheme.isDark || reduced ? 12 : 24,
            offset: Offset(0, appTheme.isDark ? 8 : 3),
          ),
        ],
      ),
      child: child,
    );

    return ClipRRect(
      borderRadius: borderRadius,
      child: (reduced || !appTheme.isDark)
          ? surface
          : BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: surface,
            ),
    );
  }
}
