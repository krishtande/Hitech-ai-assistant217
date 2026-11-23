import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// Extracts structured text from Microsoft Word (.docx) documents on-device
class DocxTextExtractor {
  static String extract(Uint8List bytes) {
    try {
      final archive = ZipDecoder().decodeBytes(bytes);
      final documentFile = archive.findFile('word/document.xml');
      if (documentFile == null) {
        return '';
      }

      final contentBytes = documentFile.content as List<int>;
      final xmlString = utf8.decode(contentBytes);
      final document = XmlDocument.parse(xmlString);

      final buffer = StringBuffer();
      // Iterate over paragraph elements (<w:p>) to preserve paragraph line breaks
      final paragraphs = document.findAllElements('w:p');
      for (final p in paragraphs) {
        final textElements = p.findAllElements('w:t');
        final pText = textElements.map((t) => t.innerText).join();
        if (pText.trim().isNotEmpty) {
          buffer.writeln(pText);
        }
      }

      final result = buffer.toString().trim();
      if (result.isNotEmpty) {
        return result;
      }

      // Fallback: extract all text nodes
      final allTexts = document.findAllElements('w:t').map((e) => e.innerText).join(' ');
      return allTexts.trim();
    } catch (e) {
      return 'Error extracting DOCX content: $e';
    }
  }
}
