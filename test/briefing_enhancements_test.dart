import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/core/theme/app_palette.dart';
import 'package:hitech/core/theme/app_theme.dart';
import 'package:hitech/core/theme/app_theme_id.dart';
import 'package:hitech/features/briefing/data/briefing_repository.dart';
import 'package:hitech/features/briefing/models/briefing_interactive_models.dart';
import 'package:hitech/features/briefing/presentation/briefing_screen.dart';
import 'package:hitech/features/briefing/presentation/widgets/briefing_loading_skeleton.dart';
import 'package:hitech/features/briefing/presentation/widgets/daily_ai_briefing_card.dart';
import 'package:hitech/features/briefing/presentation/widgets/market_pulse_bento_card.dart';
import 'package:hitech/features/briefing/presentation/widgets/notifications_panel.dart';
import 'package:hitech/features/briefing/presentation/widgets/pending_tasks_sheet.dart';
import 'package:hitech/features/briefing/presentation/widgets/priority_signals_bento_card.dart';
import 'package:hitech/features/briefing/presentation/widgets/signal_detail_sheet.dart';
import 'package:hitech/features/briefing/state/briefing_controller.dart';
import 'package:hitech/features/briefing/state/notifications_controller.dart';
import 'package:hitech/features/chat/state/briefing_chat_context.dart';
import 'package:hitech/features/shell/presentation/app_shell.dart';
import 'package:hitech/shared/widgets/skeleton_shimmer.dart';
import 'package:hitech/shared/widgets/spline_chart_widget.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Briefing Bug Fixes & New Interactive Features', () {
    testWidgets('BUG 1: SplineChartWidget & MarketPulseBentoCard remove "0", scale Y dynamically, and render 2-line legend',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildTheme(AppThemeId.royalGold, Brightness.dark),
          home: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16.0),
              child: SizedBox(
                height: 220,
                child: SplineChartWidget(
                  primarySeries: [120.0, 145.0, 180.0, 210.0],
                  secondarySeries: [110.0, 130.0, 155.0, 175.0],
                  primaryLabel: 'Alpha Series',
                  secondaryLabel: 'Macro Series',
                  xLabels: ['Jan', 'Apr', 'Jul', 'Dec'],
                ),
              ),
            ),
          ),
        ),
      );

      // Legend items visible
      expect(find.text('Alpha Series'), findsOneWidget);
      expect(find.text('Macro Series'), findsOneWidget);

      // Chronological X-axis labels and NO isolated "0" label
      expect(find.text('0'), findsNothing);
      expect(find.text('Jan'), findsOneWidget);
      expect(find.text('Dec'), findsOneWidget);

      // MarketPulseBentoCard range switcher (7 Days <-> Jan-Dec)
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildTheme(AppThemeId.royalGold, Brightness.dark),
          home: const Scaffold(
            body: MarketPulseBentoCard(markets: []),
          ),
        ),
      );
      expect(find.text('HiTech Composite'), findsOneWidget);
      expect(find.text('G10 Macro Baseline'), findsOneWidget);
      expect(find.text('7 Days'), findsOneWidget);
      expect(find.text('Jan–Dec'), findsOneWidget);
      await tester.tap(find.text('Jan–Dec'));
      await tester.pump();
      expect(find.text('Jan'), findsOneWidget);
      expect(find.text('Dec'), findsOneWidget);
    });

    testWidgets('BUG 2 + FEATURE 8: AppShell removes duplicate Settings icon and applies active theme palette',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      final arcticLight = AppTheme.buildTheme(AppThemeId.arcticFrost, Brightness.light);
      final expectedBg = AppPalette.forTheme(AppThemeId.arcticFrost, Brightness.light).bg;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: arcticLight,
            home: const AppShell(
              child: BriefingScreen(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      // Single Settings icon in sidebar (no duplicate button at bottom)
      expect(find.byIcon(Icons.settings_outlined), findsOneWidget);

      // Shell Scaffold background strictly honors selected Arctic Frost Light theme
      final shellScaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(shellScaffold.backgroundColor, equals(expectedBg));

      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('FEATURE 1: DailyAiBriefingCard summarizes tasks/signals/vault & toggles Play Briefing',
        (tester) async {
      final repo = BriefingRepository();
      final controller = BriefingController(repo);
      final digest = repo.getExecutiveBriefing();

      await tester.binding.setSurfaceSize(const Size(1100, 800));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildTheme(AppThemeId.auroraMidnight, Brightness.dark),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return DailyAiBriefingCard(
                  digest: digest,
                  tasks: controller.state.tasks,
                  pinnedSignalsCount: 2,
                  isVaultUnlocked: false,
                  vaultConversationsCount: 3,
                  isPlaying: controller.state.isAudioPlaying,
                  playbackRate: controller.state.audioRate,
                  onTogglePlay: () {
                    controller.toggleAudioPlayer();
                    setState(() {});
                  },
                  onCycleSpeed: () {
                    controller.cycleAudioSpeed();
                    setState(() {});
                  },
                );
              },
            ),
          ),
        ),
      );

      expect(find.text('DAILY AI BRIEFING'), findsOneWidget);
      expect(find.text('TASKS'), findsOneWidget);
      expect(find.text('SIGNALS'), findsOneWidget);
      expect(find.text('VAULT'), findsOneWidget);
      expect(find.text('Play Briefing'), findsOneWidget);

      await tester.tap(find.text('Play Briefing'));
      await tester.pump();
      expect(find.text('Stop Voice'), findsOneWidget);
      expect(find.textContaining('Speaking morning briefing aloud'), findsOneWidget);

      await tester.tap(find.text('Stop Voice'));
      await tester.pump();
      expect(find.text('Play Briefing'), findsOneWidget);

      controller.dispose();
      await tester.binding.setSurfaceSize(null);
    });

    test('FEATURE 2, 3, 5: Controller handles signal filtering/pinning, persistent tasks CRUD, and widget reorder/hide',
        () async {
      final repo = BriefingRepository();
      final controller = BriefingController(repo);

      // Signal impact filter & search
      controller.selectImpact('Low');
      expect(
        controller.state.filteredSignals.every((s) => s.impactLevel == 'Low'),
        isTrue,
      );
      controller.selectImpact('All');
      controller.setSignalSearchQuery('2nm');
      expect(controller.state.filteredSignals.length, 1);
      expect(controller.state.filteredSignals.first.id, 'sig-1');
      controller.setSignalSearchQuery('');

      // Pin signal persistence
      await controller.togglePinSignal('sig-1');
      expect(controller.state.pinnedSignalIds.contains('sig-1'), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('hitech_pinned_signals_v1'), contains('sig-1'));

      // Tasks CRUD + persistence
      final initialCount = controller.state.tasks.length;
      await controller.addTask('Prepare Series B Board Deck', priority: 'High');
      expect(controller.state.tasks.length, initialCount + 1);
      final addedId = controller.state.tasks.first.id;
      expect(controller.state.tasks.first.isCompleted, isFalse);

      await controller.toggleTask(addedId);
      expect(controller.state.tasks.first.isCompleted, isTrue);

      await controller.deleteTask(addedId);
      expect(controller.state.tasks.length, initialCount);

      // Smart Widgets reorder & toggle visibility + persistence
      final firstIdBefore = controller.state.widgetConfigs[0].id;
      final secondIdBefore = controller.state.widgetConfigs[1].id;
      await controller.reorderWidgets(0, 1, indexAlreadyAdjusted: true);
      expect(controller.state.widgetConfigs[0].id, secondIdBefore);
      expect(controller.state.widgetConfigs[1].id, firstIdBefore);

      await controller.toggleWidgetVisibility(BriefingWidgetId.macroMarkets);
      final macroCfg = controller.state.widgetConfigs
          .firstWhere((w) => w.id == BriefingWidgetId.macroMarkets);
      expect(macroCfg.isVisible, isFalse);

      controller.dispose();
    });

    testWidgets('FEATURE 2 & 3 UI: Tapping Signal opens SignalDetailSheet; tapping Pending Tasks opens PendingTasksSheet',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 1600));

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: BriefingScreen(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      // Scroll down to Signal row inside PrioritySignalsBentoCard and tap -> opens SignalDetailSheet
      final signalFinder = find.descendant(
        of: find.byType(PrioritySignalsBentoCard),
        matching: find.text('Next-Gen Wafer-Scale Silicon Breakthrough Announced'),
      );
      await tester.ensureVisible(signalFinder);
      await tester.pump();
      await tester.tap(signalFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(SignalDetailSheet), findsOneWidget);
      expect(find.text('INTELLIGENCE BRIEF'), findsOneWidget);
      expect(find.text('Ask Assistant'), findsOneWidget);

      // Close sheet
      Navigator.of(tester.element(find.byType(SignalDetailSheet))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // Scroll back to top capsule and tap Pending Tasks -> opens PendingTasksSheet & adds a task
      final tasksPill = find.text('Pending Tasks');
      await tester.ensureVisible(tasksPill);
      await tester.pump();
      await tester.tap(tasksPill);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(PendingTasksSheet), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(PendingTasksSheet),
          matching: find.text('Pending Tasks'),
        ),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextField).last, 'Inspect Sovereign Telemetry');
      await tester.tap(find.text('Add'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        find.descendant(
          of: find.byType(PendingTasksSheet),
          matching: find.text('Inspect Sovereign Telemetry'),
        ),
        findsOneWidget,
      );

      await tester.binding.setSurfaceSize(null);
    });

    test('FEATURE 4: BriefingChatContext produces full executive context prompt', () {
      final ctx = BriefingChatContext(
        headline: 'Executive Daily Briefing Synthesis',
        executiveSummary: 'Rate moderation boosts tech capex.',
        pendingTasksCount: 2,
        topPendingTasks: const ['Approve budget [High]', 'Sign audit [Medium]'],
        activeSignals: const ['2nm Silicon (High Impact)'],
        pinnedSignals: const ['2nm Silicon'],
        marketSnapshot: 'BITCOIN: \$80,290 (-1.6%)',
        vaultStatus: 'Encrypted & Locked (3 items)',
        attachedAt: DateTime(2026, 11, 26, 9, 0),
      );

      final prompt = ctx.toAugmentedPrompt('What should I prioritize today?');
      expect(prompt, contains('[EXECUTIVE BRIEFING CONTEXT ATTACHED]'));
      expect(prompt, contains('Approve budget [High]'));
      expect(prompt, contains('2nm Silicon (High Impact)'));
      expect(prompt, contains('What should I prioritize today?'));
    });

    testWidgets('FEATURE 4 Navigation: Consult Assistant attaches context and navigates to /chat',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 1200));

      final router = GoRouter(
        initialLocation: '/briefing',
        routes: [
          GoRoute(
            path: '/briefing',
            builder: (_, __) => const Scaffold(body: BriefingScreen()),
          ),
          GoRoute(
            path: '/chat',
            builder: (_, __) => Consumer(
              builder: (context, ref, _) {
                final ctx = ref.watch(activeBriefingContextProvider);
                return Scaffold(
                  body: Text('Chat Route: ${ctx?.headline ?? "NoContext"}'),
                );
              },
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(
            routerConfig: router,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      await tester.tap(find.text('Consult Assistant'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      expect(
        find.textContaining('Chat Route: HiTech Daily Brief'),
        findsOneWidget,
      );
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('FEATURE 6: BriefingLoadingSkeleton renders shimmer boxes and BriefingScreen has RefreshIndicator',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 1200));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildTheme(AppThemeId.cyberMatrix, Brightness.dark),
          home: const Scaffold(
            body: BriefingLoadingSkeleton(),
          ),
        ),
      );
      expect(find.byType(SkeletonBox), findsWidgets);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: BriefingScreen(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byType(RefreshIndicator), findsOneWidget);

      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('FEATURE 7: Notification bell opens NotificationsPanel and supports read/unread toggles',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 1200));

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: BriefingScreen(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      final bellTooltipFinder = find.byTooltip(
        'Intelligence Alerts (3 unread)',
      );
      final targetBell = bellTooltipFinder.evaluate().isNotEmpty
          ? bellTooltipFinder
          : find.byIcon(Icons.notifications_none_rounded);
      await tester.tap(targetBell);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(NotificationsPanel), findsOneWidget);
      expect(find.text('Intelligence Alerts'), findsOneWidget);
      expect(find.text('Mark all read'), findsOneWidget);

      await tester.tap(find.text('Mark all read'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('0 unread notifications'), findsOneWidget);

      await tester.binding.setSurfaceSize(null);
    });

    test('NotificationsController persists read/unread changes in SharedPreferences', () async {
      final ctrl = NotificationsController();
      expect(ctrl.state.unreadCount, greaterThan(0));
      final firstUnreadId = ctrl.state.items.firstWhere((n) => !n.isRead).id;
      await ctrl.toggleRead(firstUnreadId);
      final updated = ctrl.state.items.firstWhere((n) => n.id == firstUnreadId);
      expect(updated.isRead, isTrue);

      await ctrl.markAllRead();
      expect(ctrl.state.unreadCount, 0);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('hitech_notifications_v1'), isNotNull);
    });
  });
}
