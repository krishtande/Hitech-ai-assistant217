import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/features/briefing/data/briefing_repository.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/features/briefing/models/briefing_interactive_models.dart';
import 'package:hitech/features/briefing/models/calendar_meeting.dart';
import 'package:hitech/features/briefing/models/weekly_report_data.dart';
import 'package:hitech/features/briefing/presentation/briefing_screen.dart';
import 'package:hitech/features/briefing/presentation/weekly_report_screen.dart';
import 'package:hitech/features/briefing/presentation/widgets/briefing_export_sheet.dart';
import 'package:hitech/features/briefing/presentation/widgets/todays_meetings_card.dart';
import 'package:hitech/features/briefing/services/briefing_pdf_service.dart';
import 'package:hitech/features/briefing/services/briefing_speech_service.dart';
import 'package:hitech/features/briefing/state/briefing_controller.dart';
import 'package:hitech/features/briefing/state/briefing_state.dart';
import 'package:hitech/features/briefing/state/calendar_meetings_controller.dart';
import 'package:hitech/features/briefing/state/weekly_report_controller.dart';
import 'package:hitech/features/reminders/models/smart_reminder.dart';
import 'package:hitech/features/voice/services/voice_command_router.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  BriefingDigest sampleDigest() {
    return const BriefingDigest(
      greeting: 'Good morning, Executive',
      dateString: 'Friday, November 27, 2026',
      executiveSummary: 'Markets remain constructive across AI silicon and sovereign compute.',
      keyTakeaways: ['Yield stability supports risk assets.', 'Zero-knowledge vault verified.'],
      markets: [
        MacroMarketItem(
          symbol: 'S&P 500',
          name: 'US Benchmark',
          price: '7,623.68',
          changePercent: '+0.42%',
          isPositive: true,
          note: 'Official Close',
        ),
      ],
      agenda: [
        AgendaItem(
          id: 'ag-1',
          time: '10:00 AM',
          title: 'Board Strategy Sync',
          location: 'Executive Boardroom',
          priority: 'Critical',
          isCompleted: false,
          preparationNote: 'Bring Q4 compute allocation slides.',
        ),
      ],
      signals: [
        IntelligenceSignal(
          id: 'sig-1',
          category: 'AI & Silicon',
          headline: '2nm Wafer Architecture Boosts Inference Efficiency',
          summary: 'Major drop in thermal throttling observed in datacenter clusters.',
          source: 'Bloomberg',
          impact: 'High Impact',
          impactLevel: 'High',
          impactScore: 9.5,
          confidencePercent: 96,
          trendPoints: [0.4, 0.6, 0.8],
          timeAgo: '15m ago',
          readDuration: '2 min read',
        ),
      ],
      recommendedActions: ['Approve Q4 compute budget'],
    );
  }

  group('Briefing PDF Export Service & Sheet', () {
    test('buildDailyBriefingPdf creates valid %PDF bytes and handles empty/unicode safely', () async {
      final now = DateTime(2026, 11, 27, 9, 30);
      final bytes = await BriefingPdfService.buildDailyBriefingPdf(
        digest: sampleDigest(),
        tasks: [
          ExecutiveTask(
            id: 't1',
            title: 'Approve ₹10 Cr Compute — Phase 🔥',
            priority: 'High',
            dueTime: '11:30 AM',
            createdAt: now,
          ),
        ],
        meetings: [
          CalendarMeeting(
            id: 'm1',
            title: 'Investor Call — Series B',
            startTime: now.add(const Duration(hours: 2)),
            timeLabel: '11:30 AM',
            location: 'Zoom Secure',
            source: CalendarEventSource.appReminder,
          ),
        ],
        vaultSummary: 'Private Vault encrypted & locked',
        pinnedSignalIds: const {'sig-1'},
      );

      expect(bytes.length, greaterThan(500));
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');

      // Empty collections produce a clean valid PDF too
      const emptyDigest = BriefingDigest(
        greeting: 'Good morning',
        dateString: 'Today',
        executiveSummary: '',
        keyTakeaways: [],
        markets: [],
        agenda: [],
        signals: [],
        recommendedActions: [],
      );
      final emptyBytes = await BriefingPdfService.buildDailyBriefingPdf(
        digest: emptyDigest,
        tasks: const [],
        meetings: const [],
        vaultSummary: 'Locked',
      );
      expect(String.fromCharCodes(emptyBytes.take(5)), '%PDF-');
    });

    test('buildWeeklyReportPdf creates valid %PDF bytes for thisWeek and lastWeek', () async {
      final summary = WeeklyReportController.computeSummary(
        period: WeeklyPeriod.thisWeek,
        tasks: [
          ExecutiveTask(
            id: 't1',
            title: 'Audit Vault Keys',
            isCompleted: true,
            createdAt: DateTime.now(),
          ),
        ],
        signals: sampleDigest().signals,
        meetingsCount: 3,
      );

      final bytes = await BriefingPdfService.buildWeeklyReportPdf(summary: summary);
      expect(bytes.length, greaterThan(500));
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    });

    testWidgets('BriefingExportSheet renders Ready state, Share, Save & Error retry', (tester) async {
      var attempts = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BriefingExportSheet(
              title: 'Export Executive Briefing PDF',
              subtitle: 'Friday, November 27, 2026',
              filename: 'test_briefing.pdf',
              includedSections: const ['KPI Summary', '3 Signals', '2 Meetings'],
              pdfBuilder: () async {
                attempts++;
                if (attempts == 1) {
                  throw Exception('Simulated render failure');
                }
                return BriefingPdfService.buildWeeklyReportPdf(
                  summary: WeeklyReportController.computeSummary(
                    period: WeeklyPeriod.thisWeek,
                    tasks: const [],
                    signals: const [],
                  ),
                );
              },
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('PDF Generation Failed'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('test_briefing.pdf'), findsOneWidget);
      expect(find.text('Share'), findsOneWidget);
      expect(find.text('Preview / Print'), findsOneWidget);
      expect(find.byIcon(Icons.download_rounded), findsOneWidget);
    });
  });

  group('Weekly Report Controller & Screen', () {
    test('computeSummary calculates Mon-Sun buckets, completion %, and switches week periods', () {
      final monday = DateTime(2026, 11, 23, 10, 0); // Monday
      final wednesday = DateTime(2026, 11, 25, 11, 0); // Wednesday (referenceNow)

      final tasks = [
        ExecutiveTask(id: '1', title: 'Done 1', isCompleted: true, createdAt: monday),
        ExecutiveTask(id: '2', title: 'Done 2', isCompleted: true, createdAt: wednesday),
        ExecutiveTask(id: '3', title: 'Pending 1', isCompleted: false, createdAt: wednesday),
      ];

      final thisWeek = WeeklyReportController.computeSummary(
        period: WeeklyPeriod.thisWeek,
        tasks: tasks,
        signals: sampleDigest().signals,
        meetingsCount: 2,
        referenceNow: wednesday,
      );
      final lastWeek = WeeklyReportController.computeSummary(
        period: WeeklyPeriod.lastWeek,
        tasks: tasks,
        signals: sampleDigest().signals,
        meetingsCount: 2,
        referenceNow: wednesday,
      );

      expect(thisWeek.days.length, 7);
      expect(thisWeek.days.map((d) => d.dayLabel).toList(),
          ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']);
      expect(thisWeek.totalCompleted, greaterThanOrEqualTo(2));
      expect(thisWeek.totalPending, greaterThanOrEqualTo(1));
      expect(thisWeek.rangeLabel, isNot(equals(lastWeek.rangeLabel)));

      final empty = WeeklyReportController.computeSummary(
        period: WeeklyPeriod.thisWeek,
        tasks: const [],
        signals: const [],
        referenceNow: wednesday,
      );
      expect(empty.isEmpty, isTrue);
      expect(empty.completionRatePercent, 0.0);
    });

    testWidgets('WeeklyReportScreen displays BarChart, Mon-Sun labels, legend, and week switcher',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: WeeklyReportScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Weekly Report'), findsOneWidget);
      expect(find.byType(BarChart), findsOneWidget);
      expect(find.text('Mon'), findsWidgets);
      expect(find.text('Sun'), findsWidgets);
      expect(find.text('Completed'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      expect(find.text('Signals'), findsOneWidget);
      expect(find.text('Export PDF'), findsOneWidget);

      await tester.tap(find.text('Pichla Hafta (Last Week)'));
      await tester.pumpAndSettle();
      expect(find.byType(BarChart), findsOneWidget);
    });

    testWidgets('WeeklyReportScreen handles empty telemetry state cleanly', (tester) async {
      final emptyController = _FakeWeeklyReportController(
        WeeklyReportState(
          selectedPeriod: WeeklyPeriod.thisWeek,
          summary: WeeklyReportController.computeSummary(
            period: WeeklyPeriod.thisWeek,
            tasks: const [],
            signals: const [],
          ),
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            weeklyReportControllerProvider.overrideWith((_) => emptyController),
          ],
          child: const MaterialApp(
            home: WeeklyReportScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Is hafte koi activity record nahi hui'), findsOneWidget);
      expect(find.text('Refresh Telemetry'), findsOneWidget);
    });
  });

  group('Calendar Integration & Voice Briefing', () {
    test('buildInAppFallbackMeetings merges today reminders, agenda, and today tasks chronologically',
        () {
      final now = DateTime(2026, 11, 27, 8, 30);
      final meetings = CalendarMeetingsController.buildInAppFallbackMeetings(
        referenceNow: now,
        reminders: [
          SmartReminderDraft(
            id: 'r1',
            title: 'Evening Portfolio Sync',
            scheduledAt: DateTime(2026, 11, 27, 17, 0),
            originalText: 'aaj shaam 5 baje',
          ),
          SmartReminderDraft(
            id: 'r2',
            title: 'Tomorrow Meeting Should Exclude',
            scheduledAt: DateTime(2026, 11, 28, 10, 0),
            originalText: 'kal 10 baje',
          ),
        ],
        agenda: const [
          AgendaItem(
            id: 'a1',
            time: '10:00 AM',
            title: 'Executive Strategy Sync',
            location: 'Boardroom A',
            priority: 'Critical',
            isCompleted: false,
            preparationNote: 'Slides',
          ),
        ],
        tasks: [
          ExecutiveTask(
            id: 't1',
            title: 'Afternoon Treasury Audit',
            dueTime: '02:00 PM',
            createdAt: now,
          ),
          ExecutiveTask(
            id: 't1b',
            title: 'Late Afternoon Check-in',
            dueTime: '27 Nov, 4 PM',
            createdAt: now,
          ),
          ExecutiveTask(
            id: 't2',
            title: 'Next Day Task',
            dueTime: 'Tomorrow 9:00 AM',
            createdAt: now,
          ),
          ExecutiveTask(
            id: 't3',
            title: 'Future Date Reminder Task',
            dueTime: '30 Nov, 5:00 PM',
            createdAt: now,
          ),
          ExecutiveTask(
            id: 't4',
            title: 'Parso Hindi Reminder Task',
            dueTime: 'Parso 11:00 AM',
            createdAt: now,
          ),
        ],
      );

      expect(meetings.length, 4);
      expect(meetings[0].title, 'Executive Strategy Sync');
      expect(meetings[1].title, 'Afternoon Treasury Audit');
      expect(meetings[2].title, 'Late Afternoon Check-in');
      expect(meetings[3].title, 'Evening Portfolio Sync');
    });

    test('VoiceCommandRouter briefing summary includes today calendar meetings', () {
      final result = VoiceCommandRouter.route(
        transcript: 'aaj ka briefing sunao',
        briefingState: BriefingState(digest: sampleDigest()),
        todayMeetingsSummary:
            'Aaj ki meetings aur schedule mein 2 items hain: Board Strategy Sync at 10:00 AM.',
      );

      expect(result.type, VoiceCommandType.readBriefing);
      expect(result.speechText, contains('Board Strategy Sync at 10:00 AM'));
      expect(result.displayMarkdown, contains('Board Strategy Sync at 10:00 AM'));
    });

    testWidgets('TodaysMeetingsCard handles permission denied banner, empty state & meetings list',
        (tester) async {
      final controller = _FakeCalendarController(
        const CalendarMeetingsState(
          status: CalendarAccessStatus.denied,
          statusMessage: 'Device calendar permission abhi grant nahi hui.',
          meetings: [],
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            calendarMeetingsProvider.overrideWith((_) => controller),
          ],
          child: const MaterialApp(
            home: Scaffold(body: SingleChildScrollView(child: TodaysMeetingsCard())),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Aaj Ki Meetings'), findsOneWidget);
      expect(find.text('Allow Access'), findsOneWidget);
      expect(find.text('Aaj koi scheduled meeting ya task nahi hai.'), findsOneWidget);
    });

    testWidgets('TodaysMeetingsCard renders meetings list, loading state & error retry banner',
        (tester) async {
      final now = DateTime(2026, 11, 27, 10, 0);
      final controller = _FakeCalendarController(
        CalendarMeetingsState(
          status: CalendarAccessStatus.error,
          errorMessage: 'Calendar sync timeout.',
          meetings: [
            CalendarMeeting(
              id: 'm1',
              title: 'Board Strategy Call',
              startTime: now,
              timeLabel: '10:00 AM',
              location: 'Boardroom',
              source: CalendarEventSource.deviceCalendar,
            ),
          ],
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            calendarMeetingsProvider.overrideWith((_) => controller),
          ],
          child: const MaterialApp(
            home: Scaffold(body: SingleChildScrollView(child: TodaysMeetingsCard())),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Calendar sync timeout.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Board Strategy Call'), findsOneWidget);
      expect(find.text('1 Events'), findsOneWidget);
    });

    test('BriefingController.cycleAudioSpeed retains calendar meetings script while speaking',
        () async {
      final speech = _RecordingSpeechEngine();
      final controller = BriefingController(
        BriefingRepository(),
        speechEngine: speech,
      );

      final customScript = controller.buildMorningSpeechText(
        meetingsSummary: 'Aaj ki meetings me 2 events hain: Board Strategy Call.',
      );
      controller.toggleAudioPlayer(customScript);
      expect(speech.spokenScripts.last, contains('Board Strategy Call'));

      controller.cycleAudioSpeed();
      expect(speech.spokenScripts.length, 2);
      expect(speech.spokenScripts.last, contains('Board Strategy Call'));
      expect(speech.lastRate, greaterThan(1.0));
      controller.toggleAudioPlayer();
      controller.dispose();
    });
  });

  group('BriefingScreen Integration', () {
    testWidgets('BriefingScreen displays Export button, Weekly Report button & Aaj Ki Meetings',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 960));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(body: BriefingScreen()),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Weekly Report'), findsOneWidget);
      expect(find.text('Export'), findsOneWidget);
      expect(find.text('Aaj Ki Meetings'), findsOneWidget);
    });
  });
}

class _FakeCalendarController extends CalendarMeetingsController {
  _FakeCalendarController(CalendarMeetingsState initial)
      : super(
          tasks: const [],
          agenda: const [],
          reminders: const [],
          autoLoad: false,
        ) {
    state = initial;
  }

  @override
  Future<void> loadTodaysMeetings({bool requestPermission = false}) async {}
}

class _FakeWeeklyReportController extends WeeklyReportController {
  _FakeWeeklyReportController(WeeklyReportState initial)
      : super(
          ref: _DummyRef(),
          briefingState: const BriefingState(),
          period: initial.selectedPeriod,
          meetingsCount: 0,
        ) {
    state = initial;
  }

  @override
  Future<void> refreshReport() async {}
}

class _DummyRef implements Ref<Object?> {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingSpeechEngine implements BriefingSpeechEngine {
  final List<String> spokenScripts = [];
  double lastRate = 1.0;
  bool _speaking = false;

  @override
  bool get isSpeaking => _speaking;

  @override
  bool get isWebSpeechAvailable => false;

  @override
  Future<bool> speak(
    String text, {
    double rate = 1.0,
    VoidCallback? onEnd,
  }) async {
    _speaking = true;
    spokenScripts.add(text);
    lastRate = rate;
    return true;
  }

  @override
  void stop() {
    _speaking = false;
  }
}

