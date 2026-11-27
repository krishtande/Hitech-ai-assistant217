import 'package:hitech/features/documents/models/document_chunk.dart';

/// Intelligent document chunker that splits text while preserving paragraph and sentence boundaries
class DocumentChunker {
  final int targetChunkSize;
  final int overlap;

  const DocumentChunker({
    this.targetChunkSize = 600,
    this.overlap = 100,
  });

  List<DocumentChunk> chunkText({
    required String text,
    List<String> pages = const [],
  }) {
    if (text.trim().isEmpty) return const [];

    final chunks = <DocumentChunk>[];
    int chunkIndex = 0;

    // If explicit page list is provided (e.g. from PDF extractor)
    if (pages.length > 1) {
      for (int pageIdx = 0; pageIdx < pages.length; pageIdx++) {
        final pageText = pages[pageIdx].trim();
        if (pageText.isEmpty) continue;

        final pageChunks = _chunkSingleString(pageText);
        for (final chunkText in pageChunks) {
          chunks.add(DocumentChunk(
            index: chunkIndex++,
            pageNumber: pageIdx + 1,
            text: chunkText,
            tokenEstimate: _estimateTokens(chunkText),
            sectionTitle: _detectSectionTitle(chunkText),
          ));
        }
      }
      return chunks;
    }

    // Single document text with paragraph/window chunking
    final rawChunks = _chunkSingleString(text);
    String? rollingSection;
    for (int i = 0; i < rawChunks.length; i++) {
      // Estimate page number: ~2000 chars per page
      final estimatedPage = (i * (targetChunkSize - overlap) ~/ 2000) + 1;
      rollingSection = _detectSectionTitle(rawChunks[i]) ?? rollingSection;
      chunks.add(DocumentChunk(
        index: i,
        pageNumber: estimatedPage,
        text: rawChunks[i],
        tokenEstimate: _estimateTokens(rawChunks[i]),
        sectionTitle: rollingSection,
      ));
    }

    return chunks;
  }

  static String? _detectSectionTitle(String chunkText) {
    final lines = chunkText.split('\n');
    for (final rawLine in lines.take(4)) {
      final line = rawLine.trim();
      if (line.isEmpty || line.length > 72) continue;
      if (line.startsWith('#')) {
        return line.replaceFirst(RegExp(r'^#+\s*'), '').trim();
      }
      final secMatch = RegExp(
        r'^(?:Section|Chapter|Part|Module|अध्याय|भाग)\s+[\w\d.:-]+(?:\s*[:\-–]\s*.+)?$',
        caseSensitive: false,
      ).firstMatch(line);
      if (secMatch != null) return secMatch.group(0)!.trim();

      final colonIdx = line.indexOf(':');
      if (colonIdx > 3 && colonIdx < 36 && !line.toLowerCase().startsWith('page ')) {
        return line.substring(0, colonIdx).trim();
      }
    }
    return null;
  }

  List<String> _chunkSingleString(String text) {
    if (text.length <= targetChunkSize) {
      return [text.trim()];
    }

    final result = <String>[];
    int start = 0;

    while (start < text.length) {
      int end = start + targetChunkSize;
      if (end >= text.length) {
        final remaining = text.substring(start).trim();
        if (remaining.isNotEmpty) {
          result.add(remaining);
        }
        break;
      }

      // Try to break at a paragraph or sentence boundary
      int breakIndex = text.lastIndexOf('\n', end);
      if (breakIndex <= start + overlap) {
        breakIndex = text.lastIndexOf('. ', end);
      }
      if (breakIndex <= start + overlap) {
        breakIndex = text.lastIndexOf(' ', end);
      }
      if (breakIndex <= start) {
        breakIndex = end;
      } else {
        breakIndex += 1; // include punctuation or space
      }

      final chunk = text.substring(start, breakIndex).trim();
      if (chunk.isNotEmpty) {
        result.add(chunk);
      }

      start = breakIndex - overlap;
      if (start < 0) start = 0;
      if (start >= text.length) break;
      // Prevent infinite loop if no progress is made
      if (start <= result.length * 10 && breakIndex == end) {
        start = end;
      }
    }

    return result;
  }

  static int _estimateTokens(String text) {
    return text.trim().split(RegExp(r'\s+')).length;
  }
}
