import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:hitech/features/reminders/models/smart_reminder.dart';

/// Cross-platform notification scheduler using `flutter_local_notifications`
/// with reliable in-app timer dispatch for Web and active Desktop tabs.
class LocalNotificationService {
  LocalNotificationService._();
  static final LocalNotificationService instance = LocalNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  final Map<String, Timer> _activeTimers = {};
  bool _initialized = false;
  bool _tzInitialized = false;

  Future<void> initialize({bool requestPermissions = true}) async {
    if (_initialized) return;

    if (!_tzInitialized) {
      try {
        tzdata.initializeTimeZones();
        _tzInitialized = true;
      } catch (e) {
        debugPrint('[LocalNotificationService] Timezone init skipped: $e');
      }
    }

    try {
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinInit = DarwinInitializationSettings();
      const linuxInit = LinuxInitializationSettings(defaultActionName: 'Open Reminder');
      const windowsInit = WindowsInitializationSettings(
        appName: 'HiTech AI',
        appUserModelId: 'com.hitech.assistant',
        guid: 'd49b0314-ee7a-4626-bf79-97cdb8a991bb',
      );
      const settings = InitializationSettings(
        android: androidInit,
        iOS: darwinInit,
        macOS: darwinInit,
        linux: linuxInit,
        windows: windowsInit,
      );

      await _plugin.initialize(settings: settings);

      if (requestPermissions) {
        if (kIsWeb) {
          await _plugin
              .resolvePlatformSpecificImplementation<WebFlutterLocalNotificationsPlugin>()
              ?.requestNotificationsPermission();
        } else if (defaultTargetPlatform == TargetPlatform.android) {
          await _plugin
              .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
              ?.requestNotificationsPermission();
        }
      }
      _initialized = true;
    } catch (e) {
      // Safe fallback in headless tests / sandboxed browsers
      debugPrint('[LocalNotificationService] Native plugin init unavailable: $e');
    }
  }

  /// Displays an immediate notification (native OS / Web Notification API if permitted).
  Future<void> showImmediate({
    required int id,
    required String title,
    required String body,
  }) async {
    await initialize(requestPermissions: false);
    if (!_initialized) return;
    try {
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'hitech_reminders',
          'Smart Reminders',
          channelDescription: 'Scheduled task reminders from HiTech Assistant',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
        macOS: DarwinNotificationDetails(),
        windows: WindowsNotificationDetails(),
        linux: LinuxNotificationDetails(),
      );
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: details,
      );
    } catch (e) {
      debugPrint('[LocalNotificationService] showImmediate skipped: $e');
    }
  }

  /// Schedules a local notification at [draft.scheduledAt], backed by both
  /// `zonedSchedule` (OS) and an in-app timer for Web / live tabs.
  Future<bool> scheduleReminder(
    SmartReminderDraft draft, {
    VoidCallback? onTrigger,
  }) async {
    await initialize(requestPermissions: true);
    cancelReminder(draft.id);

    final delay = draft.scheduledAt.difference(DateTime.now());
    final notifId = draft.id.hashCode.abs() % 100000;

    // 1. In-app session timer (max 7 days safe Timer span)
    if (delay <= Duration.zero) {
      onTrigger?.call();
      await showImmediate(
        id: notifId,
        title: 'HiTech Reminder',
        body: draft.title,
      );
      return true;
    }

    if (delay.inDays <= 7) {
      _activeTimers[draft.id] = Timer(delay, () {
        _activeTimers.remove(draft.id);
        onTrigger?.call();
        showImmediate(
          id: notifId,
          title: 'HiTech Reminder · ${draft.formattedTime}',
          body: draft.title,
        );
      });
    }

    if (!_initialized) {
      return _activeTimers.containsKey(draft.id);
    }

    // 2. Native/OS scheduled notification
    try {
      if (_tzInitialized) {
        final tzTime = tz.TZDateTime.from(draft.scheduledAt, tz.local);
        const details = NotificationDetails(
          android: AndroidNotificationDetails(
            'hitech_reminders',
            'Smart Reminders',
            channelDescription: 'Scheduled task reminders from HiTech Assistant',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
          macOS: DarwinNotificationDetails(),
          windows: WindowsNotificationDetails(),
        );
        await _plugin.zonedSchedule(
          id: notifId,
          title: 'HiTech Reminder',
          body: '${draft.title} (${draft.formattedTime})',
          scheduledDate: tzTime,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: draft.id,
        );
      }
      return true;
    } catch (e) {
      debugPrint('[LocalNotificationService] zonedSchedule fallback to session timer: $e');
      return _activeTimers.containsKey(draft.id);
    }
  }

  void cancelReminder(String id) {
    _activeTimers.remove(id)?.cancel();
    if (!_initialized) return;
    try {
      _plugin.cancel(id: id.hashCode.abs() % 100000).catchError((_) {});
    } catch (_) {}
  }

  void cancelAllTimers() {
    for (final timer in _activeTimers.values) {
      timer.cancel();
    }
    _activeTimers.clear();
  }
}

