import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/features/briefing/models/briefing_interactive_models.dart';

const String _kNotificationsStorageKey = 'hitech_notifications_v1';

class NotificationsState {
  final List<BriefingNotificationItem> items;
  final String filter; // 'All' | 'Unread'

  const NotificationsState({
    this.items = const [],
    this.filter = 'All',
  });

  int get unreadCount => items.where((n) => !n.isRead).length;

  List<BriefingNotificationItem> get visibleItems => filter == 'Unread'
      ? items.where((n) => !n.isRead).toList()
      : items;

  NotificationsState copyWith({
    List<BriefingNotificationItem>? items,
    String? filter,
  }) {
    return NotificationsState(
      items: items ?? this.items,
      filter: filter ?? this.filter,
    );
  }
}

final notificationsControllerProvider =
    StateNotifierProvider<NotificationsController, NotificationsState>((ref) {
  return NotificationsController();
});

final unreadNotificationsCountProvider = Provider<int>((ref) {
  return ref.watch(notificationsControllerProvider).unreadCount;
});

class NotificationsController extends StateNotifier<NotificationsState> {
  bool _hasMutated = false;

  static const List<BriefingNotificationItem> _defaultItems = [
    BriefingNotificationItem(
      id: 'notif-1',
      title: 'High Impact Signal: 2nm Silicon Breakthrough',
      body: 'Wafer-scale packaging update lowers datacenter inference thermal overhead by 38%.',
      category: 'Signal',
      timeAgo: '18m ago',
      isRead: false,
      routeTarget: '/briefing',
    ),
    BriefingNotificationItem(
      id: 'notif-2',
      title: 'Pending Priority: Executive Strategy Sync (10:00 AM)',
      body: 'Q4 compute capital budget deck ready. Tap Pending Tasks to review prep checklist.',
      category: 'Task',
      timeAgo: '45m ago',
      isRead: false,
      routeTarget: '/briefing',
    ),
    BriefingNotificationItem(
      id: 'notif-3',
      title: 'Macro Alert: FOMC / US 10Y Yield Movement',
      body: 'Treasury yield & FX volatility elevated ahead of afternoon macro window.',
      category: 'Signal',
      timeAgo: '1h ago',
      isRead: false,
      routeTarget: '/forex-calendar',
    ),
    BriefingNotificationItem(
      id: 'notif-4',
      title: 'Sovereign Vault Compliance Verified',
      body: 'Zero-knowledge AES encryption & automatic session lock posture active.',
      category: 'Vault',
      timeAgo: '3h ago',
      isRead: true,
      routeTarget: '/vault',
    ),
  ];

  NotificationsController()
      : super(const NotificationsState(items: _defaultItems)) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_hasMutated) return;
      final raw = prefs.getString(_kNotificationsStorageKey);
      if (raw != null && raw.trim().isNotEmpty) {
        final decoded = (jsonDecode(raw) as List<dynamic>)
            .map((e) => BriefingNotificationItem.fromJson(e as Map<String, dynamic>))
            .toList();
        if (decoded.isNotEmpty) {
          state = state.copyWith(items: decoded);
        }
      }
    } catch (_) {
      // Fall back to default seeded notifications cleanly
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(state.items.map((e) => e.toJson()).toList());
      await prefs.setString(_kNotificationsStorageKey, encoded);
    } catch (_) {}
  }

  void setFilter(String filter) {
    state = state.copyWith(filter: filter);
  }

  Future<void> markRead(String id) async {
    _hasMutated = true;
    state = state.copyWith(
      items: state.items
          .map((n) => n.id == id ? n.copyWith(isRead: true) : n)
          .toList(),
    );
    await _persist();
  }

  Future<void> toggleRead(String id) async {
    _hasMutated = true;
    state = state.copyWith(
      items: state.items
          .map((n) => n.id == id ? n.copyWith(isRead: !n.isRead) : n)
          .toList(),
    );
    await _persist();
  }

  Future<void> markAllRead() async {
    _hasMutated = true;
    state = state.copyWith(
      items: state.items.map((n) => n.copyWith(isRead: true)).toList(),
    );
    await _persist();
  }

  Future<void> clearRead() async {
    _hasMutated = true;
    state = state.copyWith(
      items: state.items.where((n) => !n.isRead).toList(),
    );
    await _persist();
  }

  Future<void> pushNotification(BriefingNotificationItem item) async {
    _hasMutated = true;
    state = state.copyWith(items: [item, ...state.items]);
    await _persist();
  }
}

