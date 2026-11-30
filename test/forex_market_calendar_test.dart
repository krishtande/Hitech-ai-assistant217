import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hitech/features/briefing/data/briefing_repository.dart';
import 'package:hitech/features/briefing/presentation/forex_calendar_screen.dart';
import 'package:hitech/features/briefing/presentation/widgets/forex_market_calendar_card.dart';

void main() {
  group('Forex Market Calendar Tests', () {
    test('BriefingRepository returns enriched Forex events with flags and currencies', () {
      final repo = BriefingRepository();
      final digest = repo.getExecutiveBriefing();

      expect(digest.economicEvents.isNotEmpty, isTrue);
      expect(digest.economicEvents.length, greaterThanOrEqualTo(8));

      final fomcEvent = digest.economicEvents.firstWhere((e) => e.category == 'FOMC');
      expect(fomcEvent.currency, equals('USD'));
      expect(fomcEvent.flag, equals('🇺🇸'));
      expect(fomcEvent.affectedPairs, isNotEmpty);
      expect(fomcEvent.whyItMatters, isNotNull);
    });

    testWidgets('ForexMarketCalendarCard renders and toggles Show Filters panel', (tester) async {
      final repo = BriefingRepository();
      final events = repo.getExecutiveBriefing().economicEvents;

      await tester.binding.setSurfaceSize(const Size(1200, 1600));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ForexMarketCalendarCard(events: events),
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 300));

      // Header is rendered
      expect(find.text('Forex Market Calendar'), findsOneWidget);
      expect(find.text('Show Filters'), findsOneWidget);

      // Tap Show Filters button
      await tester.tap(find.byKey(const ValueKey('forex_filter_toggle_btn')));
      await tester.pump(const Duration(milliseconds: 400));

      // Panel is now expanded with filter controls
      expect(find.text('Hide Filters'), findsOneWidget);
      expect(find.text('INVESTING.COM FOREX & MACRO FILTERS'), findsOneWidget);
      expect(find.text('3-Star High Impact Only'), findsOneWidget);

      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('ForexCalendarScreen renders standalone fullscreen view with KPI ribbon', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 1800));

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: ForexCalendarScreen(),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Forex Market Calendar'), findsWidgets);
      expect(find.text('Total Feeds'), findsOneWidget);
      expect(find.text('Rate Decisions'), findsOneWidget);
      expect(find.text('DXY Index'), findsOneWidget);

      await tester.binding.setSurfaceSize(null);
    });
  });
}
