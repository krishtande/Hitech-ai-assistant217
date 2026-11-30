import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hitech/data/database/app_database.dart';
import 'package:hitech/data/database/database_provider.dart';
import 'package:hitech/features/memory/data/memory_repository.dart';
import 'package:hitech/features/memory/models/memory_item.dart';
import 'package:hitech/features/memory/presentation/memory_screen.dart';
import 'package:hitech/features/memory/presentation/widgets/cognitive_graph_card.dart';
import 'package:hitech/features/memory/presentation/widgets/memory_header_banner.dart';
import 'package:hitech/features/memory/presentation/widgets/memory_item_card.dart';
import 'package:hitech/features/memory/presentation/widgets/memory_search_and_filters.dart';
import 'package:hitech/features/memory/services/memory_service.dart';
import 'package:hitech/features/memory/state/memory_controller.dart';

void main() {
  group('Cognitive Memory & Personal Knowledge Vault (Phase 4)', () {
    late AppDatabase db;
    late MemoryRepository repo;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = MemoryRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('MemoryRepository creates and seeds executive memories', () async {
      await repo.seedIfEmpty();
      final items = await repo.getMemories();

      expect(items.length, greaterThanOrEqualTo(5));
      expect(items.any((i) => i.category == MemoryCategory.preference), isTrue);
      expect(items.any((i) => i.category == MemoryCategory.person), isTrue);
      expect(items.any((i) => i.category == MemoryCategory.project), isTrue);
      expect(items.any((i) => i.category == MemoryCategory.fact), isTrue);

      final newItem = MemoryItem(
        id: 'new-fact-1',
        text: 'New Policy: Strict SLA requirements for Tier-1 partners.',
        category: MemoryCategory.fact,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        pinned: true,
      );
      await repo.saveMemory(newItem);

      expect(newItem.title, equals('New Policy'));
      expect(newItem.isPinned, isTrue);

      final reloaded = await repo.getMemories();
      expect(reloaded.any((i) => i.id == 'new-fact-1'), isTrue);
    });

    test('MemoryService ranks relevant memories by keyword and pinned status', () async {
      await repo.seedIfEmpty();
      final service = LocalMemoryService(repo);

      // Query budget
      final budgetResults = await service.getRelevant('What is our quarterly financial budget?');
      expect(budgetResults.isNotEmpty, isTrue);
      expect(budgetResults.first.text.toLowerCase().contains('financial'), isTrue);

      // Query project apex
      final apexResults = await service.getRelevant('Tell me about compute accelerators for Project Apex');
      expect(apexResults.isNotEmpty, isTrue);
      expect(apexResults.first.text.contains('Apex'), isTrue);
    });

    test('MemoryController handles CRUD, filtering, search, and pins', () async {
      final controller = MemoryController(repo);
      await Future.delayed(const Duration(milliseconds: 60));

      final initialCount = controller.state.items.length;
      expect(initialCount, greaterThan(0));

      // Add memory
      await controller.addMemory(
        text: 'Board Dinner: Annual executive dinner hosted at The Ritz.',
        category: MemoryCategory.person,
        pinned: true,
      );
      await Future.delayed(const Duration(milliseconds: 60));

      expect(controller.state.items.length, equals(initialCount + 1));
      expect(controller.state.items.first.title, equals('Board Dinner'));

      // Update memory
      final addedId = controller.state.items.first.id;
      await controller.updateMemory(
        id: addedId,
        text: 'Board Dinner Updated: Hosted at The Savoy private salon.',
        category: MemoryCategory.person,
        pinned: false,
      );
      await Future.delayed(const Duration(milliseconds: 60));

      final updatedItem = controller.state.items.firstWhere((i) => i.id == addedId);
      expect(updatedItem.title, equals('Board Dinner Updated'));
      expect(updatedItem.isPinned, isFalse);

      // Toggle pin
      await controller.togglePin(addedId);
      await Future.delayed(const Duration(milliseconds: 60));
      final repinnedItem = controller.state.items.firstWhere((i) => i.id == addedId);
      expect(repinnedItem.isPinned, isTrue);

      // Search
      controller.setSearchQuery('Savoy');
      expect(controller.state.filteredItems.length, equals(1));
      expect(controller.state.filteredItems.first.title, equals('Board Dinner Updated'));
      controller.setSearchQuery('');
      expect(controller.state.filteredItems.length, equals(initialCount + 1));

      // Filter by category
      controller.selectCategory(MemoryCategory.project);
      expect(
        controller.state.filteredItems.every((i) => i.category == MemoryCategory.project),
        isTrue,
      );
      controller.selectCategory(null);

      // Toggle injection
      expect(controller.state.isContextInjectionEnabled, isTrue);
      controller.toggleContextInjection();
      expect(controller.state.isContextInjectionEnabled, isFalse);

      // Delete
      await controller.deleteMemory(addedId);
      await Future.delayed(const Duration(milliseconds: 60));
      expect(controller.state.items.length, equals(initialCount));

      controller.dispose();
    });

    testWidgets('Renders MemoryScreen components and handles search and interactions',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 2000));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: MemoryScreen(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verify core widgets exist
      expect(find.byType(MemoryHeaderBanner), findsOneWidget);
      expect(find.byType(CognitiveGraphCard), findsOneWidget);
      expect(find.byType(MemorySearchAndFilters), findsOneWidget);
      expect(find.byType(MemoryItemCard), findsWidgets);

      // Verify key texts
      expect(find.text('Cognitive Memory Vault'), findsOneWidget);
      expect(find.text('ZERO-KNOWLEDGE ENCRYPTED · ON-DEVICE VAULT'), findsOneWidget);
      expect(find.text('ACTIVE CONTEXT INJECTION PIPELINE'), findsOneWidget);

      // Test pin toggle button exists
      final pinButtons = find.byTooltip('Unpin from Prompt Context');
      expect(pinButtons, findsWidgets);
      await tester.tap(pinButtons.first);
      await tester.pumpAndSettle();

      // Test searching in search bar
      final searchField = find.byType(TextField);
      expect(searchField, findsWidgets);
      await tester.enterText(searchField.first, 'Apex');
      await tester.pumpAndSettle();

      expect(find.textContaining('Apex'), findsWidgets);

      // Cleanly unmount widget tree to dispose timers
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();

      await tester.binding.setSurfaceSize(null);
    });
  });
}
