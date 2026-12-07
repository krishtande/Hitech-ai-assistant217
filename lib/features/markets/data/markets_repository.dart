import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:hitech/core/config/app_backend_config.dart';
import 'package:hitech/features/markets/models/market_quote.dart';

class MarketsUnavailableException implements Exception {
  final String message;
  const MarketsUnavailableException([this.message = 'Live prices unavailable']);

  @override
  String toString() => message;
}

class MarketsBatchResponse {
  final List<LiveMarketQuote> quotes;
  final List<String> notFound;
  final List<String> unavailable;
  final bool stale;

  const MarketsBatchResponse({
    required this.quotes,
    this.notFound = const [],
    this.unavailable = const [],
    this.stale = false,
  });
}

class MarketsRepository {
  final String? backendUrl;
  final http.Client _client;

  MarketsRepository({this.backendUrl, http.Client? client})
      : _client = client ?? http.Client();

  String _resolvedBaseUrl() {
    final raw = backendUrl;
    if (raw == null) return AppBackendConfig.defaultBackendUrl;
    if (raw.trim().isEmpty) return '';
    return AppBackendConfig.normalizeAndValidateUrl(raw) ?? '';
  }

  /// Maps UI range chips ('1D', '1W', '1M') onto backend query ranges ('1d', '5d', '1mo').
  static String toBackendRange(String uiRange) {
    switch (uiRange.trim().toUpperCase()) {
      case '1W':
      case '5D':
        return '5d';
      case '1M':
      case '1MO':
        return '1mo';
      case '3M':
      case '3MO':
        return '3mo';
      case '1Y':
        return '1y';
      case '1D':
      default:
        return '1d';
    }
  }

  Future<MarketsBatchResponse> fetchQuotes(
    List<String> symbols, {
    bool refresh = false,
  }) async {
    final base = _resolvedBaseUrl();
    if (base.isEmpty) {
      throw const MarketsUnavailableException('Live prices unavailable');
    }

    final clean = symbols
        .map((s) => s.trim().toUpperCase())
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();
    if (clean.isEmpty) {
      return const MarketsBatchResponse(quotes: []);
    }

    final allQuotes = <LiveMarketQuote>[];
    final allNotFound = <String>[];
    final allUnavailable = <String>[];
    var anyStale = false;

    // Backend enforces max 20 symbols per request; chunk automatically if larger.
    for (var i = 0; i < clean.length; i += 20) {
      final chunk = clean.sublist(i, (i + 20 > clean.length) ? clean.length : i + 20);
      final uri = Uri.parse('$base/v1/market/quote').replace(
        queryParameters: {
          'symbols': chunk.join(','),
          if (refresh) 'refresh': 'true',
        },
      );
      try {
        final resp = await _client.get(uri).timeout(const Duration(seconds: 9));
        if (resp.statusCode != 200) {
          throw const MarketsUnavailableException('Live prices unavailable');
        }
        final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
        final rawQuotes = decoded['quotes'] as List<dynamic>? ?? const [];
        final now = DateTime.now();
        for (final item in rawQuotes) {
          if (item is Map<String, dynamic>) {
            allQuotes.add(LiveMarketQuote.fromJson(item, now: now));
          }
        }
        allNotFound.addAll(
          (decoded['notFound'] as List<dynamic>? ?? const [])
              .map((e) => e.toString()),
        );
        allUnavailable.addAll(
          (decoded['unavailable'] as List<dynamic>? ?? const [])
              .map((e) => e.toString()),
        );
        if (decoded['stale'] == true) {
          anyStale = true;
        }
      } on MarketsUnavailableException {
        rethrow;
      } catch (_) {
        throw const MarketsUnavailableException('Live prices unavailable');
      }
    }

    if (allQuotes.isEmpty && allUnavailable.isNotEmpty) {
      throw const MarketsUnavailableException('Live prices unavailable');
    }

    return MarketsBatchResponse(
      quotes: allQuotes,
      notFound: allNotFound,
      unavailable: allUnavailable,
      stale: anyStale,
    );
  }

  Future<List<MarketSearchResult>> searchSymbols(String query) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    final base = _resolvedBaseUrl();
    if (base.isEmpty) {
      throw const MarketsUnavailableException('Live prices unavailable');
    }

    final uri = Uri.parse('$base/v1/market/search').replace(
      queryParameters: {'q': q, 'limit': '12'},
    );
    try {
      final resp = await _client.get(uri).timeout(const Duration(seconds: 6));
      if (resp.statusCode != 200) {
        throw const MarketsUnavailableException('Search unavailable');
      }
      final body = jsonDecode(resp.body) as Map<String, dynamic>;
      final results = body['results'] as List<dynamic>? ?? const [];
      return results
          .whereType<Map<String, dynamic>>()
          .map(MarketSearchResult.fromJson)
          .where((r) => r.symbol.isNotEmpty)
          .toList();
    } on MarketsUnavailableException {
      rethrow;
    } catch (_) {
      throw const MarketsUnavailableException('Search unavailable');
    }
  }

  Future<MarketHistorySeries> fetchHistory(
    String symbol, {
    String range = '1d',
  }) async {
    final base = _resolvedBaseUrl();
    if (base.isEmpty) {
      throw const MarketsUnavailableException('Live prices unavailable');
    }

    final backendRange = toBackendRange(range);
    final uri = Uri.parse('$base/v1/market/history').replace(
      queryParameters: {
        'symbol': symbol.trim(),
        'range': backendRange,
      },
    );
    try {
      final resp = await _client.get(uri).timeout(const Duration(seconds: 9));
      if (resp.statusCode != 200) {
        throw const MarketsUnavailableException('Chart history unavailable');
      }
      final body = jsonDecode(resp.body) as Map<String, dynamic>;
      final rawPoints = body['points'] as List<dynamic>? ?? const [];
      final points = rawPoints
          .whereType<Map<String, dynamic>>()
          .map(MarketHistoryPoint.fromJson)
          .toList();
      return MarketHistorySeries(
        symbol: body['symbol'] as String? ?? symbol.toUpperCase(),
        name: body['name'] as String? ?? symbol.toUpperCase(),
        range: backendRange,
        source: body['source'] as String?,
        points: points,
      );
    } on MarketsUnavailableException {
      rethrow;
    } catch (_) {
      throw const MarketsUnavailableException('Chart history unavailable');
    }
  }

  /// Opens an SSE stream against `GET /v1/market/stream?symbols=...` and emits live updates.
  Stream<LiveMarketQuote> streamQuotes(List<String> symbols) async* {
    final base = _resolvedBaseUrl();
    if (base.isEmpty) {
      throw const MarketsUnavailableException('Live prices unavailable');
    }
    final clean = symbols
        .map((s) => s.trim().toUpperCase())
        .where((s) => s.isNotEmpty)
        .take(20)
        .toList();
    if (clean.isEmpty) return;

    final uri = Uri.parse('$base/v1/market/stream').replace(
      queryParameters: {'symbols': clean.join(',')},
    );
    final req = http.Request('GET', uri)
      ..headers['Accept'] = 'text/event-stream'
      ..headers['Cache-Control'] = 'no-cache';

    final streamed = await _client.send(req).timeout(const Duration(seconds: 10));
    if (streamed.statusCode != 200) {
      throw MarketsUnavailableException('SSE HTTP ${streamed.statusCode}');
    }

    String currentEvent = '';
    final dataBuffer = StringBuffer();

    await for (final line in streamed.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())) {
      if (line.isEmpty) {
        if (currentEvent == 'quote' && dataBuffer.isNotEmpty) {
          try {
            final parsed = jsonDecode(dataBuffer.toString()) as Map<String, dynamic>;
            yield LiveMarketQuote.fromJson(parsed, now: DateTime.now());
          } catch (_) {
            // Skip malformed event chunk
          }
        }
        currentEvent = '';
        dataBuffer.clear();
        continue;
      }
      if (line.startsWith(':')) {
        continue; // SSE keepalive comment
      }
      if (line.startsWith('event:')) {
        currentEvent = line.substring(6).trim();
      } else if (line.startsWith('data:')) {
        if (dataBuffer.isNotEmpty) dataBuffer.write('\n');
        dataBuffer.write(line.substring(5).trim());
      }
    }

    if (currentEvent == 'quote' && dataBuffer.isNotEmpty) {
      final parsed = jsonDecode(dataBuffer.toString()) as Map<String, dynamic>;
      yield LiveMarketQuote.fromJson(parsed, now: DateTime.now());
    }
  }
}
