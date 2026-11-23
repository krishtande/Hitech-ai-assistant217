import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';

class PdfExtractionResult {
  final String text;
  final int pageCount;
  final List<String> pages;

  const PdfExtractionResult({
    required this.text,
    required this.pageCount,
    required this.pages,
  });
}

/// Robust on-device pure-Dart PDF text and page extractor
class PdfTextExtractor {
  static PdfExtractionResult extract(Uint8List bytes) {
    try {
      final rawString = latin1.decode(bytes);

      // 1. Detect page count
      int pageCount = 1;
      final pagesCountRegex = RegExp(r'/Type\s*/Pages.*?/Count\s+(\d+)', dotAll: true);
      final matchCount = pagesCountRegex.firstMatch(rawString);
      if (matchCount != null) {
        pageCount = int.tryParse(matchCount.group(1) ?? '1') ?? 1;
      } else {
        final pageMatches = RegExp(r'/Type\s*/Page\b').allMatches(rawString);
        if (pageMatches.isNotEmpty) {
          pageCount = pageMatches.length;
        }
      }

      // 2. Extract streams
      final pagesList = <String>[];
      final fullTextBuffer = StringBuffer();

      // Look for stream ... endstream blocks
      final streamRegex = RegExp(r'stream[\r\n]+(.*?)[\r\n]+endstream', dotAll: true);
      final streamMatches = streamRegex.allMatches(rawString);

      for (final sm in streamMatches) {
        final streamContent = sm.group(1);
        if (streamContent == null || streamContent.isEmpty) continue;

        String? uncompressed;
        // Attempt FlateDecode decompression if compressed
        try {
          final streamBytes = Uint8List.fromList(streamContent.codeUnits);
          final decompressed = const ZLibDecoder().decodeBytes(streamBytes);
          uncompressed = utf8.decode(decompressed, allowMalformed: true);
        } catch (_) {
          uncompressed = streamContent;
        }

        final extracted = _extractTextFromPdfStream(uncompressed);
        if (extracted.trim().isNotEmpty) {
          pagesList.add(extracted.trim());
          fullTextBuffer.writeln(extracted.trim());
          fullTextBuffer.writeln();
        }
      }

      var text = fullTextBuffer.toString().trim();

      // 3. Fallback if stream extraction yielded empty text: extract parenthesized string literals
      if (text.isEmpty) {
        final literalRegex = RegExp(r'\(([^)]+)\)\s*(?:Tj|\x27|\x22)');
        final matches = literalRegex.allMatches(rawString);
        final fallbackBuffer = StringBuffer();
        for (final m in matches) {
          final str = m.group(1);
          if (str != null && str.trim().isNotEmpty) {
            fallbackBuffer.write('$str ');
          }
        }
        text = fallbackBuffer.toString().trim();
        if (text.isNotEmpty && pagesList.isEmpty) {
          pagesList.add(text);
        }
      }

      if (pagesList.isEmpty) {
        pagesList.add(text);
      }

      return PdfExtractionResult(
        text: text,
        pageCount: pageCount > pagesList.length ? pageCount : pagesList.length,
        pages: pagesList,
      );
    } catch (e) {
      return PdfExtractionResult(
        text: 'Error extracting PDF text: $e',
        pageCount: 1,
        pages: ['Error extracting PDF text: $e'],
      );
    }
  }

  static String _extractTextFromPdfStream(String stream) {
    final buffer = StringBuffer();

    // Check BT ... ET text blocks
    final btRegex = RegExp(r'BT(.*?)ET', dotAll: true);
    final btMatches = btRegex.allMatches(stream);

    for (final bt in btMatches) {
      final block = bt.group(1) ?? '';

      // Match TJ array: [(Hello) 20 (World)] TJ
      final tjArrayRegex = RegExp(r'\[(.*?)\]\s*TJ', dotAll: true);
      final tjMatches = tjArrayRegex.allMatches(block);
      for (final tj in tjMatches) {
        final arrayContent = tj.group(1) ?? '';
        final strRegex = RegExp(r'\((.*?)\)');
        for (final sm in strRegex.allMatches(arrayContent)) {
          final s = sm.group(1);
          if (s != null) buffer.write(s);
        }
        buffer.write(' ');
      }

      // Match Tj string: (Hello) Tj
      final tjStringRegex = RegExp(r'\((.*?)\)\s*Tj');
      for (final tj in tjStringRegex.allMatches(block)) {
        final s = tj.group(1);
        if (s != null) buffer.write('$s ');
      }

      buffer.writeln();
    }

    return buffer.toString().trim();
  }
}
