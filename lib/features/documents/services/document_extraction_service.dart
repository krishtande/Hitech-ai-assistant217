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

  /// Picks a document via system picker (PDF, DOCX, TXT, MD, CSV, JSON, PNG, JPG).
  /// Returns `null` only when the user cancels selection; throws on read/extraction errors.
  Future<AttachedDocument?> pickDocument({
    void Function(double progress, String message)? onProgress,
  }) async {
    onProgress?.call(0.15, 'Waiting for file selection...');
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'docx', 'txt', 'md', 'json', 'csv', 'png', 'jpg', 'jpeg'],
      withData: true,
    );

    if (result == null || result.files.isEmpty) {
      return null;
    }

    final file = result.files.first;
    onProgress?.call(0.35, 'Reading "${file.name}"...');
    await Future<void>.delayed(const Duration(milliseconds: 16));

    Uint8List? bytes = file.bytes;
    if ((bytes == null || bytes.isEmpty) && file.path != null && !kIsWeb) {
      final ioFile = File(file.path!);
      if (await ioFile.exists()) {
        bytes = await ioFile.readAsBytes();
      }
    }

    if (bytes == null || bytes.isEmpty) {
      throw StateError('Could not read file bytes from "${file.name}".');
    }

    return processFileBytesAsync(
      name: file.name,
      bytes: bytes,
      path: file.path,
      sizeBytes: file.size > 0 ? file.size : bytes.length,
      onProgress: onProgress,
    );
  }

  ({String ext, int size, String text, int pageCount, List<String> pages})
      _extractRawContent({
    required String name,
    required Uint8List bytes,
    int? sizeBytes,
  }) {
    final ext = (name.split('.').lastOrNull ?? '').toLowerCase();
    final size = sizeBytes ?? bytes.length;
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

    return (
      ext: ext,
      size: size,
      text: extractedText,
      pageCount: pageCount,
      pages: pageSegments,
    );
  }

  /// Asynchronous wrapper over [processFileBytes] that yields frames and reports progress for large files.
  Future<AttachedDocument> processFileBytesAsync({
    required String name,
    required Uint8List bytes,
    String? path,
    int? sizeBytes,
    void Function(double progress, String message)? onProgress,
  }) async {
    onProgress?.call(0.50, 'Extracting text from "$name"...');
    await Future<void>.delayed(const Duration(milliseconds: 16));

    final raw = _extractRawContent(name: name, bytes: bytes, sizeBytes: sizeBytes);

    onProgress?.call(0.78, 'Splitting "$name" into searchable chunks...');
    await Future<void>.delayed(const Duration(milliseconds: 16));

    final chunks = _chunker.chunkText(
      text: raw.text,
      pages: raw.pages,
    );

    return AttachedDocument(
      id: _uuid.v4(),
      name: name,
      path: path,
      bytes: bytes,
      extension: raw.ext,
      sizeBytes: raw.size,
      pageCount: raw.pageCount,
      extractedText: raw.text,
      chunks: chunks,
    );
  }

  /// Processes raw file bytes and extracts structured text, page count, and chunks
  AttachedDocument processFileBytes({
    required String name,
    required Uint8List bytes,
    String? path,
    int? sizeBytes,
  }) {
    final raw = _extractRawContent(name: name, bytes: bytes, sizeBytes: sizeBytes);
    final chunks = _chunker.chunkText(
      text: raw.text,
      pages: raw.pages,
    );

    return AttachedDocument(
      id: _uuid.v4(),
      name: name,
      path: path,
      bytes: bytes,
      extension: raw.ext,
      sizeBytes: raw.size,
      pageCount: raw.pageCount,
      extractedText: raw.text,
      chunks: chunks,
    );
  }
}
