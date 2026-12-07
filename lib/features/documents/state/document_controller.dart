import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hitech/features/documents/models/attached_document.dart';
import 'package:hitech/features/documents/services/document_chunker.dart';
import 'package:hitech/features/documents/services/document_extraction_service.dart';
import 'package:hitech/features/documents/services/local_bm25_ranker.dart';

final documentExtractionServiceProvider = Provider<DocumentExtractionService>((ref) {
  return DocumentExtractionService(chunker: const DocumentChunker());
});

final localBm25RankerProvider = Provider<LocalBm25Ranker>((ref) {
  return const LocalBm25Ranker();
});

/// Currently attached document in the active chat composer
final activeAttachedDocumentProvider = StateProvider<AttachedDocument?>((ref) => null);

/// Controller managing document lifecycle, drag-and-drop, and prompt augmentation
class DocumentController {
  final Ref _ref;

  DocumentController(this._ref);

  Future<AttachedDocument?> pickAndAttachDocument() async {
    final service = _ref.read(documentExtractionServiceProvider);
    final doc = await service.pickDocument();
    if (doc != null) {
      _ref.read(activeAttachedDocumentProvider.notifier).state = doc;
    }
    return doc;
  }

  AttachedDocument attachFromBytes({
    required String name,
    required Uint8List bytes,
    String? path,
  }) {
    final service = _ref.read(documentExtractionServiceProvider);
    final doc = service.processFileBytes(name: name, bytes: bytes, path: path);
    _ref.read(activeAttachedDocumentProvider.notifier).state = doc;
    return doc;
  }

  void removeAttachment() {
    _ref.read(activeAttachedDocumentProvider.notifier).state = null;
  }

  /// Augments user prompt with document context and strict citation constraints
  String buildDocumentAugmentedPrompt({
    required String userPrompt,
    required AttachedDocument doc,
  }) {
    final buffer = StringBuffer();

    buffer.writeln('=== ATTACHED DOCUMENT CONTEXT ===');
    buffer.writeln('Document Name: "${doc.name}"');
    buffer.writeln('Total Pages: ${doc.pageCount} | Size: ${doc.formattedSize}');
    buffer.writeln();

    if (doc.isSmall) {
      buffer.writeln('--- Full Document Content (with Page Numbers) ---');
      if (doc.chunks.isNotEmpty) {
        for (final chunk in doc.chunks) {
          buffer.writeln('[${chunk.sourceLabel}]');
          buffer.writeln(chunk.text);
          buffer.writeln();
        }
      } else {
        buffer.writeln('[Page 1]');
        buffer.writeln(doc.extractedText);
      }
      buffer.writeln('--- End of Document ---');
    } else {
      // Large document: Retrieve top-K relevant chunks via BM25
      final ranker = _ref.read(localBm25RankerProvider);
      final topChunks = ranker.rank(chunks: doc.chunks, query: userPrompt, topK: 4);

      buffer.writeln('--- Retrieved Relevant Excerpts (BM25 Ranked) ---');
      for (int i = 0; i < topChunks.length; i++) {
        final ranked = topChunks[i];
        buffer.writeln('[Excerpt ${i + 1} - Page ${ranked.chunk.pageNumber}]:');
        buffer.writeln(ranked.chunk.text);
        buffer.writeln();
      }
      buffer.writeln('--- End of Excerpts ---');
    }

    buffer.writeln();
    buffer.writeln('=== DOCUMENT GROUNDING INSTRUCTIONS ===');
    buffer.writeln('1. Answer the user prompt based PRIMARILY on the attached document context above.');
    buffer.writeln('2. Provide accurate citations referring to page numbers (e.g. "[Page X]").');
    buffer.writeln('3. If the provided document does NOT contain the information needed to answer the question, state:');
    buffer.writeln('   "The attached document does not contain this information." Rather than guessing or extrapolating.');
    buffer.writeln('==============================================');
    buffer.writeln();
    buffer.writeln('User Query: $userPrompt');

    return buffer.toString();
  }
}

final documentControllerProvider = Provider<DocumentController>((ref) {
  return DocumentController(ref);
});
