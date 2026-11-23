import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/features/tools/services/local_tools_service.dart';
import 'package:hitech/features/prompts/models/prompt_template.dart';
import 'package:hitech/features/prompts/services/prompt_library_service.dart';
import 'package:hitech/features/chat/services/conversation_metadata_service.dart';
import 'package:hitech/features/chat/services/conversation_exporter.dart';
import 'package:hitech/models/conversation.dart';
import 'package:hitech/models/chat_message.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Module B: Local Deterministic Tools Service (0 Cloud Quota)', () {
    test('Evaluates pure arithmetic and scientific math without network', () {
      final res1 = LocalToolsService.tryEvaluate('15 * 24');
      expect(res1, isNotNull);
      expect(res1!.formattedAnswer, equals('360'));
      expect(res1.toolName, equals('Executive Calculator'));

      final res2 = LocalToolsService.tryEvaluate('(12 + 8) * 3');
      expect(res2, isNotNull);
      expect(res2!.formattedAnswer, equals('60'));

      final res3 = LocalToolsService.tryEvaluate('sqrt(144)');
      expect(res3, isNotNull);
      expect(res3!.formattedAnswer, equals('12'));

      final res4 = LocalToolsService.tryEvaluate('100 / 4 + 7');
      expect(res4, isNotNull);
      expect(res4!.formattedAnswer, equals('32'));
    });

    test('Evaluates financial percentages and basis points', () {
      final res1 = LocalToolsService.tryEvaluate('15% of \$85,000');
      expect(res1, isNotNull);
      expect(res1!.formattedAnswer, contains('12,750'));

      final res2 = LocalToolsService.tryEvaluate('50 bps to %');
      expect(res2, isNotNull);
      expect(res2!.formattedAnswer, equals('0.5%'));

      final res3 = LocalToolsService.tryEvaluate('1.75% to bps');
      expect(res3, isNotNull);
      expect(res3!.formattedAnswer, equals('175 bps'));
    });

    test('Converts international units accurately', () {
      final kmRes = LocalToolsService.tryEvaluate('100 km to miles');
      expect(kmRes, isNotNull);
      expect(kmRes!.formattedAnswer, contains('62.13'));
      expect(kmRes.formattedAnswer, contains('miles'));

      final kgRes = LocalToolsService.tryEvaluate('50 kg to lbs');
      expect(kgRes, isNotNull);
      expect(kgRes!.formattedAnswer, contains('110.23'));
      expect(kgRes.formattedAnswer, contains('lbs'));

      final tempRes = LocalToolsService.tryEvaluate('25 C to F');
      expect(tempRes, isNotNull);
      expect(tempRes!.formattedAnswer, contains('77'));
      expect(tempRes.formattedAnswer, contains('F'));

      final distRes = LocalToolsService.tryEvaluate('100 m to ft');
      expect(distRes, isNotNull);
      expect(distRes!.formattedAnswer, contains('328.08'));
      expect(distRes.formattedAnswer, contains('ft'));
    });

    test('Performs Chronos date math and global financial market clocks', () {
      final dateRes = LocalToolsService.tryEvaluate('days between 2026-01-01 and 2026-01-10');
      expect(dateRes, isNotNull);
      expect(dateRes!.formattedAnswer, equals('9 days'));

      final tokyoRes = LocalToolsService.tryEvaluate('time in Tokyo');
      expect(tokyoRes, isNotNull);
      expect(tokyoRes!.explanation.toUpperCase(), contains('TOKYO'));
      expect(tokyoRes.formattedAnswer, isNotEmpty);

      final londonRes = LocalToolsService.tryEvaluate('time in London');
      expect(londonRes, isNotNull);
      expect(londonRes!.explanation.toUpperCase(), contains('LONDON'));
    });

    test('Parses Focus Sentinel timer expressions', () {
      final timerRes = LocalToolsService.tryEvaluate('timer 25m');
      expect(timerRes, isNotNull);
      expect(timerRes!.toolName, equals('Focus Sentinel Timer'));
      expect(timerRes.formattedAnswer, contains('25 min'));

      final reminderRes = LocalToolsService.tryEvaluate('remind me in 15 mins to review series B term sheet');
      expect(reminderRes, isNotNull);
      expect(reminderRes!.formattedAnswer, contains('15 min'));
      expect(reminderRes.formattedAnswer, contains('review series B term sheet'));
    });

    test('Returns null for conversational or non-deterministic queries', () {
      expect(LocalToolsService.tryEvaluate('Draft an executive memo for our board meeting'), isNull);
      expect(LocalToolsService.tryEvaluate('Who was the third CEO of General Electric?'), isNull);
      expect(LocalToolsService.tryEvaluate('What is our EBITDA target for FY27?'), isNull);
    });
  });

  group('Module B: Prompt Template & Prompt Library Service', () {
    test('PromptTemplate extracts variables and substitutes values', () {
      final template = PromptTemplate(
        id: 'test-1',
        title: 'M&A Diligence',
        description: 'Diligence prompt',
        templateText: 'Audit {target} across {dimension}. Emphasize {priority}.',
        category: 'Strategy',
        createdAt: DateTime(2026, 1, 1),
      );

      expect(template.variables, containsAll(['target', 'dimension', 'priority']));

      final substituted = template.substitute({
        'target': 'Acme Cloud Corp',
        'dimension': 'SaaS unit economics & net churn',
        'priority': 'rule of 40 compliance',
      });

      expect(substituted, equals('Audit Acme Cloud Corp across SaaS unit economics & net churn. Emphasize rule of 40 compliance.'));
    });

    test('PromptTemplate serializes and deserializes from JSON', () {
      final original = PromptTemplate(
        id: 'tmpl-42',
        title: 'Executive BLUF',
        description: 'Bottom line up front summary',
        templateText: 'Summarize {subject} with 3 core bullets.',
        category: 'Leadership',
        isPinned: true,
        createdAt: DateTime(2026, 1, 1),
      );

      final jsonMap = original.toJson();
      final restored = PromptTemplate.fromJson(jsonMap);

      expect(restored.id, equals(original.id));
      expect(restored.title, equals(original.title));
      expect(restored.templateText, equals(original.templateText));
      expect(restored.category, equals(original.category));
      expect(restored.isPinned, isTrue);
    });

    test('PromptLibraryService loads default templates and handles custom creation', () async {
      final service = PromptLibraryService();
      final defaults = await service.getTemplates();

      expect(defaults.length, greaterThanOrEqualTo(5));
      expect(defaults.any((t) => t.title.contains('BLUF')), isTrue);
      expect(defaults.any((t) => t.title.contains('Strategic Risk')), isTrue);
      expect(defaults.any((t) => t.title.contains('Investment Committee')), isTrue);

      await service.createTemplate(
        title: 'Board Committee Resolution',
        description: 'Formal corporate governance resolution',
        templateText: 'Resolved that {resolution_text} be adopted on {date}.',
        category: 'Legal',
      );

      final all = await service.getTemplates();
      final created = all.firstWhere((t) => t.title == 'Board Committee Resolution');
      expect(created.id, isNotEmpty);
      expect(created.variables, contains('resolution_text'));
    });

    test('PromptLibraryService exports and imports templates via JSON', () async {
      final service = PromptLibraryService();
      await service.createTemplate(
        title: 'Custom Synergy Review',
        description: 'Post-acquisition synergy scorecard',
        templateText: 'Calculate synergies between {entity_a} and {entity_b}.',
        category: 'M&A',
      );

      final jsonString = await service.exportToJson();
      expect(jsonString, contains('Custom Synergy Review'));
      expect(jsonString, contains('Calculate synergies'));

      // Test importing a standalone list of templates
      const externalJson = '''[
        {
          "id": "ext-tmpl-99",
          "title": "Turnaround Playbook",
          "description": "Cash conservation in 90 days",
          "templateText": "Analyze 90-day cash burn for {entity}.",
          "category": "Turnaround",
          "isPinned": false,
          "createdAt": "2026-02-01T00:00:00.000Z"
        }
      ]''';

      final importedCount = await service.importFromJson(externalJson);
      expect(importedCount, equals(1));

      final reloaded = await service.getTemplates();
      expect(reloaded.any((t) => t.title == 'Turnaround Playbook'), isTrue);
    });
  });

  group('Module B: Conversation Metadata Service (Pinning, Folders, Tags)', () {
    test('Pins conversations and prioritizes them in list ordering', () async {
      final service = ConversationMetadataService();
      final conv1 = Conversation(
        id: 'c1',
        title: 'General Inquiries',
        createdAt: DateTime.now().subtract(const Duration(hours: 2)),
        updatedAt: DateTime.now().subtract(const Duration(hours: 2)),
      );
      final conv2 = Conversation(
        id: 'c2',
        title: 'Series B Covenants',
        createdAt: DateTime.now().subtract(const Duration(hours: 5)),
        updatedAt: DateTime.now().subtract(const Duration(hours: 5)),
      );

      // Initially neither is pinned
      final initialDecorated = await service.applyMetadata([conv1, conv2]);
      expect(initialDecorated[0].id, equals('c1'));
      expect(initialDecorated[0].isPinned, isFalse);

      // Pin c2
      await service.togglePin('c2');
      final decoratedAfterPin = await service.applyMetadata([conv1, conv2]);

      // c2 should now be first because it is pinned
      expect(decoratedAfterPin[0].id, equals('c2'));
      expect(decoratedAfterPin[0].isPinned, isTrue);
      expect(decoratedAfterPin[1].id, equals('c1'));
      expect(decoratedAfterPin[1].isPinned, isFalse);
    });

    test('Manages conversation folders and tags', () async {
      final service = ConversationMetadataService();
      final conv = Conversation(
        id: 'c3',
        title: 'Treasury Allocation 2026',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await service.setFolder('c3', 'Treasury & Finance');
      await service.setTags('c3', ['Capital Allocation', 'Dual-Key', 'Q3']);

      final decorated = await service.applyMetadata([conv]);
      expect(decorated.first.folder, equals('Treasury & Finance'));
      expect(decorated.first.tags, containsAll(['Capital Allocation', 'Dual-Key', 'Q3']));

      // Clear folder
      await service.setFolder('c3', null);
      final cleared = await service.applyMetadata([conv]);
      expect(cleared.first.folder, isNull);
    });
  });

  group('Module B: Conversation Exporter (Markdown & Pure-Dart Vector PDF)', () {
    final sampleConv = Conversation(
      id: 'conv-export-test',
      title: 'Q3 Treasury Rebalancing Consultation',
      createdAt: DateTime(2026, 10, 20, 14, 30),
      updatedAt: DateTime(2026, 10, 20, 15, 0),
      messages: [
        ChatMessage(
          id: 'm1',
          role: MessageRole.user,
          text: 'What is our approved liquidity allocation for sovereign notes?',
          createdAt: DateTime(2026, 10, 20, 14, 31),
          status: MessageStatus.done,
        ),
        ChatMessage(
          id: 'm2',
          role: MessageRole.assistant,
          text: 'The committee approved \$45M in sovereign notes with a 3.8x interest coverage covenant.',
          createdAt: DateTime(2026, 10, 20, 14, 32),
          status: MessageStatus.done,
        ),
      ],
    );

    test('Generates publication-grade Markdown export with metadata and messages', () {
      final md = ConversationExporter.exportToMarkdown(sampleConv);

      expect(md, contains('# Q3 Treasury Rebalancing Consultation'));
      expect(md, contains('HiTech Sovereign Intelligence Transcript'));
      expect(md, contains('### 👤 Executive User'));
      expect(md, contains('What is our approved liquidity allocation'));
      expect(md, contains('### 🤖 HiTech Luxury Core'));
      expect(md, contains('\$45M in sovereign notes'));
    });

    test('Generates valid pure-Dart vector PDF 1.4 binary document', () {
      final pdfBytes = ConversationExporter.exportToPdf(sampleConv);

      expect(pdfBytes, isNotNull);
      expect(pdfBytes.length, greaterThan(100));

      final pdfString = String.fromCharCodes(pdfBytes);
      expect(pdfString.startsWith('%PDF-1.4'), isTrue);
      expect(pdfString.contains('%%EOF'), isTrue);
      expect(pdfString.contains('/Font'), isTrue);
      expect(pdfString.contains('Executive Transcript'), isTrue);
    });

    test('Guards Private Vault conversations from export without vault unlock', () {
      final normalConv = sampleConv;
      expect(ConversationExporter.requiresVaultUnlock(normalConv, false), isFalse);

      final vaultConv = sampleConv.copyWith(
        isVault: true,
        title: 'Private Vault: Sovereign Key Custody',
      );
      expect(ConversationExporter.requiresVaultUnlock(vaultConv, false), isTrue);
      expect(ConversationExporter.requiresVaultUnlock(vaultConv, true), isFalse);
    });
  });
}
