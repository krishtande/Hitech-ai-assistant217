import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hitech/core/ai/mock_ai_provider.dart';
import 'package:hitech/features/documents/models/attached_document.dart';
import 'package:hitech/features/documents/models/document_chunk.dart';
import 'package:hitech/features/documents/presentation/widgets/attached_document_bar.dart';
import 'package:hitech/features/documents/presentation/widgets/citation_excerpt_sheet.dart';
import 'package:hitech/features/documents/services/document_chunker.dart';
import 'package:hitech/features/documents/services/docx_text_extractor.dart';
import 'package:hitech/features/documents/services/local_bm25_ranker.dart';
import 'package:hitech/features/documents/services/pdf_text_extractor.dart';
import 'package:hitech/features/documents/services/plain_text_extractor.dart';
import 'package:hitech/features/documents/state/document_controller.dart';
import 'package:hitech/models/chat_message.dart';

void main() {
  group('Module A: Text Extraction Services', () {
    test('PlainTextExtractor extracts UTF-8 and Latin-1 strings', () {
      const content = 'Executive Briefing: Sovereign Strategy\nPage 2: Risk bounds';
      final bytes = Uint8List.fromList(utf8.encode(content));

      final text = PlainTextExtractor.extract(bytes);
      expect(text, contains('Executive Briefing'));
      expect(text, contains('Page 2: Risk bounds'));
    });

    test('DocxTextExtractor extracts text from word/document.xml in zip archive', () {
      final archive = Archive();
      const xmlContent = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:body>
    <w:p><w:r><w:t>Quarterly Liquidity Report</w:t></w:r></w:p>
    <w:p><w:r><w:t>Tier-1 Capital ratio stands at 18.4%.</w:t></w:r></w:p>
  </w:body>
</w:document>''';
      final xmlBytes = utf8.encode(xmlContent);
      archive.addFile(ArchiveFile('word/document.xml', xmlBytes.length, xmlBytes));
      final zipBytes = ZipEncoder().encode(archive);
      expect(zipBytes, isNotNull);

      final text = DocxTextExtractor.extract(Uint8List.fromList(zipBytes));
      expect(text, contains('Quarterly Liquidity Report'));
      expect(text, contains('Tier-1 Capital ratio stands at 18.4%.'));
    });

    test('PdfTextExtractor extracts plain text streams and detects page markers', () {
      const mockPdf = '''%PDF-1.4
1 0 obj << /Type /Page >> endobj
2 0 obj << /Type /Page >> endobj
stream
BT
/F1 12 Tf
(Sovereign Portfolio Holdings 2026) Tj
ET
endstream
%%EOF''';
      final bytes = Uint8List.fromList(utf8.encode(mockPdf));

      final result = PdfTextExtractor.extract(bytes);
      expect(result.text, contains('Sovereign Portfolio Holdings 2026'));
      expect(result.pageCount, 2);
    });
  });

  group('Module A: Document Chunker & BM25 Ranker', () {
    test('DocumentChunker chunks text and estimates page counts', () {
      const chunker = DocumentChunker(targetChunkSize: 200, overlap: 50);
      final buffer = StringBuffer();
      for (int i = 1; i <= 5; i++) {
        buffer.writeln('Page $i: Executive notes for chapter $i. Key sovereign covenants and capital metrics.');
        buffer.writeln('Additional paragraph detail expanding on the strategic liquidity guidelines.');
      }

      final chunks = chunker.chunkText(text: buffer.toString());
      expect(chunks.length, greaterThan(1));
      expect(chunks.first.pageNumber, 1);
    });

    test('LocalBm25Ranker ranks most relevant chunks top-K', () {
      const ranker = LocalBm25Ranker();
      final chunks = [
        const DocumentChunk(
          index: 0,
          pageNumber: 1,
          text: 'The weather forecast for Geneva is clear skies and light breeze.',
          tokenEstimate: 20,
        ),
        const DocumentChunk(
          index: 1,
          pageNumber: 2,
          text: 'Treasury liquidity allocation reached \$45,000,000 across tier-1 sovereign bonds.',
          tokenEstimate: 25,
        ),
        const DocumentChunk(
          index: 2,
          pageNumber: 3,
          text: 'Hardware security module firmware upgrade completed with dual-key ceremony.',
          tokenEstimate: 20,
        ),
      ];

      final results = ranker.rank(chunks: chunks, query: 'liquidity treasury allocation', topK: 1);
      expect(results.length, 1);
      expect(results.first.chunk.index, 1);
      expect(results.first.chunk.text, contains('Treasury liquidity allocation'));
    });
  });

  group('Module A: Document Controller & Prompt Augmentation', () {
    test('buildDocumentAugmentedPrompt injects direct text for small documents', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final controller = container.read(documentControllerProvider);

      const doc = AttachedDocument(
        id: 'doc-brief',
        name: 'Brief.txt',
        path: '/tmp/Brief.txt',
        extension: 'txt',
        sizeBytes: 400,
        pageCount: 1,
        extractedText: 'Page 1: Project Sovereign launched with \$10M initial seed liquidity.',
        chunks: [
          DocumentChunk(
            index: 0,
            pageNumber: 1,
            text: 'Page 1: Project Sovereign launched with \$10M initial seed liquidity.',
            tokenEstimate: 15,
          ),
        ],
      );

      final augmented = controller.buildDocumentAugmentedPrompt(
        userPrompt: 'What was the seed liquidity?',
        doc: doc,
      );

      expect(augmented, contains('ATTACHED DOCUMENT CONTEXT'));
      expect(augmented, contains('Brief.txt'));
      expect(augmented, contains('Project Sovereign launched with \$10M'));
      expect(augmented, contains('[Page X]'));
      expect(augmented, contains('The attached document does not contain this information.'));
    });

    test('buildDocumentAugmentedPrompt uses BM25 retrieval for large documents', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final controller = container.read(documentControllerProvider);

      final longText = List.generate(80, (i) => 'Page ${(i ~/ 10) + 1}: Section $i detail on sovereign treasury operations.').join('\n');
      const chunker = DocumentChunker();
      final chunks = chunker.chunkText(text: longText);

      final doc = AttachedDocument(
        id: 'doc-report',
        name: 'Comprehensive_Report.pdf',
        path: '/tmp/Comprehensive_Report.pdf',
        extension: 'pdf',
        sizeBytes: 15000,
        pageCount: 8,
        extractedText: longText,
        chunks: chunks,
      );

      expect(doc.isSmall, isFalse);

      final augmented = controller.buildDocumentAugmentedPrompt(
        userPrompt: 'sovereign treasury operations',
        doc: doc,
      );

      expect(augmented, contains('Retrieved Relevant Excerpts (BM25 Ranked)'));
      expect(augmented, contains('Page'));
    });
  });

  group('Module A: Mock AI Provider Document Query Handling', () {
    late MockAiProvider mockAi;

    setUp(() {
      mockAi = MockAiProvider();
    });

    test('Mock AI provides structured summary with page citations', () async {
      const prompt = '''=== ATTACHED DOCUMENT CONTEXT ===
Document Name: "Capital.pdf"
Total Pages: 2 | Size: 1.2 MB

--- Full Document Content ---
Page 1: Approved \$45M liquidity budget for sovereign operations.
Page 2: Dual-key signature required for transfers over \$5M.
--- End of Document ---

=== STRICT EXECUTIVE OPERATING INSTRUCTIONS ===
1. Answer based on document context.
2. Provide citations [Page X].
==============================================

User Query: Summarize this document''';

      final history = [
        ChatMessage(
          id: 'msg-1',
          role: MessageRole.user,
          text: prompt,
          createdAt: DateTime.now(),
          status: MessageStatus.done,
        ),
      ];

      final stream = mockAi.streamReply(history, persona: 'Executive Advisor');
      final chunks = await stream.toList();
      final fullResponse = chunks.join();

      expect(fullResponse, contains('Executive Document Summary'));
      expect(fullResponse, contains('[Page 1]'));
    });

    test('Mock AI answers specific factual questions citing sources', () async {
      const prompt = '''=== ATTACHED DOCUMENT CONTEXT ===
Document Name: "Capital.pdf"
Total Pages: 2 | Size: 1.2 MB

--- Full Document Content ---
Page 1: Approved \$45M liquidity budget for sovereign operations.
Page 2: Risk threshold requires 3.8x interest coverage ratio.
--- End of Document ---

=== STRICT EXECUTIVE OPERATING INSTRUCTIONS ===
1. Answer based on document context.
2. Provide citations [Page X].
==============================================

User Query: What is the required coverage ratio?''';

      final history = [
        ChatMessage(
          id: 'msg-1',
          role: MessageRole.user,
          text: prompt,
          createdAt: DateTime.now(),
          status: MessageStatus.done,
        ),
      ];

      final stream = mockAi.streamReply(history, persona: 'Executive Advisor');
      final chunks = await stream.toList();
      final fullResponse = chunks.join();

      expect(fullResponse, contains('3.8x'));
      expect(fullResponse, contains('[Page 2]'));
    });

    test('Mock AI responds with clear not-found message when content is absent', () async {
      const prompt = '''=== ATTACHED DOCUMENT CONTEXT ===
Document Name: "Report.pdf"
Total Pages: 1 | Size: 500 KB

--- Full Document Content ---
Page 1: Quarterly cloud compute operational expenditures totaled \$12,000.
--- End of Document ---

=== STRICT EXECUTIVE OPERATING INSTRUCTIONS ===
1. If not found, say "The attached document does not contain this information."
==============================================

User Query: What was the revenue from commercial aircraft sales in Brazil?''';

      final history = [
        ChatMessage(
          id: 'msg-1',
          role: MessageRole.user,
          text: prompt,
          createdAt: DateTime.now(),
          status: MessageStatus.done,
        ),
      ];

      final stream = mockAi.streamReply(history, persona: 'Executive Advisor');
      final chunks = await stream.toList();
      final fullResponse = chunks.join();

      expect(fullResponse, contains('The attached document does not contain this information.'));
    });
  });

  group('Module A: UI Widgets', () {
    testWidgets('AttachedDocumentBar displays file metadata and quick action buttons', (tester) async {
      const doc = AttachedDocument(
        id: 'doc-charter',
        name: 'Executive_Charter.pdf',
        path: '/tmp/Executive_Charter.pdf',
        extension: 'pdf',
        sizeBytes: 2500000,
        pageCount: 4,
        extractedText: 'Page 1: Sovereign charter text',
        chunks: [
          DocumentChunk(index: 0, pageNumber: 1, text: 'Charter text', tokenEstimate: 5),
        ],
      );

      bool removed = false;
      String? actionPrompt;

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: AttachedDocumentBar(
              document: doc,
              onRemove: () => removed = true,
              onQuickAction: (act) => actionPrompt = act,
            ),
          ),
        ),
      );

      expect(find.text('Executive_Charter.pdf'), findsOneWidget);
      expect(find.textContaining('4 pages'), findsOneWidget);
      expect(find.textContaining('2.4 MB'), findsOneWidget);
      expect(find.text('ON-DEVICE'), findsOneWidget);

      // Verify quick action chips
      expect(find.textContaining('Summarize'), findsOneWidget);
      expect(find.textContaining('Action Items'), findsOneWidget);

      // Tap Summarize
      await tester.tap(find.textContaining('Summarize'));
      await tester.pumpAndSettle();
      expect(actionPrompt, contains('executive summary'));

      // Tap Remove button
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(removed, isTrue);
    });

    testWidgets('CitationExcerptSheet renders page reference and source passage', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Builder(
            builder: (ctx) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => CitationExcerptSheet.show(
                    ctx,
                    documentName: 'Portfolio_2026.pdf',
                    pageNumber: 3,
                    excerptText: 'Dual-key signature authority requires committee quorum.',
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Source Citation Verification'), findsOneWidget);
      expect(find.textContaining('Portfolio_2026.pdf'), findsOneWidget);
      expect(find.textContaining('Page 3'), findsOneWidget);
      expect(find.textContaining('Dual-key signature authority'), findsOneWidget);
      expect(find.text('Close Excerpt'), findsOneWidget);
    });
  });
}
