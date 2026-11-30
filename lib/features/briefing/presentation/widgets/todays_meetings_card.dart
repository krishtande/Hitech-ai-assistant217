import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/briefing/models/calendar_meeting.dart';
import 'package:hitech/features/briefing/presentation/widgets/pending_tasks_sheet.dart';
import 'package:hitech/features/briefing/state/calendar_meetings_controller.dart';
import 'package:hitech/shared/widgets/glass_card.dart';

/// Executive "Aaj Ki Meetings" card showing today's device calendar events on Mobile
/// (with permission flow) and cleanly falling back to app tasks, reminders & agenda
/// on Web/Desktop platforms.
class TodaysMeetingsCard extends ConsumerWidget {
  const TodaysMeetingsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appTheme = context.appTheme;
    final state = ref.watch(calendarMeetingsProvider);
    final notifier = ref.read(calendarMeetingsProvider.notifier);

    final primaryBtnText = appTheme.primary.computeLuminance() > 0.45
        ? const Color(0xFF0A0A0C)
        : Colors.white;

    return GlassCard(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38.0,
                height: 38.0,
                decoration: BoxDecoration(
                  color: appTheme.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11.0),
                  border: Border.all(
                    color: appTheme.primary.withValues(alpha: 0.35),
                  ),
                ),
                child: Icon(
                  Icons.event_available_rounded,
                  color: appTheme.primary,
                  size: 20.0,
                ),
              ),
              const SizedBox(width: 12.0),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Aaj Ki Meetings',
                          style: GoogleFonts.playfairDisplay(
                            color: appTheme.text,
                            fontSize: 18.0,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 8.0),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                          decoration: BoxDecoration(
                            color: appTheme.primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(20.0),
                            border: Border.all(
                              color: appTheme.primary.withValues(alpha: 0.32),
                            ),
                          ),
                          child: Text(
                            '${state.meetings.length} Events',
                            style: GoogleFonts.inter(
                              color: appTheme.primary,
                              fontSize: 11.0,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2.0),
                    Text(
                      state.isUsingDeviceCalendar
                          ? 'Synced from Device Calendar'
                          : 'Smart Schedule (Tasks, Reminders & Agenda)',
                      style: GoogleFonts.inter(
                        color: appTheme.mutedText,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh Calendar',
                onPressed: state.isLoading
                    ? null
                    : () => notifier.loadTodaysMeetings(
                          requestPermission: state.status == CalendarAccessStatus.denied ||
                              state.status == CalendarAccessStatus.permanentlyDenied,
                        ),
                icon: Icon(
                  Icons.refresh_rounded,
                  color: appTheme.mutedText,
                  size: 20.0,
                ),
              ),
              TextButton.icon(
                onPressed: () => PendingTasksSheet.show(context),
                icon: Icon(Icons.add_rounded, size: 16.0, color: appTheme.primary),
                label: Text(
                  'New Task',
                  style: GoogleFonts.inter(
                    color: appTheme.primary,
                    fontSize: 12.0,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),

          if (state.status == CalendarAccessStatus.denied ||
              state.status == CalendarAccessStatus.permanentlyDenied) ...[
            const SizedBox(height: 12.0),
            Container(
              padding: const EdgeInsets.all(12.0),
              decoration: BoxDecoration(
                color: appTheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12.0),
                border: Border.all(color: appTheme.primary.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Icon(Icons.calendar_month_rounded, color: appTheme.primary, size: 20.0),
                  const SizedBox(width: 10.0),
                  Expanded(
                    child: Text(
                      state.statusMessage ??
                          'Device calendar events dekhne ke liye permission allow karein.',
                      style: GoogleFonts.inter(
                        color: appTheme.text,
                        fontSize: 12.0,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8.0),
                  ElevatedButton(
                    onPressed: () => notifier.loadTodaysMeetings(requestPermission: true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: appTheme.primary,
                      foregroundColor: primaryBtnText,
                      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
                    ),
                    child: const Text('Allow Access', style: TextStyle(fontSize: 11.5)),
                  ),
                ],
              ),
            ),
          ],

          if (state.errorMessage != null) ...[
            const SizedBox(height: 12.0),
            Container(
              padding: const EdgeInsets.all(12.0),
              decoration: BoxDecoration(
                color: appTheme.error.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12.0),
                border: Border.all(color: appTheme.error.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline_rounded, color: appTheme.error, size: 18.0),
                  const SizedBox(width: 8.0),
                  Expanded(
                    child: Text(
                      state.errorMessage!,
                      style: GoogleFonts.inter(
                        color: appTheme.text,
                        fontSize: 12.0,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => notifier.loadTodaysMeetings(),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 14.0),

          if (state.isLoading)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 18.0,
                    height: 18.0,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.0,
                      color: appTheme.primary,
                    ),
                  ),
                  const SizedBox(width: 10.0),
                  Text(
                    'Aaj ki meetings load ho rahi hain...',
                    style: GoogleFonts.inter(
                      color: appTheme.mutedText,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            )
          else if (state.meetings.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18.0),
              decoration: BoxDecoration(
                color: appTheme.surfaceHigh,
                borderRadius: BorderRadius.circular(14.0),
                border: Border.all(color: appTheme.border),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.event_busy_rounded,
                    color: appTheme.mutedText,
                    size: 28.0,
                  ),
                  const SizedBox(height: 8.0),
                  Text(
                    'Aaj koi scheduled meeting ya task nahi hai.',
                    style: GoogleFonts.inter(
                      color: appTheme.text,
                      fontSize: 13.0,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4.0),
                  Text(
                    'Naya task ya reminder add karne ke liye "+ New Task" par tap karein.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      color: appTheme.mutedText,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: state.meetings.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8.0),
              itemBuilder: (context, idx) {
                final m = state.meetings[idx];
                return _MeetingRow(meeting: m, appTheme: appTheme);
              },
            ),
        ],
      ),
    );
  }
}

class _MeetingRow extends StatelessWidget {
  final CalendarMeeting meeting;
  final AppThemeExtension appTheme;

  const _MeetingRow({
    required this.meeting,
    required this.appTheme,
  });

  @override
  Widget build(BuildContext context) {
    final badgeColor = switch (meeting.source) {
      CalendarEventSource.deviceCalendar => appTheme.primary,
      CalendarEventSource.appReminder => appTheme.warning,
      CalendarEventSource.strategicAgenda => appTheme.secondary,
      CalendarEventSource.appTask => appTheme.success,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 10.0),
      decoration: BoxDecoration(
        color: appTheme.surfaceHigh.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: appTheme.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 88.0,
            padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 5.0),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8.0),
              border: Border.all(color: badgeColor.withValues(alpha: 0.35)),
            ),
            child: Text(
              meeting.timeLabel,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                color: badgeColor,
                fontSize: 11.0,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 12.0),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  meeting.title,
                  style: GoogleFonts.inter(
                    color: meeting.isCompleted ? appTheme.mutedText : appTheme.text,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    decoration: meeting.isCompleted ? TextDecoration.lineThrough : null,
                  ),
                ),
                const SizedBox(height: 3.0),
                Wrap(
                  spacing: 8.0,
                  runSpacing: 4.0,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      meeting.sourceDisplayLabel,
                      style: GoogleFonts.inter(
                        color: appTheme.mutedText,
                        fontSize: 11.0,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (meeting.location.trim().isNotEmpty)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.location_on_outlined, size: 12.0, color: appTheme.mutedText),
                          const SizedBox(width: 2.0),
                          Text(
                            meeting.location,
                            style: GoogleFonts.inter(
                              color: appTheme.mutedText,
                              fontSize: 11.0,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (meeting.isCompleted)
            Icon(Icons.check_circle_rounded, color: appTheme.success, size: 18.0),
        ],
      ),
    );
  }
}

