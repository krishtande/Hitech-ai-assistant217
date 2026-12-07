import 'package:flutter/foundation.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/features/reminders/models/smart_reminder.dart';
import 'package:hitech/features/reminders/services/local_notification_service.dart';

/// Optional local alert scheduler that notifies 15 minutes before upcoming High-impact events.
class CalendarNotificationScheduler {
  CalendarNotificationScheduler._();
  static final CalendarNotificationScheduler instance = CalendarNotificationScheduler._();

  final Set<String> _scheduledIds = <String>{};

  int get scheduledCount => _scheduledIds.length;

  /// Cancels all previously scheduled economic calendar alerts.
  void cancelAll() {
    for (final id in _scheduledIds.toList()) {
      LocalNotificationService.instance.cancelReminder(id);
    }
    _scheduledIds.clear();
  }

  /// Schedules local notifications 15 minutes before each upcoming High-impact event.
  Future<int> scheduleHighImpactAlerts(
    List<EconomicEventItem> events, {
    required bool enabled,
    DateTime? nowOverride,
  }) async {
    cancelAll();
    if (!enabled) return 0;

    final nowUtc = (nowOverride ?? DateTime.now()).toUtc();
    int count = 0;

    for (final ev in events) {
      if (ev.impact.toLowerCase() != 'high') continue;
      final iso = (ev.utcDatetime ?? ev.isoDatetime).trim();
      final eventUtc = DateTime.tryParse(iso)?.toUtc();
      if (eventUtc == null) continue;

      final notifyAtUtc = eventUtc.subtract(const Duration(minutes: 15));
      final untilNotify = notifyAtUtc.difference(nowUtc);
      if (untilNotify <= Duration.zero || untilNotify.inDays > 7) continue;

      final draftId = 'cal-alert-${ev.id}';
      final draft = SmartReminderDraft(
        id: draftId,
        title: '15m to High-Impact Event: ${ev.title} (${ev.currency})',
        scheduledAt: notifyAtUtc.toLocal(),
        priority: 'High',
        originalText: ev.title,
      );
      try {
        await LocalNotificationService.instance.scheduleReminder(draft);
        _scheduledIds.add(draftId);
        count++;
      } catch (e) {
        debugPrint('[CalendarNotificationScheduler] Skipped $draftId: $e');
      }
    }
    return count;
  }
}
