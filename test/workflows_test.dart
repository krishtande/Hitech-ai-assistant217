import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/features/workflows/models/workflow.dart';
import 'package:hitech/features/workflows/presentation/workflows_screen.dart';
import 'package:hitech/features/workflows/state/workflows_controller.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Autonomous Workflows (Phase 4 Module D)', () {
    test('WorkflowsController initializes with 3 seeded routines and handles CRUD', () async {
      final controller = WorkflowsController();
      // Allow async load to complete
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(controller.state.workflows.length, equals(3));
      final first = controller.state.workflows.first;
      expect(first.name, equals('Morning Briefing Routine'));
      expect(first.isEnabled, isFalse);

      // Toggle first workflow
      await controller.toggleWorkflow(first.id);
      expect(controller.state.workflows.first.isEnabled, isTrue);

      // Add a custom workflow
      await controller.addWorkflow(
        name: 'Weekly Capital Review',
        description: 'Sync investment memos and trigger financial synthesis.',
        trigger: WorkflowTrigger.manual,
        action: WorkflowActionType.openChatWithPrompt,
        payload: 'Synthesize venture syndicate valuations.',
      );

      expect(controller.state.workflows.length, equals(4));
      final added = controller.state.workflows.first;
      expect(added.name, equals('Weekly Capital Review'));
      expect(added.isEnabled, isTrue);

      // Delete workflow
      await controller.deleteWorkflow(added.id);
      expect(controller.state.workflows.length, equals(3));
    });

    testWidgets('WorkflowsScreen renders routines and allows toggling and creation wizard',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 1800));

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: WorkflowsScreen(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verify header components
      expect(find.text('EXECUTIVE AUTOMATION ENGINE'), findsOneWidget);
      expect(find.text('Autonomous Strategic Workflows'), findsOneWidget);
      expect(find.text('Create Routine'), findsWidgets);

      // Verify seeded routines are displayed
      expect(find.text('Morning Briefing Routine'), findsOneWidget);
      expect(find.text('Board Strategy Assistant'), findsOneWidget);
      expect(find.text('Executive Summary Triage'), findsOneWidget);

      // Verify switches exist and can be toggled
      final switches = find.byType(Switch);
      expect(switches, findsNWidgets(3));
      await tester.tap(switches.first);
      await tester.pumpAndSettle();

      // Open "Create Routine" dialog
      final createButton = find.text('Create Routine').first;
      await tester.tap(createButton);
      await tester.pumpAndSettle();

      // Step 1: Trigger selection
      expect(find.text('STEP 1 OF 3'), findsOneWidget);
      expect(find.text('1. When this happens...'), findsOneWidget);
      expect(find.text('Manual / Quick Action'), findsOneWidget);

      // Tap Next Step
      await tester.tap(find.text('Next Step'));
      await tester.pumpAndSettle();

      // Step 2: Action selection
      expect(find.text('STEP 2 OF 3'), findsOneWidget);
      expect(find.text('2. Then do this...'), findsOneWidget);

      // Tap Next Step
      await tester.tap(find.text('Next Step'));
      await tester.pumpAndSettle();

      // Step 3: Name
      expect(find.text('STEP 3 OF 3'), findsOneWidget);
      expect(find.text('3. Name your routine'), findsOneWidget);

      // Enter name
      await tester.enterText(find.byType(TextField).first, 'Advisory Sync');
      await tester.pump();

      // Tap Save Routine
      await tester.tap(find.text('Save Routine'));
      await tester.pumpAndSettle();

      // Dialog closed and new routine appears
      expect(find.text('Advisory Sync'), findsOneWidget);

      // Clean up focus/timers
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();

      await tester.binding.setSurfaceSize(null);
    });
  });
}
