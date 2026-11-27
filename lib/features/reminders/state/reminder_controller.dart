import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/features/briefing/models/briefing_interactive_models.dart';
import 'package:hitech/features/briefing/state/briefing_controller.dart';
import 'package:hitech/features/briefing/state/notifications_controller.dart';
import 'package:hitech/features/reminders/models/smart_reminder.dart';
import 'package:hitech/features/reminders/services/local_notification_service.dart';

const String _kRemindersPrefsKey = 'hitech_scheduled_reminders_v1';

/// Holds a pending smart reminder awaiting user confirmation / editing in UI.
final activeReminderDraftProvider = StateProvider<SmartReminderDraft?>((ref) => null);

final scheduledRemindersProvider =
    StateNotifierProvider<ScheduledRemindersController, List<SmartReminderDraft>>((ref) {
  return ScheduledRemindersController(ref);
});

/// Coordinates Smart Reminder persistence, Pending Tasks sync, Notifications panel,
/// and scheduled `flutter_local_notifications` alerts.
class ScheduledRemindersController extends StateNotifier<List<SmartReminderDraft>> {
  final Ref _ref;

  ScheduledRemindersController(this._ref) : super(const []) {
    _loadAndArm();
  }

  Future<void> _loadAndArm() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kRemindersPrefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = (jsonDecode(raw) as List<dynamic>)
            .map((e) => SmartReminderDraft.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        if (mounted) {
          state = decoded;
        }
        final now = DateTime.now();
        for (final rem in decoded) {
          if (rem.scheduledAt.isAfter(now)) {
            await LocalNotificationService.instance.scheduleReminder(
              rem,
              onTrigger: () => _onReminderFired(rem),
            );
          }
        }
      }
    } catch (e) {
      debugPrint('[ScheduledReminders] Load error: $e');
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _kRemindersPrefsKey,
        jsonEncode(state.map((r) => r.toJson()).toList()),
      );
    } catch (_) {}
  }

  /// Confirms and creates a Pending Task + schedules a local notification.
  Future<void> confirmAndSaveReminder(SmartReminderDraft confirmedDraft) async {
    // 1. Add to Briefing / Pending Tasks immediately
    await _ref.read(briefingControllerProvider.notifier).addTask(
          confirmedDraft.title,
          priority: confirmedDraft.priority,
          dueTime: confirmedDraft.toDueTimeLabel(),
        );

    // 2. Persist scheduled reminder record
    state = [confirmedDraft, ...state.where((r) => r.id != confirmedDraft.id)];
    await _persist();

    // 3. Push scheduled confirmation into Notifications panel
    await _ref.read(notificationsControllerProvider.notifier).pushNotification(
          BriefingNotificationItem(
            id: 'rem-set-${confirmedDraft.id}',
            title: 'Reminder Scheduled: ${confirmedDraft.title}',
            body: 'Due ${confirmedDraft.toDueTimeLabel()} · Added to Pending Tasks.',
            category: 'Task',
            timeAgo: 'Just now',
            isRead: false,
            routeTarget: '/briefing',
          ),
        );

    // 4. Arm native / web notification alarm
    await LocalNotificationService.instance.scheduleReminder(
      confirmedDraft,
      onTrigger: () => _onReminderFired(confirmedDraft),
    );
  }

  void _onReminderFired(SmartReminderDraft rem) {
    if (!mounted) return;
    _ref.read(notificationsControllerProvider.notifier).pushNotification(
          BriefingNotificationItem(
            id: 'rem-due-${rem.id}-${DateTime.now().millisecondsSinceEpoch}',
            title: '⏰ Reminder Due: ${rem.title}',
            body: 'Scheduled for ${rem.toDueTimeLabel()}.',
            category: 'Task',
            timeAgo: 'Now',
            isRead: false,
            routeTarget: '/briefing',
          ),
        );
  }

  @override
  void dispose() {
    LocalNotificationService.instance.cancelAllTimers();
    super.dispose();
  }
}

