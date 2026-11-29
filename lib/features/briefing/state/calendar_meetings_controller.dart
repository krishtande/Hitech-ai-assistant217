import 'package:device_calendar/device_calendar.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/features/briefing/models/briefing_interactive_models.dart';
import 'package:hitech/features/briefing/models/calendar_meeting.dart';
import 'package:hitech/features/briefing/state/briefing_controller.dart';
import 'package:hitech/features/reminders/models/smart_reminder.dart';
import 'package:hitech/features/reminders/state/reminder_controller.dart';

class CalendarMeetingsState {
  final List<CalendarMeeting> meetings;
  final CalendarAccessStatus status;
  final bool isUsingDeviceCalendar;
  final String? statusMessage;
  final String? errorMessage;

  const CalendarMeetingsState({
    this.meetings = const [],
    this.status = CalendarAccessStatus.loading,
    this.isUsingDeviceCalendar = false,
    this.statusMessage,
    this.errorMessage,
  });

  bool get isLoading => status == CalendarAccessStatus.loading;

  String buildSpeechSummary() {
    if (meetings.isEmpty) {
      return 'Aaj ke calendar mein koi meeting scheduled nahi hai.';
    }
    final topItems = meetings
        .take(4)
        .map((m) => '${m.title} at ${m.timeLabel}')
        .join(', ');
    return 'Aaj ki meetings aur schedule mein ${meetings.length} items hain: $topItems.';
  }

  CalendarMeetingsState copyWith({
    List<CalendarMeeting>? meetings,
    CalendarAccessStatus? status,
    bool? isUsingDeviceCalendar,
    String? statusMessage,
    bool clearStatusMessage = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CalendarMeetingsState(
      meetings: meetings ?? this.meetings,
      status: status ?? this.status,
      isUsingDeviceCalendar: isUsingDeviceCalendar ?? this.isUsingDeviceCalendar,
      statusMessage: clearStatusMessage ? null : (statusMessage ?? this.statusMessage),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final calendarMeetingsProvider =
    StateNotifierProvider<CalendarMeetingsController, CalendarMeetingsState>((ref) {
  final briefingState = ref.watch(briefingControllerProvider);
  final reminders = ref.watch(scheduledRemindersProvider);
  return CalendarMeetingsController(
    tasks: briefingState.tasks,
    agenda: briefingState.digest?.agenda ?? const [],
    reminders: reminders,
  );
});

/// Manages today's meetings feed: reads real `device_calendar` events on Android/iOS
/// with permission handling, and cleanly falls back to app tasks, reminders & agenda
/// on Web, Windows, Linux, and macOS (or when calendar access isn't granted).
class CalendarMeetingsController extends StateNotifier<CalendarMeetingsState> {
  final List<ExecutiveTask> _tasks;
  final List<AgendaItem> _agenda;
  final List<SmartReminderDraft> _reminders;
  final bool _autoLoad;

  DeviceCalendarPlugin? _plugin;

  CalendarMeetingsController({
    required List<ExecutiveTask> tasks,
    required List<AgendaItem> agenda,
    required List<SmartReminderDraft> reminders,
    bool autoLoad = true,
  })  : _tasks = tasks,
        _agenda = agenda,
        _reminders = reminders,
        _autoLoad = autoLoad,
        super(const CalendarMeetingsState()) {
    if (_autoLoad) {
      loadTodaysMeetings();
    }
  }

  static bool get isMobileDeviceCalendarSupported {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  Future<void> loadTodaysMeetings({bool requestPermission = false}) async {
    if (mounted) {
      state = state.copyWith(
        status: CalendarAccessStatus.loading,
        clearError: true,
        clearStatusMessage: true,
      );
    }

    if (!isMobileDeviceCalendarSupported) {
      final fallback = buildInAppFallbackMeetings(
        tasks: _tasks,
        agenda: _agenda,
        reminders: _reminders,
      );
      if (mounted) {
        state = state.copyWith(
          meetings: fallback,
          status: CalendarAccessStatus.unsupportedPlatform,
          isUsingDeviceCalendar: false,
          statusMessage:
              'Device calendar sync mobile par available hai; yahan app ke tasks aur reminders dikhaye ja rahe hain.',
        );
      }
      return;
    }

    try {
      _plugin ??= DeviceCalendarPlugin();
      var permResult = await _plugin!.hasPermissions();
      var granted = permResult.isSuccess && (permResult.data ?? false);

      if (!granted && requestPermission) {
        permResult = await _plugin!.requestPermissions();
        granted = permResult.isSuccess && (permResult.data ?? false);
      }

      if (!granted) {
        final fallback = buildInAppFallbackMeetings(
          tasks: _tasks,
          agenda: _agenda,
          reminders: _reminders,
        );
        if (mounted) {
          state = state.copyWith(
            meetings: fallback,
            status: requestPermission
                ? CalendarAccessStatus.permanentlyDenied
                : CalendarAccessStatus.denied,
            isUsingDeviceCalendar: false,
            statusMessage: requestPermission
                ? 'Calendar permission grant nahi hui. App settings se permission allow karein ya in-app schedule dekhein.'
                : 'Device calendar permission abhi grant nahi hui. Permission dein ya app tasks/reminders dekhein.',
          );
        }
        return;
      }

      final calResult = await _plugin!.retrieveCalendars();
      if (calResult.hasErrors) {
        throw Exception(
          calResult.errors.map((e) => e.errorMessage).join(', '),
        );
      }

      final calendars = calResult.data ?? const <Calendar>[];
      final now = DateTime.now();
      final startOfDay = DateTime(now.year, now.month, now.day);
      final endOfDay = startOfDay.add(const Duration(hours: 23, minutes: 59, seconds: 59));

      final fetchedMeetings = <CalendarMeeting>[];
      for (final cal in calendars) {
        if (cal.id == null) continue;
        final evRes = await _plugin!.retrieveEvents(
          cal.id,
          RetrieveEventsParams(startDate: startOfDay, endDate: endOfDay),
        );
        if (!evRes.isSuccess || evRes.data == null) continue;

        for (final ev in evRes.data!) {
          final start = ev.start ?? now;
          final title = (ev.title ?? '').trim();
          if (title.isEmpty) continue;
          final end = ev.end;
          final timeStr = ev.allDay == true
              ? 'All Day'
              : end != null
                  ? '${DateFormat('h:mm a').format(start)} – ${DateFormat('h:mm a').format(end)}'
                  : DateFormat('h:mm a').format(start);
          fetchedMeetings.add(
            CalendarMeeting(
              id: 'dev-${ev.eventId ?? '${cal.id}-${start.millisecondsSinceEpoch}'}',
              title: title,
              startTime: start,
              endTime: end,
              timeLabel: timeStr,
              location: ev.location ?? '',
              source: CalendarEventSource.deviceCalendar,
            ),
          );
        }
      }

      fetchedMeetings.sort((a, b) => a.startTime.compareTo(b.startTime));

      if (fetchedMeetings.isNotEmpty) {
        if (mounted) {
          state = state.copyWith(
            meetings: fetchedMeetings,
            status: CalendarAccessStatus.granted,
            isUsingDeviceCalendar: true,
            statusMessage: 'Synced with device calendar (${fetchedMeetings.length} today)',
          );
        }
      } else {
        final fallback = buildInAppFallbackMeetings(
          tasks: _tasks,
          agenda: _agenda,
          reminders: _reminders,
        );
        if (mounted) {
          state = state.copyWith(
            meetings: fallback,
            status: CalendarAccessStatus.granted,
            isUsingDeviceCalendar: false,
            statusMessage:
                'Device calendar me aaj koi event nahi tha; app schedule & reminders dikhaye ja rahe hain.',
          );
        }
      }
    } catch (e) {
      final fallback = buildInAppFallbackMeetings(
        tasks: _tasks,
        agenda: _agenda,
        reminders: _reminders,
      );
      if (mounted) {
        state = state.copyWith(
          meetings: fallback,
          status: CalendarAccessStatus.error,
          isUsingDeviceCalendar: false,
          errorMessage: 'Calendar read karne me samasya aayi: $e',
        );
      }
    }
  }

  /// Combines today's Smart Reminders, today's Executive Tasks, and Strategic Agenda
  /// into a clean chronologically sorted meeting list.
  static List<CalendarMeeting> buildInAppFallbackMeetings({
    required List<ExecutiveTask> tasks,
    required List<AgendaItem> agenda,
    required List<SmartReminderDraft> reminders,
    DateTime? referenceNow,
  }) {
    final now = referenceNow ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final items = <CalendarMeeting>[];
    final seenTitles = <String>{};

    // 1. Confirmed Smart Reminders due today
    for (final rem in reminders) {
      final d = DateTime(rem.scheduledAt.year, rem.scheduledAt.month, rem.scheduledAt.day);
      if (d == today) {
        final key = rem.title.trim().toLowerCase();
        if (seenTitles.add(key)) {
          items.add(
            CalendarMeeting(
              id: 'rem-${rem.id}',
              title: rem.title,
              startTime: rem.scheduledAt,
              timeLabel: DateFormat('h:mm a').format(rem.scheduledAt),
              source: CalendarEventSource.appReminder,
            ),
          );
        }
      }
    }

    // 2. Digest Strategic Agenda items for today
    for (final ag in agenda) {
      final key = ag.title.trim().toLowerCase();
      if (!seenTitles.add(key)) continue;
      final parsedStart = _parseTimeLabel(today, ag.time);
      items.add(
        CalendarMeeting(
          id: 'ag-${ag.id}',
          title: ag.title,
          startTime: parsedStart,
          timeLabel: ag.time,
          location: ag.location,
          source: CalendarEventSource.strategicAgenda,
          isCompleted: ag.isCompleted,
        ),
      );
    }

    // 3. Executive Tasks due today (excluding tomorrow / parso / future explicit dates)
    for (final task in tasks) {
      if (!_isTaskDueToday(task.dueTime, today)) continue;
      final key = task.title.trim().toLowerCase();
      if (!seenTitles.add(key)) continue;
      final parsedStart = _parseTimeLabel(today, task.dueTime);
      items.add(
        CalendarMeeting(
          id: 'task-${task.id}',
          title: task.title,
          startTime: parsedStart,
          timeLabel: task.dueTime,
          source: CalendarEventSource.appTask,
          isCompleted: task.isCompleted,
        ),
      );
    }

    items.sort((a, b) => a.startTime.compareTo(b.startTime));
    return items;
  }

  static bool _isTaskDueToday(String rawDue, DateTime today) {
    final lowerDue = rawDue.toLowerCase();
    if (lowerDue.contains('tomorrow') ||
        lowerDue.contains('kal') ||
        lowerDue.contains('कल') ||
        lowerDue.contains('parso') ||
        lowerDue.contains('परसों') ||
        lowerDue.contains('next ')) {
      return false;
    }
    final dateMatch = RegExp(
      r'\b(\d{1,2})\s+(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)\b',
      caseSensitive: false,
    ).firstMatch(lowerDue);
    if (dateMatch != null) {
      final todayTag = DateFormat('d MMM').format(today).toLowerCase();
      final matchedTag = '${int.tryParse(dateMatch.group(1) ?? '') ?? 0} ${dateMatch.group(2)!.toLowerCase()}';
      if (matchedTag != todayTag) {
        return false;
      }
    }
    return true;
  }

  static DateTime _parseTimeLabel(DateTime baseDate, String rawLabel) {
    final m = RegExp(r'(\d{1,2})(?::(\d{2}))?\s*(AM|PM)\b', caseSensitive: false)
            .firstMatch(rawLabel) ??
        RegExp(r'(\d{1,2}):(\d{2})').firstMatch(rawLabel);
    if (m == null) {
      return baseDate.add(const Duration(hours: 9));
    }
    var hour = int.tryParse(m.group(1) ?? '9') ?? 9;
    final min = int.tryParse(m.group(2) ?? '0') ?? 0;
    final ampm = m.groupCount >= 3 ? (m.group(3) ?? '').toUpperCase() : '';
    if (ampm == 'PM' && hour < 12) hour += 12;
    if (ampm == 'AM' && hour == 12) hour = 0;
    return DateTime(baseDate.year, baseDate.month, baseDate.day, hour.clamp(0, 23), min.clamp(0, 59));
  }
}

