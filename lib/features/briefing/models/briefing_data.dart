class MacroMarketItem {
  final String symbol;
  final String name;
  final String price;
  final String changePercent;
  final bool isPositive;
  final String note;

  const MacroMarketItem({
    required this.symbol,
    required this.name,
    required this.price,
    required this.changePercent,
    required this.isPositive,
    required this.note,
  });
}

class AgendaItem {
  final String id;
  final String time;
  final String title;
  final String location;
  final String priority; // 'Critical' | 'Strategic' | 'Operational'
  final bool isCompleted;
  final String preparationNote;

  const AgendaItem({
    required this.id,
    required this.time,
    required this.title,
    required this.location,
    required this.priority,
    this.isCompleted = false,
    required this.preparationNote,
  });

  AgendaItem copyWith({
    String? id,
    String? time,
    String? title,
    String? location,
    String? priority,
    bool? isCompleted,
    String? preparationNote,
  }) {
    return AgendaItem(
      id: id ?? this.id,
      time: time ?? this.time,
      title: title ?? this.title,
      location: location ?? this.location,
      priority: priority ?? this.priority,
      isCompleted: isCompleted ?? this.isCompleted,
      preparationNote: preparationNote ?? this.preparationNote,
    );
  }
}

class IntelligenceSignal {
  final String id;
  final String category; // e.g. 'Business' | 'Finance' | 'Technology' | 'AI & Silicon'
  final String headline;
  final String summary;
  final String source;
  final String? url;
  final String impact; // 'High Impact' | 'Medium Impact' | 'Low Impact'
  final String impactLevel; // 'High' | 'Medium' | 'Low'
  final double impactScore;
  final int confidencePercent;
  final List<double> trendPoints;
  final String timeAgo;
  final String readDuration;
  final DateTime? publishedAt;

  const IntelligenceSignal({
    required this.id,
    required this.category,
    required this.headline,
    required this.summary,
    required this.source,
    this.url,
    required this.impact,
    this.impactLevel = 'High',
    this.impactScore = 8.9,
    this.confidencePercent = 94,
    this.trendPoints = const [0.3, 0.5, 0.4, 0.7, 0.6, 0.9, 0.8],
    required this.timeAgo,
    required this.readDuration,
    this.publishedAt,
  });

  factory IntelligenceSignal.fromJson(Map<String, dynamic> map) {
    final rawImpactLevel = (map['impactLevel'] as String? ?? 'Medium').trim();
    final normalizedLevel = switch (rawImpactLevel.toLowerCase()) {
      'high' => 'High',
      'low' => 'Low',
      _ => 'Medium',
    };
    final rawTrend = map['trendPoints'] as List<dynamic>?;
    final parsedTrend = rawTrend != null && rawTrend.isNotEmpty
        ? rawTrend.map((v) => (v as num).toDouble()).toList()
        : const [0.4, 0.55, 0.65, 0.75];
    final rawPublished = map['publishedAt'] as String?;

    return IntelligenceSignal(
      id: map['id'] as String? ?? '',
      category: map['category'] as String? ?? 'Business',
      headline: map['headline'] as String? ?? '',
      summary: map['summary'] as String? ?? '',
      source: map['source'] as String? ?? 'Global Wire',
      url: (map['url'] as String?)?.trim().isNotEmpty == true
          ? (map['url'] as String).trim()
          : null,
      impact: map['impact'] as String? ?? '$normalizedLevel Impact',
      impactLevel: normalizedLevel,
      impactScore: (map['impactScore'] as num?)?.toDouble() ?? 7.5,
      confidencePercent: (map['confidencePercent'] as num?)?.toInt() ?? 88,
      trendPoints: parsedTrend,
      timeAgo: map['timeAgo'] as String? ?? 'Recently',
      readDuration: map['readDuration'] as String? ?? '2 min read',
      publishedAt: rawPublished != null ? DateTime.tryParse(rawPublished) : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'category': category,
        'headline': headline,
        'summary': summary,
        'source': source,
        if (url != null) 'url': url,
        'impact': impact,
        'impactLevel': impactLevel,
        'impactScore': impactScore,
        'confidencePercent': confidencePercent,
        'trendPoints': trendPoints,
        'timeAgo': timeAgo,
        'readDuration': readDuration,
        if (publishedAt != null) 'publishedAt': publishedAt!.toIso8601String(),
      };
}

class EconomicEventItem {
  final String id;
  final String title;
  final String category; // 'FOMC' | 'CPI' | 'NFP' | 'GDP' | 'CENTRAL BANK' | 'EMPLOYMENT'
  final String country;
  final String impact; // 'High' | 'Medium' | 'Low'
  final String date;
  final String time;
  final String isoDatetime;
  final String forecast;
  final String previous;
  final String note;
  final String actual;
  final String currency;
  final String flag;
  final String source;
  final List<String> affectedPairs;
  final bool hasLiveStream;
  final String horizon; // 'TODAY' | 'TOMORROW' | 'THIS_WEEK' | 'NEXT_WEEK'
  final String? whyItMatters;
  final String? bullishScenario;
  final String? bearishScenario;

  const EconomicEventItem({
    required this.id,
    required this.title,
    required this.category,
    required this.country,
    required this.impact,
    required this.date,
    required this.time,
    required this.isoDatetime,
    required this.forecast,
    required this.previous,
    required this.note,
    this.actual = '--',
    this.currency = 'USD',
    this.flag = '🇺🇸',
    this.source = 'Investing.com Direct Feed',
    this.affectedPairs = const ['EUR/USD', 'USD/JPY', 'Gold'],
    this.hasLiveStream = false,
    this.horizon = 'THIS_WEEK',
    this.whyItMatters,
    this.bullishScenario,
    this.bearishScenario,
  });
}

class BriefingDigest {
  final String greeting;
  final String dateString;
  final String executiveSummary;
  final List<String> keyTakeaways;
  final List<MacroMarketItem> markets;
  final List<AgendaItem> agenda;
  final List<IntelligenceSignal> signals;
  final List<String> recommendedActions;
  final List<EconomicEventItem> economicEvents;

  const BriefingDigest({
    required this.greeting,
    required this.dateString,
    required this.executiveSummary,
    required this.keyTakeaways,
    required this.markets,
    required this.agenda,
    required this.signals,
    required this.recommendedActions,
    this.economicEvents = const [],
  });
}
