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
  final String impact; // 'High' | 'Medium' | 'Low' | 'Holiday'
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
  final String status; // 'upcoming' | 'live' | 'released'
  final int? minutesToEvent;
  final String? utcDatetime;
  final String? istDatetime;
  final String? latestReleasedValue;
  final String? latestReleasedPeriod;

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
    this.source = 'ForexFactory Live Feed',
    this.affectedPairs = const ['EUR/USD', 'USD/JPY', 'Gold'],
    this.hasLiveStream = false,
    this.horizon = 'THIS_WEEK',
    this.whyItMatters,
    this.bullishScenario,
    this.bearishScenario,
    this.status = 'upcoming',
    this.minutesToEvent,
    this.utcDatetime,
    this.istDatetime,
    this.latestReleasedValue,
    this.latestReleasedPeriod,
  });

  static String flagForCurrency(String currency) {
    switch (currency.toUpperCase()) {
      case 'USD':
        return '🇺🇸';
      case 'EUR':
        return '🇪🇺';
      case 'GBP':
        return '🇬🇧';
      case 'JPY':
        return '🇯🇵';
      case 'INR':
        return '🇮🇳';
      case 'AUD':
        return '🇦🇺';
      case 'CAD':
        return '🇨🇦';
      case 'CHF':
        return '🇨🇭';
      case 'NZD':
        return '🇳🇿';
      case 'CNY':
        return '🇨🇳';
      default:
        return '🌐';
    }
  }

  factory EconomicEventItem.fromApiJson(Map<String, dynamic> e) {
    final cur = (e['currency'] as String? ?? e['country'] as String? ?? 'USD')
        .trim()
        .toUpperCase();
    final utcIso = (e['utcDatetime'] as String? ?? e['isoDatetime'] as String? ?? '').trim();
    final istIso = (e['istDatetime'] as String? ?? '').trim();
    final parsedIst = DateTime.tryParse(istIso)?.toUtc().add(const Duration(hours: 5, minutes: 30)) ??
        DateTime.tryParse(utcIso)?.toUtc().add(const Duration(hours: 5, minutes: 30));

    final nowIst = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
    String dateLabel = (e['date'] as String? ?? '').trim();
    String timeLabel = (e['time'] as String? ?? '').trim();
    String horizon = (e['horizon'] as String? ?? 'THIS_WEEK').trim();

    if (parsedIst != null) {
      if (dateLabel.isEmpty) {
        final y = parsedIst.year.toString().padLeft(4, '0');
        final m = parsedIst.month.toString().padLeft(2, '0');
        final d = parsedIst.day.toString().padLeft(2, '0');
        dateLabel = '$y-$m-$d';
      }
      if (timeLabel.isEmpty) {
        final hour24 = parsedIst.hour;
        final ampm = hour24 >= 12 ? 'PM' : 'AM';
        final hour12 = (hour24 % 12 == 0) ? 12 : (hour24 % 12);
        final min = parsedIst.minute.toString().padLeft(2, '0');
        timeLabel = '${hour12.toString().padLeft(2, '0')}:$min $ampm IST';
      }
      final istDateOnly = DateTime.utc(parsedIst.year, parsedIst.month, parsedIst.day);
      final todayOnly = DateTime.utc(nowIst.year, nowIst.month, nowIst.day);
      final dayDiff = istDateOnly.difference(todayOnly).inDays;
      if (dayDiff == 0) {
        horizon = 'TODAY';
      } else if (dayDiff == 1) {
        horizon = 'TOMORROW';
      } else if (dayDiff <= 7) {
        horizon = 'THIS_WEEK';
      } else {
        horizon = 'NEXT_WEEK';
      }
    }

    final statusVal = (e['status'] as String? ?? 'upcoming').trim();
    final rawLatest = e['latestReleased'];
    final latestMap = rawLatest is Map<String, dynamic> ? rawLatest : null;
    final actualVal = (e['actual'] as String?)?.trim();
    final forecastVal = (e['forecast'] as String?)?.trim();
    final prevVal = (e['previous'] as String?)?.trim();

    return EconomicEventItem(
      id: (e['id'] as String? ?? '').trim(),
      title: (e['title'] as String? ?? '').trim(),
      category: (e['category'] as String? ?? 'MACRO').trim(),
      country: (e['country'] as String? ?? cur).trim(),
      impact: (e['impact'] as String? ?? 'Low').trim(),
      date: dateLabel,
      time: timeLabel.isEmpty ? 'Scheduled' : timeLabel,
      isoDatetime: utcIso.isNotEmpty ? utcIso : istIso,
      forecast: (forecastVal == null || forecastVal.isEmpty) ? '--' : forecastVal,
      previous: (prevVal == null || prevVal.isEmpty) ? '--' : prevVal,
      note: (e['note'] as String?)?.trim() ??
          '${(e['title'] as String? ?? '').trim()} (${cur.toUpperCase()})',
      actual: (actualVal == null || actualVal.isEmpty) ? '--' : actualVal,
      currency: cur,
      flag: (e['flag'] as String?)?.trim().isNotEmpty == true
          ? (e['flag'] as String).trim()
          : flagForCurrency(cur),
      source: (e['source'] as String?)?.trim().isNotEmpty == true
          ? (e['source'] as String).trim()
          : 'ForexFactory Live Feed',
      affectedPairs: e['affectedPairs'] is List
          ? List<String>.from(e['affectedPairs'] as List<dynamic>)
          : _defaultPairsForCurrency(cur),
      hasLiveStream: statusVal == 'live' || (e['hasLiveStream'] as bool? ?? false),
      horizon: horizon,
      whyItMatters: e['whyItMatters'] as String?,
      bullishScenario: e['bullishScenario'] as String?,
      bearishScenario: e['bearishScenario'] as String?,
      status: statusVal,
      minutesToEvent: (e['minutesToEvent'] as num?)?.toInt(),
      utcDatetime: utcIso.isEmpty ? null : utcIso,
      istDatetime: istIso.isEmpty ? null : istIso,
      latestReleasedValue:
          (latestMap?['value'] as String?)?.trim() ?? e['latestReleasedValue'] as String?,
      latestReleasedPeriod:
          (latestMap?['period'] as String?)?.trim() ?? e['latestReleasedPeriod'] as String?,
    );
  }

  static List<String> _defaultPairsForCurrency(String currency) {
    switch (currency.toUpperCase()) {
      case 'USD':
        return const ['EUR/USD', 'USD/JPY', 'Gold'];
      case 'EUR':
        return const ['EUR/USD', 'EUR/GBP', 'EUR/JPY'];
      case 'GBP':
        return const ['GBP/USD', 'EUR/GBP', 'GBP/JPY'];
      case 'JPY':
        return const ['USD/JPY', 'EUR/JPY', 'Nikkei 225'];
      case 'INR':
        return const ['USD/INR', 'NIFTY 50', 'SENSEX'];
      case 'AUD':
        return const ['AUD/USD', 'AUD/JPY', 'AUD/NZD'];
      case 'CAD':
        return const ['USD/CAD', 'CAD/JPY'];
      default:
        return [currency];
    }
  }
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
  final String? calendarError;
  final bool calendarStale;
  final String? calendarFetchedAt;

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
    this.calendarError,
    this.calendarStale = false,
    this.calendarFetchedAt,
  });
}
