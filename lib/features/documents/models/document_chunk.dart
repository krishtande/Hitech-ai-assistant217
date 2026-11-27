/// Representation of an excerpt/chunk of a document used for local BM25 ranking and citation
class DocumentChunk {
  final int index;
  final int pageNumber;
  final String text;
  final int tokenEstimate;
  final String? sectionTitle;

  const DocumentChunk({
    required this.index,
    required this.pageNumber,
    required this.text,
    required this.tokenEstimate,
    this.sectionTitle,
  });

  /// Formatted source citation label, e.g. "Page 2 • Risk & Covenants"
  String get sourceLabel {
    final sec = sectionTitle?.trim();
    if (sec != null && sec.isNotEmpty) {
      return 'Page $pageNumber • $sec';
    }
    return 'Page $pageNumber';
  }

  Map<String, dynamic> toJson() => {
        'index': index,
        'pageNumber': pageNumber,
        'text': text,
        'tokenEstimate': tokenEstimate,
        if (sectionTitle != null) 'sectionTitle': sectionTitle,
      };

  factory DocumentChunk.fromJson(Map<String, dynamic> json) => DocumentChunk(
        index: json['index'] as int,
        pageNumber: json['pageNumber'] as int? ?? 1,
        text: json['text'] as String,
        tokenEstimate: json['tokenEstimate'] as int? ?? (json['text'] as String).length ~/ 4,
        sectionTitle: json['sectionTitle'] as String?,
      );
}
