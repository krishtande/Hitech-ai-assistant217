import 'package:material_ui/material_ui.dart';

enum MarketCategoryTab {
  crypto,
  forex,
  commodities,
  indices,
  india,
  usStocks,
  watchlist,
}

extension MarketCategoryTabMeta on MarketCategoryTab {
  String get label {
    switch (this) {
      case MarketCategoryTab.crypto:
        return 'Crypto';
      case MarketCategoryTab.forex:
        return 'Forex';
      case MarketCategoryTab.commodities:
        return 'Commodities';
      case MarketCategoryTab.indices:
        return 'Indices';
      case MarketCategoryTab.india:
        return 'India';
      case MarketCategoryTab.usStocks:
        return 'US Stocks';
      case MarketCategoryTab.watchlist:
        return 'Watchlist';
    }
  }

  IconData get icon {
    switch (this) {
      case MarketCategoryTab.crypto:
        return Icons.currency_bitcoin_rounded;
      case MarketCategoryTab.forex:
        return Icons.currency_exchange_rounded;
      case MarketCategoryTab.commodities:
        return Icons.diamond_outlined;
      case MarketCategoryTab.indices:
        return Icons.show_chart_rounded;
      case MarketCategoryTab.india:
        return Icons.account_balance_rounded;
      case MarketCategoryTab.usStocks:
        return Icons.apartment_rounded;
      case MarketCategoryTab.watchlist:
        return Icons.star_rounded;
    }
  }

  List<String> get defaultSymbols {
    switch (this) {
      case MarketCategoryTab.crypto:
        return const ['BTC', 'ETH', 'BNB', 'SOL', 'XRP', 'DOGE'];
      case MarketCategoryTab.forex:
        return const ['USDINR', 'EURUSD', 'GBPUSD', 'USDJPY', 'AUDUSD', 'USDCAD', 'EURINR'];
      case MarketCategoryTab.commodities:
        return const ['XAUUSD', 'XAGUSD', 'WTI', 'BRENT', 'NATGAS'];
      case MarketCategoryTab.indices:
        return const [
          'NIFTY50',
          'SENSEX',
          'BANKNIFTY',
          'SP500',
          'NASDAQ100',
          'DOW',
          'FTSE',
          'NIKKEI',
          'DAX',
          'DXY',
          'VIX',
          'US10Y',
        ];
      case MarketCategoryTab.india:
        return const [
          'NIFTY50',
          'SENSEX',
          'BANKNIFTY',
          'RELIANCE',
          'TCS',
          'INFY',
          'HDFCBANK',
          'ICICIBANK',
          'SBIN',
        ];
      case MarketCategoryTab.usStocks:
        return const ['AAPL', 'MSFT', 'NVDA', 'TSLA', 'GOOGL', 'AMZN'];
      case MarketCategoryTab.watchlist:
        return const [];
    }
  }
}

enum MarketQuoteState { live, delayed, closed, stale }

extension MarketQuoteStateX on MarketQuoteState {
  static MarketQuoteState fromApi(String? raw) {
    switch ((raw ?? '').trim().toUpperCase()) {
      case 'LIVE':
      case 'OPEN':
        return MarketQuoteState.live;
      case 'DELAYED':
      case 'PRE':
      case 'POST':
        return MarketQuoteState.delayed;
      case 'CLOSED':
        return MarketQuoteState.closed;
      case 'STALE':
      default:
        return MarketQuoteState.stale;
    }
  }

  String badgeText(int delayedMinutes) {
    switch (this) {
      case MarketQuoteState.live:
        return 'LIVE';
      case MarketQuoteState.delayed:
        final mins = delayedMinutes > 0 ? delayedMinutes : 15;
        return 'DELAYED ($mins min)';
      case MarketQuoteState.closed:
        return 'CLOSED';
      case MarketQuoteState.stale:
        return 'STALE';
    }
  }

  String get toSnapshotState {
    switch (this) {
      case MarketQuoteState.closed:
        return 'closed';
      case MarketQuoteState.live:
      case MarketQuoteState.delayed:
      case MarketQuoteState.stale:
        return 'open';
    }
  }
}

enum PriceFlashDirection { none, up, down }

class LiveMarketQuote {
  final String symbol;
  final String ticker;
  final String name;
  final String category;
  final double price;
  final String displayPrice;
  final double change;
  final double changePercent;
  final double? dayHigh;
  final double? dayLow;
  final double? open;
  final double? prevClose;
  final String asOfUtc;
  final String asOfIst;
  final String source;
  final int delayedMinutes;
  final MarketQuoteState marketState;
  final String? attribution;
  final DateTime receivedAt;

  const LiveMarketQuote({
    required this.symbol,
    required this.ticker,
    required this.name,
    required this.category,
    required this.price,
    required this.displayPrice,
    required this.change,
    required this.changePercent,
    this.dayHigh,
    this.dayLow,
    this.open,
    this.prevClose,
    required this.asOfUtc,
    required this.asOfIst,
    required this.source,
    this.delayedMinutes = 0,
    required this.marketState,
    this.attribution,
    required this.receivedAt,
  });

  factory LiveMarketQuote.fromJson(Map<String, dynamic> json, {DateTime? now}) {
    final asOfRaw = json['asOf'];
    String utc = json['asOfUtc'] as String? ?? '';
    String ist = json['asOfIst'] as String? ?? '';
    if (asOfRaw is Map<String, dynamic>) {
      utc = utc.isNotEmpty ? utc : (asOfRaw['utc'] as String? ?? '');
      ist = ist.isNotEmpty ? ist : (asOfRaw['ist'] as String? ?? '');
    } else if (asOfRaw is String && utc.isEmpty) {
      utc = asOfRaw;
    }

    return LiveMarketQuote(
      symbol: (json['symbol'] as String? ?? '').trim().toUpperCase(),
      ticker: json['ticker'] as String? ?? (json['symbol'] as String? ?? ''),
      name: json['name'] as String? ?? (json['symbol'] as String? ?? ''),
      category: json['category'] as String? ?? 'other',
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      displayPrice: json['displayPrice'] as String? ??
          ((json['price'] as num?)?.toString() ?? ''),
      change: (json['change'] as num?)?.toDouble() ?? 0.0,
      changePercent: (json['changePercent'] as num?)?.toDouble() ?? 0.0,
      dayHigh: (json['dayHigh'] as num?)?.toDouble(),
      dayLow: (json['dayLow'] as num?)?.toDouble(),
      open: (json['open'] as num?)?.toDouble(),
      prevClose: (json['prevClose'] as num?)?.toDouble(),
      asOfUtc: utc,
      asOfIst: ist,
      source: json['source'] as String? ?? 'Live Feed',
      delayedMinutes: (json['delayedMinutes'] as num?)?.toInt() ?? 0,
      marketState: MarketQuoteStateX.fromApi(json['marketState'] as String?),
      attribution: json['attribution'] as String?,
      receivedAt: now ?? DateTime.now(),
    );
  }

  MarketQuoteState effectiveState([DateTime? now]) {
    final clock = now ?? DateTime.now();
    if (marketState == MarketQuoteState.live &&
        clock.difference(receivedAt).inSeconds > 60) {
      return MarketQuoteState.stale;
    }
    return marketState;
  }

  /// Extracts clean `HH:MM:SS IST` (24-hour) from UTC ISO or backend IST string.
  String get asOfIstClock {
    final parsedUtc = DateTime.tryParse(asOfUtc);
    if (parsedUtc != null) {
      final istDt = parsedUtc.toUtc().add(const Duration(hours: 5, minutes: 30));
      final hh = istDt.hour.toString().padLeft(2, '0');
      final mm = istDt.minute.toString().padLeft(2, '0');
      final ss = istDt.second.toString().padLeft(2, '0');
      return '$hh:$mm:$ss IST';
    }
    final match = RegExp(r'(\d{1,2}:\d{2}:\d{2})\s*(AM|PM)?', caseSensitive: false)
        .firstMatch(asOfIst);
    if (match != null) {
      var hms = match.group(1) ?? '';
      final ampm = (match.group(2) ?? '').toUpperCase();
      if (ampm.isNotEmpty) {
        final parts = hms.split(':');
        if (parts.length == 3) {
          var h = int.tryParse(parts[0]) ?? 0;
          if (ampm == 'PM' && h < 12) h += 12;
          if (ampm == 'AM' && h == 12) h = 0;
          hms = '${h.toString().padLeft(2, '0')}:${parts[1]}:${parts[2]}';
        }
      }
      return '$hms IST';
    }
    final localIst = receivedAt.toUtc().add(const Duration(hours: 5, minutes: 30));
    return '${localIst.hour.toString().padLeft(2, '0')}:'
        '${localIst.minute.toString().padLeft(2, '0')}:'
        '${localIst.second.toString().padLeft(2, '0')} IST';
  }

  String get formattedChange =>
      '${change >= 0 ? '+' : ''}${change.toStringAsFixed(change.abs() >= 10 ? 2 : 4)}';

  String get formattedChangePercent =>
      '${changePercent >= 0 ? '+' : ''}${changePercent.toStringAsFixed(2)}%';
}

class MarketHistoryPoint {
  final int timestamp;
  final String utc;
  final String ist;
  final double close;
  final double? open;
  final double? high;
  final double? low;
  final double? volume;

  const MarketHistoryPoint({
    required this.timestamp,
    required this.utc,
    required this.ist,
    required this.close,
    this.open,
    this.high,
    this.low,
    this.volume,
  });

  factory MarketHistoryPoint.fromJson(Map<String, dynamic> json) {
    return MarketHistoryPoint(
      timestamp: (json['timestamp'] as num?)?.toInt() ?? 0,
      utc: json['utc'] as String? ?? '',
      ist: json['ist'] as String? ?? '',
      close: (json['close'] as num?)?.toDouble() ?? 0.0,
      open: (json['open'] as num?)?.toDouble(),
      high: (json['high'] as num?)?.toDouble(),
      low: (json['low'] as num?)?.toDouble(),
      volume: (json['volume'] as num?)?.toDouble(),
    );
  }
}

class MarketHistorySeries {
  final String symbol;
  final String name;
  final String range;
  final String? source;
  final List<MarketHistoryPoint> points;

  const MarketHistorySeries({
    required this.symbol,
    required this.name,
    required this.range,
    this.source,
    required this.points,
  });
}

class MarketSearchResult {
  final String symbol;
  final String name;
  final String category;
  final String yahooSymbol;
  final String exchange;
  final String source;

  const MarketSearchResult({
    required this.symbol,
    required this.name,
    required this.category,
    this.yahooSymbol = '',
    this.exchange = '',
    this.source = 'registry',
  });

  factory MarketSearchResult.fromJson(Map<String, dynamic> json) {
    return MarketSearchResult(
      symbol: (json['symbol'] as String? ?? '').trim().toUpperCase(),
      name: json['name'] as String? ?? (json['symbol'] as String? ?? ''),
      category: json['category'] as String? ?? 'other',
      yahooSymbol: json['yahooSymbol'] as String? ?? '',
      exchange: json['exchange'] as String? ?? '',
      source: json['source'] as String? ?? 'registry',
    );
  }
}

class PriceAlertRule {
  final String id;
  final String symbol;
  final String condition; // 'above' | 'below'
  final double targetPrice;
  final bool enabled;
  final DateTime? triggeredAt;

  const PriceAlertRule({
    required this.id,
    required this.symbol,
    required this.condition,
    required this.targetPrice,
    this.enabled = true,
    this.triggeredAt,
  });

  bool matches(double currentPrice) {
    if (!enabled) return false;
    if (condition == 'above') return currentPrice >= targetPrice;
    return currentPrice <= targetPrice;
  }

  PriceAlertRule copyWith({
    bool? enabled,
    DateTime? triggeredAt,
    bool clearTriggered = false,
  }) {
    return PriceAlertRule(
      id: id,
      symbol: symbol,
      condition: condition,
      targetPrice: targetPrice,
      enabled: enabled ?? this.enabled,
      triggeredAt: clearTriggered ? null : (triggeredAt ?? this.triggeredAt),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'symbol': symbol,
        'condition': condition,
        'targetPrice': targetPrice,
        'enabled': enabled,
        'triggeredAt': triggeredAt?.toIso8601String(),
      };

  factory PriceAlertRule.fromJson(Map<String, dynamic> json) {
    return PriceAlertRule(
      id: json['id'] as String? ?? '',
      symbol: (json['symbol'] as String? ?? '').trim().toUpperCase(),
      condition: (json['condition'] as String? ?? 'above') == 'below'
          ? 'below'
          : 'above',
      targetPrice: (json['targetPrice'] as num?)?.toDouble() ?? 0.0,
      enabled: json['enabled'] as bool? ?? true,
      triggeredAt: json['triggeredAt'] != null
          ? DateTime.tryParse(json['triggeredAt'] as String)
          : null,
    );
  }
}
