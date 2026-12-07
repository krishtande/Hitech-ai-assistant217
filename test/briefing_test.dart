import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hitech/features/briefing/data/briefing_repository.dart';
import 'package:hitech/features/briefing/presentation/briefing_screen.dart';
import 'package:hitech/features/briefing/presentation/widgets/agenda_timeline.dart';
import 'package:hitech/features/briefing/presentation/widgets/briefing_hero_header.dart';
import 'package:hitech/features/briefing/presentation/widgets/executive_summary_card.dart';
import 'package:hitech/features/briefing/presentation/widgets/intelligence_signals_section.dart';
import 'package:hitech/features/briefing/presentation/widgets/macro_markets_strip.dart';
import 'package:hitech/features/briefing/presentation/widgets/quick_actions_card.dart';
import 'package:hitech/features/briefing/state/briefing_controller.dart';
import 'package:hitech/features/briefing/state/briefing_state.dart';

void main() {
  group('Executive Daily Briefing (Phase 3)', () {
    test('BriefingRepository returns non-empty structured briefing data', () {
      final repo = BriefingRepository();
      final digest = repo.getExecutiveBriefing();

      expect(digest.greeting, startsWith('Good '));
      expect(repo.getExecutiveBriefing(userName: 'Krish').greeting, endsWith(', Krish'));
      expect(digest.executiveSummary.isNotEmpty, isTrue);
      expect(digest.keyTakeaways.length, greaterThanOrEqualTo(3));
      expect(digest.markets.length, greaterThanOrEqualTo(4));
      expect(digest.agenda.length, greaterThanOrEqualTo(3));
      expect(digest.signals.length, greaterThanOrEqualTo(3));
      expect(digest.recommendedActions.length, greaterThanOrEqualTo(3));
    });

    test('BriefingController manages state transitions, toggles, and filters', () async {
      final repo = BriefingRepository();
      final controller = BriefingController(repo);

      expect(controller.state.status, anyOf(BriefingStatus.ready, BriefingStatus.refreshing));
      expect(controller.state.digest, isNotNull);
      expect(controller.state.isAudioPlaying, isFalse);

      // Toggle audio
      controller.toggleAudioPlayer();
      expect(controller.state.isAudioPlaying, isTrue);
      controller.toggleAudioPlayer();
      expect(controller.state.isAudioPlaying, isFalse);

      // Filter category
      controller.selectCategory('AI & Silicon');
      expect(controller.state.selectedCategory, equals('AI & Silicon'));

      // Toggle agenda completion
      final firstItemId = controller.state.digest!.agenda.first.id;
      expect(controller.state.digest!.agenda.first.isCompleted, isFalse);
      controller.toggleAgendaItem(firstItemId);
      expect(controller.state.digest!.agenda.first.isCompleted, isTrue);

      // Refresh
      await controller.refreshBriefing();
      expect(controller.state.status, equals(BriefingStatus.ready));
    });

    testWidgets('Renders all Briefing screen components and responds to interactions',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 2000));

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: BriefingScreen(),
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 300));

      // Verify all executive modules exist
      expect(find.byType(ExecutiveSummaryCard), findsOneWidget);
      expect(find.byType(MacroMarketsStrip), findsOneWidget);
      expect(find.byType(AgendaTimeline), findsOneWidget);
      expect(find.byType(IntelligenceSignalsSection), findsOneWidget);
      expect(find.byType(QuickActionsCard), findsOneWidget);

      // Verify key texts
      expect(find.text('HITECH DAILY SUMMARY'), findsOneWidget);
      expect(find.text('Markets Overview'), findsOneWidget);
      expect(find.text("Today's Schedule"), findsOneWidget);
      expect(find.text('Live Signals'), findsOneWidget);

      // Test agenda item checkbox toggle
      final checkboxes = find.byType(Checkbox);
      expect(checkboxes, findsWidgets);
      await tester.tap(checkboxes.first);
      await tester.pump(const Duration(milliseconds: 200));

      // Test signal category chips
      expect(find.text('AI & Silicon'), findsWidgets);
      await tester.tap(find.text('AI & Silicon').first, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 200));

      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('BriefingHeroHeader renders and toggles audio digest', (tester) async {
      bool isPlaying = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return BriefingHeroHeader(
                  greeting: 'Good morning, Executive',
                  dateString: 'Monday, Nov 23',
                  isAudioPlaying: isPlaying,
                  status: BriefingStatus.ready,
                  onToggleAudio: () => setState(() => isPlaying = !isPlaying),
                  onRefresh: () {},
                );
              },
            ),
          ),
        ),
      );

      // Toggle audio digest playback in hero
      expect(find.text('Listen (2m)'), findsOneWidget);
      await tester.tap(find.text('Listen (2m)'));
      await tester.pump();
      expect(find.text('Playing Digest...'), findsOneWidget);

      // Toggle audio off so repeating animation disposes
      await tester.tap(find.text('Playing Digest...'));
      await tester.pump();
      expect(find.text('Listen (2m)'), findsOneWidget);

      await tester.binding.setSurfaceSize(null);
    });
  });
}
