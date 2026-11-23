import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'package:hitech/features/documents/models/attached_document.dart';
import 'package:hitech/features/documents/services/document_chunker.dart';
import 'package:hitech/features/documents/services/docx_text_extractor.dart';
import 'package:hitech/features/documents/services/pdf_text_extractor.dart';
import 'package:hitech/features/documents/services/plain_text_extractor.dart';

/// Central coordinator for file picking, text extraction, and chunking
class DocumentExtractionService {
  final DocumentChunker _chunker;
  static const _uuid = Uuid();

  DocumentExtractionService({DocumentChunker? chunker})
      : _chunker = chunker ?? const DocumentChunker();

  /// Picks a document via system picker (PDF, DOCX, TXT, MD, CSV, JSON, PNG, JPG)
  Future<AttachedDocument?> pickDocument() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'docx', 'txt', 'md', 'json', 'csv', 'png', 'jpg', 'jpeg'],
        withData: true,
      );

      if (result == null || result.files.isEmpty) {
        return null;
      }

      final file = result.files.first;
      Uint8List? bytes = file.bytes;

      if ((bytes == null || bytes.isEmpty) && file.path != null && !kIsWeb) {
        try {
          final ioFile = File(file.path!);
          if (await ioFile.exists()) {
            bytes = await ioFile.readAsBytes();
          }
        } catch (_) {}
      }

      if (bytes == null && file.path == null) {
        return null;
      }

      return processFileBytes(
        name: file.name,
        bytes: bytes ?? Uint8List(0),
        path: file.path,
        sizeBytes: file.size,
      );
    } catch (_) {
      return null;
    }
  }

  /// Processes raw file bytes and extracts structured text, page count, and chunks
  AttachedDocument processFileBytes({
    required String name,
    required Uint8List bytes,
    String? path,
    int? sizeBytes,
  }) {
    final ext = (name.split('.').lastOrNull ?? '').toLowerCase();
    final size = sizeBytes ?? bytes.length;
    final id = _uuid.v4();

    String extractedText = '';
    int pageCount = 1;
    List<String> pageSegments = [];

    switch (ext) {
      case 'pdf':
        final pdfRes = PdfTextExtractor.extract(bytes);
        extractedText = pdfRes.text;
        pageCount = pdfRes.pageCount;
        pageSegments = pdfRes.pages;
        break;

      case 'docx':
        extractedText = DocxTextExtractor.extract(bytes);
        // Estimate pages for docx: ~3000 chars per standard page
        pageCount = (extractedText.length / 3000).ceil().clamp(1, 999);
        break;

      case 'txt':
      case 'md':
      case 'json':
      case 'csv':
        extractedText = PlainTextExtractor.extract(bytes);
        pageCount = (extractedText.length / 3000).ceil().clamp(1, 999);
        break;

      case 'png':
      case 'jpg':
      case 'jpeg':
      case 'webp':
        extractedText = '[Image Attachment: $name (${(size / 1024).toStringAsFixed(1)} KB)]';
        pageCount = 1;
        break;

      default:
        extractedText = PlainTextExtractor.extract(bytes);
        pageCount = 1;
    }

    final chunks = _chunker.chunkText(
      text: extractedText,
      pages: pageSegments,
    );

    return AttachedDocument(
      id: id,
      name: name,
      path: path,
      bytes: bytes,
      extension: ext,
      sizeBytes: size,
      pageCount: pageCount,
      extractedText: extractedText,
      chunks: chunks,
    );
  }
}
