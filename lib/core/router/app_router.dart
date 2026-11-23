import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/features/splash/presentation/splash_screen.dart';
import 'package:hitech/features/shell/presentation/app_shell.dart';
import 'package:hitech/features/chat/presentation/chat_screen.dart';
import 'package:hitech/features/briefing/presentation/briefing_screen.dart';
import 'package:hitech/features/briefing/presentation/forex_calendar_screen.dart';
import 'package:hitech/features/memory/presentation/memory_screen.dart';
import 'package:hitech/features/vault/presentation/vault_screen.dart';
import 'package:hitech/features/workflows/presentation/workflows_screen.dart';
import 'package:hitech/features/settings/presentation/settings_screen.dart';
import 'package:hitech/features/aurora/presentation/aurora_screen.dart';
import 'package:hitech/features/image_studio/presentation/image_studio_screen.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');
final GlobalKey<NavigatorState> _shellNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'shell');

/// Luxury page transition with smooth fade and subtle vertical slide
CustomTransitionPage<T> _buildLuxuryTransitionPage<T>({
  required BuildContext context,
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<T>(
    key: state.pageKey,
    child: child,
    transitionDuration: AppDurations.page,
    reverseTransitionDuration: AppDurations.page,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curvedAnimation = CurvedAnimation(
        parent: animation,
        curve: Curves.easeInOutCubic,
      );

      final slideTween = Tween<Offset>(
        begin: const Offset(0.0, 0.04),
        end: Offset.zero,
      ).animate(curvedAnimation);

      return FadeTransition(
        opacity: curvedAnimation,
        child: SlideTransition(
          position: slideTween,
          child: child,
        ),
      );
    },
  );
}

final GoRouter appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/',
  routes: [
    // Splash Route (Standalone, without Shell)
    GoRoute(
      path: '/',
      builder: (context, state) => const SplashScreen(),
    ),
    // Responsive App Shell Route
    ShellRoute(
      navigatorKey: _shellNavigatorKey,
      builder: (context, state, child) {
        return AppShell(state: state, child: child);
      },
      routes: [
        GoRoute(
          path: '/briefing',
          pageBuilder: (context, state) => _buildLuxuryTransitionPage(
            context: context,
            state: state,
            child: const BriefingScreen(),
          ),
        ),
        GoRoute(
          path: '/chat',
          pageBuilder: (context, state) => _buildLuxuryTransitionPage(
            context: context,
            state: state,
            child: const ChatScreen(),
          ),
        ),
        GoRoute(
          path: '/forex-calendar',
          pageBuilder: (context, state) => _buildLuxuryTransitionPage(
            context: context,
            state: state,
            child: const ForexCalendarScreen(),
          ),
        ),
        GoRoute(
          path: '/memory',
          pageBuilder: (context, state) => _buildLuxuryTransitionPage(
            context: context,
            state: state,
            child: const MemoryScreen(),
          ),
        ),
        GoRoute(
          path: '/vault',
          pageBuilder: (context, state) => _buildLuxuryTransitionPage(
            context: context,
            state: state,
            child: const VaultScreen(),
          ),
        ),
        GoRoute(
          path: '/workflows',
          pageBuilder: (context, state) => _buildLuxuryTransitionPage(
            context: context,
            state: state,
            child: const WorkflowsScreen(),
          ),
        ),
        GoRoute(
          path: '/settings',
          pageBuilder: (context, state) => _buildLuxuryTransitionPage(
            context: context,
            state: state,
            child: const SettingsScreen(),
          ),
        ),
        GoRoute(
          path: '/aurora',
          pageBuilder: (context, state) => _buildLuxuryTransitionPage(
            context: context,
            state: state,
            child: const AuroraScreen(),
          ),
        ),
        GoRoute(
          path: '/image-studio',
          pageBuilder: (context, state) => _buildLuxuryTransitionPage(
            context: context,
            state: state,
            child: const ImageStudioScreen(),
          ),
        ),
        GoRoute(
          path: '/studio',
          pageBuilder: (context, state) => _buildLuxuryTransitionPage(
            context: context,
            state: state,
            child: const ImageStudioScreen(),
          ),
        ),
      ],
    ),
  ],
);
