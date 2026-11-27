/// Origin of a meeting / scheduled item shown in Aaj Ki Meetings.
enum CalendarEventSource {
  deviceCalendar,
  appReminder,
  appTask,
  strategicAgenda,
}

/// Permission / platform status for device calendar access.
enum CalendarAccessStatus {
  loading,
  granted,
  denied,
  permanentlyDenied,
  unsupportedPlatform,
  error,
}

/// Normalized meeting / calendar item displayed in "Aaj Ki Meetings" and spoken in voice briefings.
class CalendarMeeting {
  final String id;
  final String title;
  final DateTime startTime;
  final DateTime? endTime;
  final String timeLabel;
  final String location;
  final CalendarEventSource source;
  final bool isCompleted;

  const CalendarMeeting({
    required this.id,
    required this.title,
    required this.startTime,
    this.endTime,
    required this.timeLabel,
    this.location = '',
    required this.source,
    this.isCompleted = false,
  });

  String get sourceDisplayLabel {
    return switch (source) {
      CalendarEventSource.deviceCalendar => 'Device Calendar',
      CalendarEventSource.appReminder => 'Smart Reminder',
      CalendarEventSource.appTask => 'Pending Task',
      CalendarEventSource.strategicAgenda => 'Executive Agenda',
    };
  }
}

