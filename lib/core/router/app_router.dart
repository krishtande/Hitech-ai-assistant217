import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hitech/core/constants/motion_helper.dart';
import 'package:hitech/features/onboarding/presentation/onboarding_screen.dart';
import 'package:hitech/features/splash/presentation/splash_screen.dart';
import 'package:hitech/features/shell/presentation/app_shell.dart';
import 'package:hitech/features/chat/presentation/chat_screen.dart';
import 'package:hitech/features/briefing/presentation/briefing_screen.dart';
import 'package:hitech/features/briefing/presentation/forex_calendar_screen.dart';
import 'package:hitech/features/briefing/presentation/weekly_report_screen.dart';
import 'package:hitech/features/memory/presentation/memory_screen.dart';
import 'package:hitech/features/vault/presentation/vault_screen.dart';
import 'package:hitech/features/workflows/presentation/workflows_screen.dart';
import 'package:hitech/features/settings/presentation/ai_status_screen.dart';
import 'package:hitech/features/settings/presentation/settings_screen.dart';
import 'package:hitech/features/aurora/presentation/aurora_screen.dart';
import 'package:hitech/features/documents/presentation/documents_screen.dart';
import 'package:hitech/features/image_studio/presentation/image_studio_screen.dart';
import 'package:hitech/features/markets/presentation/markets_screen.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');
final GlobalKey<NavigatorState> _shellNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'shell');

/// Smooth 60fps fade + slide page transition honoring the Reduce Motion setting.
CustomTransitionPage<T> _buildLuxuryTransitionPage<T>({
  required BuildContext context,
  required GoRouterState state,
  required Widget child,
}) {
  bool reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  if (!reduced) {
    try {
      reduced = ProviderScope.containerOf(context, listen: false)
          .read(reduceMotionProvider);
    } catch (_) {}
  }

  return CustomTransitionPage<T>(
    key: state.pageKey,
    child: child,
    transitionDuration: MotionHelper.duration(reduced, const Duration(milliseconds: 280)),
    reverseTransitionDuration:
        MotionHelper.duration(reduced, const Duration(milliseconds: 220)),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (reduced) return child;
      final curvedAnimation = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );

      final slideTween = Tween<Offset>(
        begin: const Offset(0.025, 0.015),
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
    // First-Launch / Replay 3-Slide Onboarding (Standalone, without Shell)
    GoRoute(
      path: '/onboarding',
      pageBuilder: (context, state) => _buildLuxuryTransitionPage(
        context: context,
        state: state,
        child: const OnboardingScreen(),
      ),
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
          path: '/briefing/weekly',
          pageBuilder: (context, state) => _buildLuxuryTransitionPage(
            context: context,
            state: state,
            child: const WeeklyReportScreen(),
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
          path: '/markets',
          pageBuilder: (context, state) => _buildLuxuryTransitionPage(
            context: context,
            state: state,
            child: const MarketsScreen(),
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
          path: '/documents',
          pageBuilder: (context, state) => _buildLuxuryTransitionPage(
            context: context,
            state: state,
            child: const DocumentsScreen(),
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
          path: '/settings/ai-status',
          pageBuilder: (context, state) => _buildLuxuryTransitionPage(
            context: context,
            state: state,
            child: const AiStatusScreen(),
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
