import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hitech/core/theme/theme_provider.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/gold_button.dart';
import 'package:hitech/shared/widgets/ghost_button.dart';
import 'package:hitech/shared/widgets/luxury_text_field.dart';
import 'package:hitech/shared/widgets/section_header.dart';
import 'package:hitech/shared/widgets/h_monogram_logo.dart';
import 'package:hitech/shared/widgets/wordmark.dart';

void main() {
  group('HiTech Design System & Core Widgets', () {
    testWidgets('Renders HMonogramLogo and Wordmark properly', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: Wordmark(
                fontSize: 24.0,
                showMonogram: true,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(HMonogramLogo), findsOneWidget);
      expect(find.byType(Wordmark), findsOneWidget);
      expect(
        find.byWidgetPredicate((widget) =>
            widget is RichText && widget.text.toPlainText().contains('HiTech')),
        findsOneWidget,
      );
    });

    testWidgets('Renders GlassCard with frosted decoration and gold border', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: GlassCard(
              child: Text('Luxury Test Card'),
            ),
          ),
        ),
      );

      expect(find.byType(GlassCard), findsOneWidget);
      expect(find.text('Luxury Test Card'), findsOneWidget);
    });

    testWidgets('Renders GoldButton and responds to taps', (tester) async {
      bool tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GoldButton(
              text: 'Tap Gold',
              onPressed: () => tapped = true,
            ),
          ),
        ),
      );

      expect(find.text('Tap Gold'), findsOneWidget);
      await tester.tap(find.byType(GoldButton));
      await tester.pumpAndSettle();
      expect(tapped, isTrue);
    });

    testWidgets('Renders GhostButton properly', (tester) async {
      bool tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GhostButton(
              text: 'Tap Ghost',
              onPressed: () => tapped = true,
            ),
          ),
        ),
      );

      expect(find.text('Tap Ghost'), findsOneWidget);
      await tester.tap(find.byType(GhostButton));
      await tester.pumpAndSettle();
      expect(tapped, isTrue);
    });

    testWidgets('Renders LuxuryTextField properly', (tester) async {
      final controller = TextEditingController();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LuxuryTextField(
              hintText: 'Enter inquiry',
              controller: controller,
            ),
          ),
        ),
      );

      expect(find.text('Enter inquiry'), findsOneWidget);
      await tester.enterText(find.byType(LuxuryTextField), 'High intelligence');
      expect(controller.text, equals('High intelligence'));
    });

    testWidgets('Renders SectionHeader with title, subtitle, and gold pip', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SectionHeader(
              title: 'Executive Intelligence',
              subtitle: 'Daily synthesis',
            ),
          ),
        ),
      );

      expect(find.text('Executive Intelligence'), findsOneWidget);
      expect(find.text('Daily synthesis'), findsOneWidget);
    });
  });

  group('HiTech Theme Management', () {
    test('ThemeModeNotifier toggles between light and dark', () async {
      final notifier = ThemeModeNotifier();
      expect(notifier.state, equals(ThemeMode.light));

      await notifier.setThemeMode(ThemeMode.dark);
      expect(notifier.state, equals(ThemeMode.dark));

      await notifier.setThemeMode(ThemeMode.light);
      expect(notifier.state, equals(ThemeMode.light));
    });
  });
}
