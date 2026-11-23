import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final smartWidgetServiceProvider = Provider<SmartWidgetService>((ref) {
  return SmartWidgetService();
});

/// Immutable data payload synced to Android AppWidget and iOS WidgetKit
class SmartWidgetPayload {
  final String topTask;
  final String briefingHeadline;
  final bool isVaultLocked;
  final int activeSessionsCount;
  final String lastUpdatedTime;
  final Map<String, String> deepLinks;

  const SmartWidgetPayload({
    required this.topTask,
    required this.briefingHeadline,
    required this.isVaultLocked,
    required this.activeSessionsCount,
    required this.lastUpdatedTime,
    required this.deepLinks,
  });

  Map<String, dynamic> toJson() => {
        'topTask': topTask,
        'briefingHeadline': briefingHeadline,
        'isVaultLocked': isVaultLocked,
        'activeSessionsCount': activeSessionsCount,
        'lastUpdatedTime': lastUpdatedTime,
        'deepLinks': deepLinks,
      };

  factory SmartWidgetPayload.fromJson(Map<String, dynamic> json) {
    return SmartWidgetPayload(
      topTask: json['topTask'] as String? ?? 'Review Q3 Capital Allocation',
      briefingHeadline: json['briefingHeadline'] as String? ?? 'Global markets steady; Sovereign treasuries stable',
      isVaultLocked: json['isVaultLocked'] as bool? ?? true,
      activeSessionsCount: json['activeSessionsCount'] as int? ?? 0,
      lastUpdatedTime: json['lastUpdatedTime'] as String? ?? '',
      deepLinks: (json['deepLinks'] as Map<String, dynamic>?)?.map(
            (k, v) => MapEntry(k, v.toString()),
          ) ??
          const {
            'quick_ask': 'hitech://quick_ask',
            'voice': 'hitech://voice',
            'chat': 'hitech://chat',
            'briefing': 'hitech://briefing',
          },
    );
  }
}

/// Service syncing glanceable executive status to home screen widgets
class SmartWidgetService {
  static const String _storageKey = 'hitech_smart_widget_payload_v1';
  static const String _appGroupId = 'group.com.hitech.executive';

  static const Map<String, String> defaultDeepLinks = {
    'quick_ask': 'hitech://quick_ask',
    'voice': 'hitech://voice',
    'chat': 'hitech://chat',
    'briefing': 'hitech://briefing',
    'vault': 'hitech://vault',
  };

  /// Updates and stores glanceable executive widget data
  Future<void> updateWidgetData({
    String? topTask,
    String? briefingHeadline,
    bool isVaultLocked = true,
    int activeSessionsCount = 0,
  }) async {
    try {
      final nowStr = DateTime.now().toIso8601String();
      final payload = SmartWidgetPayload(
        topTask: topTask ?? 'Review Q3 Strategic Liquidity Memo',
        briefingHeadline: briefingHeadline ?? 'HiTech Sovereign Intelligence Active',
        isVaultLocked: isVaultLocked,
        activeSessionsCount: activeSessionsCount,
        lastUpdatedTime: nowStr,
        deepLinks: defaultDeepLinks,
      );

      final prefs = await SharedPreferences.getInstance();
      final jsonStr = jsonEncode(payload.toJson());

      // 1. Standard SharedPreferences
      await prefs.setString(_storageKey, jsonStr);

      // 2. Individual keys for native Android AppWidgetProvider & iOS App Groups
      await prefs.setString('widget_top_task', payload.topTask);
      await prefs.setString('widget_headline', payload.briefingHeadline);
      await prefs.setBool('widget_vault_locked', payload.isVaultLocked);
      await prefs.setInt('widget_active_sessions', payload.activeSessionsCount);
      await prefs.setString('widget_updated_at', payload.lastUpdatedTime);
    } catch (_) {}
  }

  /// Retrieves current widget payload
  Future<SmartWidgetPayload> getWidgetData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final dynamic decoded = jsonDecode(raw);
        if (decoded is Map) {
          return SmartWidgetPayload.fromJson(Map<String, dynamic>.from(decoded));
        }
      }
    } catch (_) {}

    return const SmartWidgetPayload(
      topTask: 'Review Q3 Strategic Liquidity Memo',
      briefingHeadline: 'HiTech Sovereign Intelligence Active',
      isVaultLocked: true,
      activeSessionsCount: 0,
      lastUpdatedTime: '',
      deepLinks: defaultDeepLinks,
    );
  }

  /// App Group identifier for iOS WidgetKit integration
  String get appGroupId => _appGroupId;
}
