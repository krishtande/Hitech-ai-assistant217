/// Representation of an excerpt/chunk of a document used for local BM25 ranking and citation
class DocumentChunk {
  final int index;
  final int pageNumber;
  final String text;
  final int tokenEstimate;

  const DocumentChunk({
    required this.index,
    required this.pageNumber,
    required this.text,
    required this.tokenEstimate,
  });

  Map<String, dynamic> toJson() => {
        'index': index,
        'pageNumber': pageNumber,
        'text': text,
        'tokenEstimate': tokenEstimate,
      };

  factory DocumentChunk.fromJson(Map<String, dynamic> json) => DocumentChunk(
        index: json['index'] as int,
        pageNumber: json['pageNumber'] as int? ?? 1,
        text: json['text'] as String,
        tokenEstimate: json['tokenEstimate'] as int? ?? (json['text'] as String).length ~/ 4,
      );
}
