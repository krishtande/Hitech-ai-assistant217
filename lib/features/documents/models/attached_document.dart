import 'dart:typed_data';
import 'package:hitech/features/documents/models/document_chunk.dart';

/// Representation of an attached document in a chat or vault session
class AttachedDocument {
  final String id;
  final String name;
  final String? path;
  final Uint8List? bytes;
  final String extension;
  final int sizeBytes;
  final int pageCount;
  final String extractedText;
  final List<DocumentChunk> chunks;

  const AttachedDocument({
    required this.id,
    required this.name,
    this.path,
    this.bytes,
    required this.extension,
    required this.sizeBytes,
    required this.pageCount,
    required this.extractedText,
    this.chunks = const [],
  });

  String get formattedSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  int get wordCount => extractedText.trim().isEmpty
      ? 0
      : extractedText.trim().split(RegExp(r'\s+')).length;

  /// Documents under ~800 words (~3200 chars) are included directly in context
  bool get isSmall => extractedText.length <= 3200;

  AttachedDocument copyWith({
    String? id,
    String? name,
    String? path,
    Uint8List? bytes,
    String? extension,
    int? sizeBytes,
    int? pageCount,
    String? extractedText,
    List<DocumentChunk>? chunks,
  }) {
    return AttachedDocument(
      id: id ?? this.id,
      name: name ?? this.name,
      path: path ?? this.path,
      bytes: bytes ?? this.bytes,
      extension: extension ?? this.extension,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      pageCount: pageCount ?? this.pageCount,
      extractedText: extractedText ?? this.extractedText,
      chunks: chunks ?? this.chunks,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'path': path,
        'extension': extension,
        'sizeBytes': sizeBytes,
        'pageCount': pageCount,
        'extractedText': extractedText,
        'chunks': chunks.map((c) => c.toJson()).toList(),
      };

  factory AttachedDocument.fromJson(Map<String, dynamic> json) => AttachedDocument(
        id: json['id'] as String,
        name: json['name'] as String,
        path: json['path'] as String?,
        extension: json['extension'] as String,
        sizeBytes: json['sizeBytes'] as int,
        pageCount: json['pageCount'] as int? ?? 1,
        extractedText: json['extractedText'] as String,
        chunks: (json['chunks'] as List<dynamic>?)
                ?.map((c) => DocumentChunk.fromJson(c as Map<String, dynamic>))
                .toList() ??
            const [],
      );
}
