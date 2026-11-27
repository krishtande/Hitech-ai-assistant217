import 'dart:math';
import 'package:hitech/features/documents/models/document_chunk.dart';

class RankedChunk {
  final DocumentChunk chunk;
  final double score;

  const RankedChunk({
    required this.chunk,
    required this.score,
  });
}

/// On-device Okapi BM25 text retrieval ranker for document chunks
class LocalBm25Ranker {
  final double k1;
  final double b;

  const LocalBm25Ranker({
    this.k1 = 1.5,
    this.b = 0.75,
  });

  /// Common English stopwords to avoid spurious matches
  static const Set<String> _stopwords = {
    'a', 'an', 'and', 'are', 'as', 'at', 'be', 'by', 'for', 'from',
    'has', 'he', 'in', 'is', 'it', 'its', 'of', 'on', 'that', 'the',
    'to', 'was', 'were', 'will', 'with', 'what', 'when', 'where', 'which',
    'who', 'why', 'how', 'does', 'can', 'could', 'would', 'should',
  };

  List<RankedChunk> rank({
    required List<DocumentChunk> chunks,
    required String query,
    int topK = 4,
  }) {
    if (chunks.isEmpty || query.trim().isEmpty) return const [];

    final queryTerms = _tokenize(query)
        .where((t) => !_stopwords.contains(t) && t.length > 1)
        .toList();

    // If all terms were stopwords, use raw tokens
    final terms = queryTerms.isNotEmpty ? queryTerms : _tokenize(query);
    if (terms.isEmpty) return const [];

    final n = chunks.length;

    // 1. Calculate document lengths and average document length
    final chunkTokenized = chunks.map((c) => _tokenize(c.text)).toList();
    final double avgdl =
        chunkTokenized.map((t) => t.length).reduce((a, b) => a + b) / n;

    // 2. Compute IDF for each query term
    final Map<String, double> idfMap = {};
    for (final term in terms) {
      int docFreq = 0;
      for (final tokens in chunkTokenized) {
        if (tokens.contains(term)) {
          docFreq++;
        }
      }
      // Standard BM25 IDF formulation with smoothing
      final idf = log((n - docFreq + 0.5) / (docFreq + 0.5) + 1.0);
      idfMap[term] = idf > 0 ? idf : 0.05;
    }

    // 3. Score each chunk
    final ranked = <RankedChunk>[];
    for (int i = 0; i < n; i++) {
      final tokens = chunkTokenized[i];
      final docLength = tokens.length;
      double score = 0.0;

      // Count term frequencies in this chunk
      final Map<String, int> tfMap = {};
      for (final t in tokens) {
        tfMap[t] = (tfMap[t] ?? 0) + 1;
      }

      for (final term in terms) {
        final tf = tfMap[term] ?? 0;
        if (tf > 0) {
          final idf = idfMap[term] ?? 0.0;
          final numerator = tf * (k1 + 1.0);
          final denominator = tf + k1 * (1.0 - b + b * (docLength / (avgdl == 0 ? 1 : avgdl)));
          score += idf * (numerator / denominator);
        }
      }

      if (score > 0.0) {
        ranked.add(RankedChunk(chunk: chunks[i], score: score));
      }
    }

    // 4. Sort descending by score and pick topK
    ranked.sort((a, b) => b.score.compareTo(a.score));

    if (ranked.isEmpty) {
      // If no exact token matched, return first few chunks as fallback context
      return chunks.take(topK).map((c) => RankedChunk(chunk: c, score: 0.0)).toList();
    }

    return ranked.take(topK).toList();
  }

  static List<String> _tokenize(String text) {
    return text
        .toLowerCase()
        .replaceAll(RegExp(r'[^\w\s\u0900-\u097F]'), ' ')
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
  }
}
