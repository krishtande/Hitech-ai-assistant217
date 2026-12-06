import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';

/// Persists and restores the latest [BriefingDigest] in SharedPreferences
/// so Executive Briefing, Market Quotes, Signals & Agenda stay available offline.
class BriefingLocalCache {
  BriefingLocalCache._();

  static const String _kDigestCacheKey = 'hitech_cached_briefing_v1';
  static const String _kCachedTimestampKey = 'hitech_cached_briefing_ts_v1';
  static const String _kLiveSignalsCacheKey = 'hitech_cached_live_signals_v1';
  static const String _kLiveSignalsTsKey = 'hitech_cached_live_signals_ts_v1';

  static Future<void> saveSignals(List<IntelligenceSignal> signals) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(signals.map((s) => s.toJson()).toList());
      await prefs.setString(_kLiveSignalsCacheKey, encoded);
      await prefs.setString(_kLiveSignalsTsKey, DateTime.now().toIso8601String());
    } catch (_) {
      // Non-fatal offline cache write
    }
  }

  static Future<List<IntelligenceSignal>?> loadSignals() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kLiveSignalsCacheKey);
      if (raw == null || raw.trim().isEmpty) return null;
      final list = jsonDecode(raw) as List<dynamic>;
      final parsed = list
          .whereType<Map<String, dynamic>>()
          .map(IntelligenceSignal.fromJson)
          .where((s) => s.headline.isNotEmpty)
          .toList();
      return parsed.isEmpty ? null : parsed;
    } catch (_) {
      return null;
    }
  }

  static Future<DateTime?> getSignalsLastCachedAt() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kLiveSignalsTsKey);
      return raw != null ? DateTime.tryParse(raw) : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveDigest(BriefingDigest digest) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kDigestCacheKey, jsonEncode(digestToJson(digest)));
      await prefs.setString(_kCachedTimestampKey, DateTime.now().toIso8601String());
    } catch (_) {
      // Non-fatal offline cache write
    }
  }

  static Future<BriefingDigest?> loadDigest() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kDigestCacheKey);
      if (raw == null || raw.trim().isEmpty) return null;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return digestFromJson(map);
    } catch (_) {
      return null;
    }
  }

  static Future<DateTime?> getLastCachedAt() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kCachedTimestampKey);
      return raw != null ? DateTime.tryParse(raw) : null;
    } catch (_) {
      return null;
    }
  }

  static Map<String, dynamic> digestToJson(BriefingDigest d) => {
        'greeting': d.greeting,
        'dateString': d.dateString,
        'executiveSummary': d.executiveSummary,
        'keyTakeaways': d.keyTakeaways,
        'recommendedActions': d.recommendedActions,
        'markets': d.markets
            .map((m) => {
                  'symbol': m.symbol,
                  'name': m.name,
                  'price': m.price,
                  'changePercent': m.changePercent,
                  'isPositive': m.isPositive,
                  'note': m.note,
                })
            .toList(),
        'agenda': d.agenda
            .map((a) => {
                  'id': a.id,
                  'time': a.time,
                  'title': a.title,
                  'location': a.location,
                  'priority': a.priority,
                  'isCompleted': a.isCompleted,
                  'preparationNote': a.preparationNote,
                })
            .toList(),
        'signals': d.signals.map((s) => s.toJson()).toList(),
        'calendarStale': d.calendarStale,
        if (d.calendarFetchedAt != null) 'calendarFetchedAt': d.calendarFetchedAt,
        'economicEvents': d.economicEvents
            .map((e) => {
                  'id': e.id,
                  'title': e.title,
                  'category': e.category,
                  'country': e.country,
                  'impact': e.impact,
                  'date': e.date,
                  'time': e.time,
                  'isoDatetime': e.isoDatetime,
                  'forecast': e.forecast,
                  'previous': e.previous,
                  'note': e.note,
                  'actual': e.actual,
                  'currency': e.currency,
                  'flag': e.flag,
                  'source': e.source,
                  'affectedPairs': e.affectedPairs,
                  'hasLiveStream': e.hasLiveStream,
                  'horizon': e.horizon,
                  'whyItMatters': e.whyItMatters,
                  'bullishScenario': e.bullishScenario,
                  'bearishScenario': e.bearishScenario,
                  'status': e.status,
                  if (e.minutesToEvent != null) 'minutesToEvent': e.minutesToEvent,
                  if (e.utcDatetime != null) 'utcDatetime': e.utcDatetime,
                  if (e.istDatetime != null) 'istDatetime': e.istDatetime,
                  if (e.latestReleasedValue != null)
                    'latestReleasedValue': e.latestReleasedValue,
                  if (e.latestReleasedPeriod != null)
                    'latestReleasedPeriod': e.latestReleasedPeriod,
                })
            .toList(),
      };

  static BriefingDigest digestFromJson(Map<String, dynamic> map) {
    final marketsRaw = map['markets'] as List<dynamic>? ?? const [];
    final agendaRaw = map['agenda'] as List<dynamic>? ?? const [];
    final signalsRaw = map['signals'] as List<dynamic>? ?? const [];
    final eventsRaw = map['economicEvents'] as List<dynamic>? ?? const [];

    return BriefingDigest(
      greeting: map['greeting'] as String? ?? 'Good morning, Executive',
      dateString: map['dateString'] as String? ?? '',
      executiveSummary: map['executiveSummary'] as String? ?? '',
      keyTakeaways: List<String>.from(map['keyTakeaways'] as List<dynamic>? ?? const []),
      recommendedActions:
          List<String>.from(map['recommendedActions'] as List<dynamic>? ?? const []),
      markets: marketsRaw.map((item) {
        final m = item as Map<String, dynamic>;
        return MacroMarketItem(
          symbol: m['symbol'] as String? ?? '',
          name: m['name'] as String? ?? '',
          price: m['price'] as String? ?? '',
          changePercent: m['changePercent'] as String? ?? '',
          isPositive: m['isPositive'] as bool? ?? true,
          note: m['note'] as String? ?? '',
        );
      }).toList(),
      agenda: agendaRaw.map((item) {
        final a = item as Map<String, dynamic>;
        return AgendaItem(
          id: a['id'] as String? ?? '',
          time: a['time'] as String? ?? '',
          title: a['title'] as String? ?? '',
          location: a['location'] as String? ?? '',
          priority: a['priority'] as String? ?? 'Operational',
          isCompleted: a['isCompleted'] as bool? ?? false,
          preparationNote: a['preparationNote'] as String? ?? '',
        );
      }).toList(),
      signals: signalsRaw
          .whereType<Map<String, dynamic>>()
          .map(IntelligenceSignal.fromJson)
          .toList(),
      calendarStale: map['calendarStale'] as bool? ?? false,
      calendarFetchedAt: map['calendarFetchedAt'] as String?,
      economicEvents: eventsRaw.map((item) {
        final e = item as Map<String, dynamic>;
        return EconomicEventItem(
          id: e['id'] as String? ?? '',
          title: e['title'] as String? ?? '',
          category: e['category'] as String? ?? 'EVENT',
          country: e['country'] as String? ?? 'USD',
          impact: e['impact'] as String? ?? 'Medium',
          date: e['date'] as String? ?? '',
          time: e['time'] as String? ?? '',
          isoDatetime: e['isoDatetime'] as String? ?? '',
          forecast: e['forecast'] as String? ?? '--',
          previous: e['previous'] as String? ?? '--',
          note: e['note'] as String? ?? '',
          actual: e['actual'] as String? ?? '--',
          currency: e['currency'] as String? ?? 'USD',
          flag: e['flag'] as String? ?? '🇺🇸',
          source: e['source'] as String? ?? '',
          affectedPairs: List<String>.from(e['affectedPairs'] as List<dynamic>? ?? const []),
          hasLiveStream: e['hasLiveStream'] as bool? ?? false,
          horizon: e['horizon'] as String? ?? 'THIS_WEEK',
          whyItMatters: e['whyItMatters'] as String?,
          bullishScenario: e['bullishScenario'] as String?,
          bearishScenario: e['bearishScenario'] as String?,
          status: e['status'] as String? ?? 'upcoming',
          minutesToEvent: (e['minutesToEvent'] as num?)?.toInt(),
          utcDatetime: e['utcDatetime'] as String?,
          istDatetime: e['istDatetime'] as String?,
          latestReleasedValue: e['latestReleasedValue'] as String?,
          latestReleasedPeriod: e['latestReleasedPeriod'] as String?,
        );
      }).toList(),
    );
  }
}
