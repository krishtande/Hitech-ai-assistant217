import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/features/documents/models/attached_document.dart';
import 'package:hitech/features/documents/services/document_extraction_service.dart';
import 'package:hitech/features/documents/services/local_bm25_ranker.dart';
import 'package:hitech/features/documents/state/document_controller.dart';

const String _kSavedDocsPrefsKey = 'hitech_saved_documents_v1';
const int _kMaxFileBytes = 25 * 1024 * 1024; // 25 MB safety bound

class DocumentLibraryState {
  final List<AttachedDocument> documents;
  final bool isLoading;
  final bool isProcessing;
  final double processingProgress;
  final String? processingMessage;
  final String? errorMessage;

  const DocumentLibraryState({
    this.documents = const [],
    this.isLoading = true,
    this.isProcessing = false,
    this.processingProgress = 0.0,
    this.processingMessage,
    this.errorMessage,
  });

  DocumentLibraryState copyWith({
    List<AttachedDocument>? documents,
    bool? isLoading,
    bool? isProcessing,
    double? processingProgress,
    String? processingMessage,
    bool clearProcessingMessage = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return DocumentLibraryState(
      documents: documents ?? this.documents,
      isLoading: isLoading ?? this.isLoading,
      isProcessing: isProcessing ?? this.isProcessing,
      processingProgress: processingProgress ?? this.processingProgress,
      processingMessage:
          clearProcessingMessage ? null : (processingMessage ?? this.processingMessage),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final documentLibraryProvider =
    StateNotifierProvider<DocumentLibraryController, DocumentLibraryState>((ref) {
  final extractor = ref.watch(documentExtractionServiceProvider);
  final ranker = ref.watch(localBm25RankerProvider);
  return DocumentLibraryController(ref, extractor, ranker);
});

/// Persistent Document Library controller managing uploads, notes, progress, deletion, and grounded prompts.
class DocumentLibraryController extends StateNotifier<DocumentLibraryState> {
  final Ref _ref;
  final DocumentExtractionService _extractor;
  final LocalBm25Ranker _ranker;

  DocumentLibraryController(this._ref, this._extractor, this._ranker)
      : super(const DocumentLibraryState()) {
    loadSavedDocuments();
  }

  Future<void> loadSavedDocuments() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kSavedDocsPrefsKey);
      if (raw != null && raw.isNotEmpty) {
        final list = jsonDecode(raw) as List<dynamic>;
        final parsed = list
            .map((e) => AttachedDocument.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        if (mounted) {
          state = state.copyWith(documents: parsed, isLoading: false);
        }
        return;
      }
    } catch (e) {
      debugPrint('[DocumentLibrary] Failed loading saved documents: $e');
    }
    if (mounted) {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<void> _persistDocuments() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(state.documents.map((d) => d.toJson()).toList());
      await prefs.setString(_kSavedDocsPrefsKey, encoded);
    } catch (e) {
      debugPrint('[DocumentLibrary] Failed persisting documents: $e');
    }
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }

  static bool isGroundedPrompt(String text) =>
      text.contains('=== ATTACHED DOCUMENT CONTEXT ===');

  static String? extractDocumentNameFromPrompt(String text) {
    if (!isGroundedPrompt(text)) return null;
    return RegExp(r'Document Name:\s*"([^"]+)"').firstMatch(text)?.group(1);
  }

  static String extractUserQueryFromPrompt(String text) {
    if (!isGroundedPrompt(text)) return text;
    final m = RegExp(r'User Query:\s*(.*)$', dotAll: true).firstMatch(text);
    return (m?.group(1) ?? text).trim();
  }

  static bool _hasExtractionFailure(String extractedText) {
    final trimmed = extractedText.trim();
    return trimmed.isEmpty ||
        trimmed.startsWith('[No readable text extracted') ||
        trimmed.startsWith('[Document parsing error') ||
        trimmed.startsWith('Error extracting PDF text:') ||
        trimmed.startsWith('Error extracting DOCX content:');
  }

  /// Picks a document via file_picker with step-by-step progress reporting and error handling.
  Future<AttachedDocument?> pickAndUploadDocument({bool attachToChat = true}) async {
    state = state.copyWith(
      isProcessing: true,
      processingProgress: 0.15,
      processingMessage: 'Waiting for file selection...',
      clearError: true,
    );

    try {
      final picked = await _extractor.pickDocument(
        onProgress: (progress, message) {
          if (mounted) {
            state = state.copyWith(
              isProcessing: true,
              processingProgress: progress,
              processingMessage: message,
            );
          }
        },
      );
      if (picked == null) {
        state = state.copyWith(
          isProcessing: false,
          processingProgress: 0.0,
          clearProcessingMessage: true,
        );
        return null;
      }

      if (picked.sizeBytes > _kMaxFileBytes) {
        state = state.copyWith(
          isProcessing: false,
          processingProgress: 0.0,
          clearProcessingMessage: true,
          errorMessage:
              'File "${picked.name}" (${picked.formattedSize}) exceeds the 25 MB limit. Please upload a smaller document.',
        );
        return null;
      }

      if (_hasExtractionFailure(picked.extractedText)) {
        state = state.copyWith(
          isProcessing: false,
          processingProgress: 0.0,
          clearProcessingMessage: true,
          errorMessage:
              'Could not extract readable text from "${picked.name}". For scanned PDFs, try pasting text into Create Text Note or upload a searchable PDF/TXT file.',
        );
        return null;
      }

      state = state.copyWith(
        processingProgress: 0.9,
        processingMessage: 'Indexing ${picked.chunks.length} sections (${picked.pageCount} pages)...',
      );
      await Future<void>.delayed(const Duration(milliseconds: 40));

      final updated = [picked, ...state.documents.where((d) => d.id != picked.id)];
      state = state.copyWith(
        documents: updated,
        isProcessing: false,
        processingProgress: 1.0,
        clearProcessingMessage: true,
      );
      await _persistDocuments();

      if (attachToChat) {
        _ref.read(activeAttachedDocumentProvider.notifier).state = picked;
      }
      return picked;
    } catch (e) {
      state = state.copyWith(
        isProcessing: false,
        processingProgress: 0.0,
        clearProcessingMessage: true,
        errorMessage: 'Failed to read document: $e',
      );
      return null;
    }
  }

  /// Processes raw file bytes with progress notifications (used by drag-drop, tests, and presets).
  Future<AttachedDocument?> uploadBytes({
    required String name,
    required Uint8List bytes,
    String? path,
    bool attachToChat = false,
  }) async {
    if (bytes.isEmpty) {
      state = state.copyWith(errorMessage: 'The file "$name" is empty.');
      return null;
    }
    if (bytes.length > _kMaxFileBytes) {
      state = state.copyWith(
        errorMessage: 'File "$name" exceeds the 25 MB size limit.',
      );
      return null;
    }

    state = state.copyWith(
      isProcessing: true,
      processingProgress: 0.25,
      processingMessage: 'Extracting text from $name...',
      clearError: true,
    );

    try {
      final doc = await _extractor.processFileBytesAsync(
        name: name,
        bytes: bytes,
        path: path,
        onProgress: (progress, message) {
          if (mounted) {
            state = state.copyWith(
              isProcessing: true,
              processingProgress: progress,
              processingMessage: message,
            );
          }
        },
      );

      if (_hasExtractionFailure(doc.extractedText)) {
        state = state.copyWith(
          isProcessing: false,
          processingProgress: 0.0,
          clearProcessingMessage: true,
          errorMessage:
              'No readable text could be extracted from "$name". Please upload a text-based PDF, TXT, MD, or DOCX file.',
        );
        return null;
      }

      state = state.copyWith(
        processingProgress: 0.9,
        processingMessage: 'Saving ${doc.chunks.length} searchable chunks...',
      );

      final updated = [
        doc,
        ...state.documents.where((d) => d.name != doc.name),
      ];
      state = state.copyWith(
        documents: updated,
        isProcessing: false,
        processingProgress: 1.0,
        clearProcessingMessage: true,
      );
      await _persistDocuments();

      if (attachToChat) {
        _ref.read(activeAttachedDocumentProvider.notifier).state = doc;
      }
      return doc;
    } catch (e) {
      state = state.copyWith(
        isProcessing: false,
        processingProgress: 0.0,
        clearProcessingMessage: true,
        errorMessage: 'Error processing "$name": $e',
      );
      return null;
    }
  }

  /// Creates and indexes a plain text note directly in the Documents Library.
  Future<AttachedDocument?> createTextNote({
    required String title,
    required String content,
    bool attachToChat = false,
  }) async {
    final sanitized = (title.trim().isEmpty ? 'Untitled Note' : title.trim())
        .replaceAll(RegExp(r'[\\/:*?"<>|]+'), '_')
        .trim();
    final safeName = sanitized.toLowerCase().endsWith('.txt') ||
            sanitized.toLowerCase().endsWith('.md')
        ? sanitized
        : '$sanitized.txt';

    final cleanBody = content.trim();
    if (cleanBody.isEmpty) {
      state = state.copyWith(errorMessage: 'Note content cannot be empty.');
      return null;
    }

    return uploadBytes(
      name: safeName,
      bytes: Uint8List.fromList(utf8.encode(cleanBody)),
      attachToChat: attachToChat,
    );
  }

  /// Selects a saved document as the active chat context document.
  AttachedDocument? selectDocumentForChat(String id) {
    final doc = state.documents.where((d) => d.id == id).firstOrNull;
    if (doc != null) {
      _ref.read(activeAttachedDocumentProvider.notifier).state = doc;
    }
    return doc;
  }

  Future<void> deleteDocument(String id) async {
    final active = _ref.read(activeAttachedDocumentProvider);
    if (active?.id == id) {
      _ref.read(activeAttachedDocumentProvider.notifier).state = null;
    }
    state = state.copyWith(
      documents: state.documents.where((d) => d.id != id).toList(),
    );
    await _persistDocuments();
  }

  /// Builds a strictly grounded prompt with "Source: Page X / Section" citation instructions.
  String buildGroundedPrompt({
    required AttachedDocument doc,
    required String userPrompt,
    String? languageDirective,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('=== ATTACHED DOCUMENT CONTEXT ===');
    buffer.writeln('Document Name: "${doc.name}"');
    buffer.writeln('Total Pages: ${doc.pageCount} | Size: ${doc.formattedSize}');
    buffer.writeln();

    if (doc.isSmall && doc.chunks.length <= 6) {
      buffer.writeln('--- Full Document Content ---');
      if (doc.chunks.isEmpty) {
        buffer.writeln(doc.extractedText);
      } else {
        for (int i = 0; i < doc.chunks.length; i++) {
          final c = doc.chunks[i];
          buffer.writeln('[Source: ${c.sourceLabel}]');
          buffer.writeln(c.text);
          buffer.writeln();
        }
      }
      buffer.writeln('--- End of Document ---');
    } else {
      final topChunks = _ranker.rank(
        chunks: doc.chunks,
        query: userPrompt,
        topK: 5,
      );
      buffer.writeln('--- Relevant Document Excerpts (${topChunks.length} of ${doc.chunks.length} sections) ---');
      for (int i = 0; i < topChunks.length; i++) {
        final ranked = topChunks[i];
        buffer.writeln('[Excerpt ${i + 1} - ${ranked.chunk.sourceLabel}] [Page ${ranked.chunk.pageNumber}]:');
        buffer.writeln(ranked.chunk.text);
        buffer.writeln();
      }
      buffer.writeln('--- End of Excerpts ---');
    }

    buffer.writeln();
    buffer.writeln('=== STRICT GROUNDED DOCUMENT Q&A RULES ===');
    buffer.writeln('1. Answer the user query STRICTLY AND ONLY using facts present in the attached document above.');
    buffer.writeln('2. DO NOT use outside knowledge or invent missing numbers/dates.');
    buffer.writeln('3. Always include explicit source citations for each point using format `Source: Page X` (and `[Page X]` inline).');
    buffer.writeln('4. If the answer cannot be found in the document text, say clearly: "The attached document does not contain this information."');
    if (languageDirective != null && languageDirective.isNotEmpty) {
      buffer.writeln('5. $languageDirective');
    }
    buffer.writeln('===========================================');
    buffer.writeln();
    buffer.writeln('User Query: $userPrompt');

    return buffer.toString();
  }
}
