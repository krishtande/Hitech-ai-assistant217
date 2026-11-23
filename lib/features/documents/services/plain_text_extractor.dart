import 'dart:convert';
import 'dart:typed_data';

/// Extracts plain text from TXT, MD, CSV, JSON files with encoding fallback
class PlainTextExtractor {
  static String extract(Uint8List bytes) {
    try {
      return utf8.decode(bytes);
    } catch (_) {
      try {
        return latin1.decode(bytes);
      } catch (_) {
        return String.fromCharCodes(bytes);
      }
    }
  }
}
