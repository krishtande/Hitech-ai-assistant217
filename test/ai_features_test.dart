import 'dart:convert';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/core/ai/mock_ai_provider.dart';
import 'package:hitech/core/localization/app_localizations.dart';
import 'package:hitech/core/localization/language_service.dart';
import 'package:hitech/features/briefing/data/briefing_repository.dart';
import 'package:hitech/features/briefing/state/briefing_controller.dart';
import 'package:hitech/features/documents/presentation/documents_screen.dart';
import 'package:hitech/features/documents/state/document_controller.dart';
import 'package:hitech/features/documents/state/document_library_controller.dart';
import 'package:hitech/features/reminders/models/smart_reminder.dart';
import 'package:hitech/features/reminders/presentation/widgets/reminder_confirm_card.dart';
import 'package:hitech/features/reminders/services/reminder_parser_service.dart';
import 'package:hitech/features/reminders/state/reminder_controller.dart';
import 'package:hitech/features/voice/services/voice_command_router.dart';
import 'package:hitech/features/voice/services/voice_service.dart';
import 'package:hitech/models/chat_message.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Feature 1: Document Library & Grounded Q&A', () {
    test('DocumentLibraryController uploads bytes, creates notes, selects, and deletes', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final ctrl = container.read(documentLibraryProvider.notifier);

      // 1. Upload TXT bytes
      final doc = await ctrl.uploadBytes(
        name: 'Treasury_Policy.txt',
        bytes: Uint8List.fromList(utf8.encode(
          '# Capital Limits\nSection 1: Minimum reserve liquidity must stay above \$12M.\n\n'
          '# Compliance Signoff\nSection 2: Two directors must approve disbursements.',
        )),
      );

      expect(doc, isNotNull);
      expect(container.read(documentLibraryProvider).documents.length, 1);
      expect(doc!.chunks.isNotEmpty, isTrue);

      // 2. Create text note
      final note = await ctrl.createTextNote(
        title: 'Board Notes',
        content: 'Q4 revenue target is Rs 85 Crore with 24% EBITDA margin.',
      );
      expect(note, isNotNull);
      expect(container.read(documentLibraryProvider).documents.length, 2);

      // 3. Select note for chat
      ctrl.selectDocumentForChat(note!.id);
      expect(container.read(activeAttachedDocumentProvider)?.id, equals(note.id));

      // 4. Delete note also clears active attachment
      await ctrl.deleteDocument(note.id);
      expect(container.read(documentLibraryProvider).documents.length, 1);
      expect(container.read(activeAttachedDocumentProvider), isNull);
    });

    test('DocumentLibraryController sets user-friendly error for empty or invalid files', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final ctrl = container.read(documentLibraryProvider.notifier);
      final emptyRes = await ctrl.uploadBytes(
        name: 'empty.txt',
        bytes: Uint8List(0),
      );
      expect(emptyRes, isNull);
      expect(container.read(documentLibraryProvider).errorMessage, isNotNull);
    });

    test('MockAiProvider answers strictly from uploaded document with Source citations', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final ctrl = container.read(documentLibraryProvider.notifier);
      final doc = await ctrl.uploadBytes(
        name: 'Vendor_Contract.txt',
        bytes: Uint8List.fromList(utf8.encode(
          'Page 1: Vendor warranty coverage extends for 36 months on hardware servers.',
        )),
      );
      expect(doc, isNotNull);

      final prompt = ctrl.buildGroundedPrompt(
        doc: doc!,
        userPrompt: 'How many months is warranty coverage?',
      );
      final mockAi = MockAiProvider();
      final reply = (await mockAi.streamReply([
        ChatMessage(
          id: 'q1',
          role: MessageRole.user,
          text: prompt,
          createdAt: DateTime.now(),
          status: MessageStatus.done,
        ),
      ]).toList()).join();

      expect(reply, contains('36 months'));
      expect(reply, contains('Source: Page 1'));

      // Unanswerable query test
      final badPrompt = ctrl.buildGroundedPrompt(
        doc: doc,
        userPrompt: 'What is the CEO favorite cricket team?',
      );
      final badReply = (await mockAi.streamReply([
        ChatMessage(
          id: 'q2',
          role: MessageRole.user,
          text: badPrompt,
          createdAt: DateTime.now(),
          status: MessageStatus.done,
        ),
      ]).toList()).join();

      expect(badReply, contains('The attached document does not contain this information.'));
    });

    testWidgets('DocumentsScreen displays empty state and allows creating text note', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(body: DocumentsScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Documents Library'), findsOneWidget);
      expect(find.textContaining('No documents saved yet'), findsOneWidget);

      await tester.tap(find.text('Create Text Note'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('create_note_title_field')), 'Office Guidelines');
      await tester.enterText(find.byKey(const Key('create_note_content_field')), 'Work hours start at 9:30 AM.');
      await tester.tap(find.text('Save Note'));
      await tester.pumpAndSettle();

      expect(find.text('Office Guidelines.txt'), findsOneWidget);
      expect(find.text('Ask in Chat'), findsOneWidget);
    });
  });

  group('Feature 2: Voice Mode & Command Router', () {
    test('VoiceCommandRouter routes Hindi/Hinglish/English briefing, pending tasks, and reminders', () {
      final controller = BriefingController(BriefingRepository());
      final fixedNow = DateTime(2026, 11, 26, 10, 0);

      // 1. aaj ka briefing sunao
      final briefCmd = VoiceCommandRouter.route(
        transcript: 'aaj ka briefing sunao',
        briefingState: controller.state,
        now: fixedNow,
      );
      expect(briefCmd.type, VoiceCommandType.readBriefing);
      expect(briefCmd.speechText, contains('pending tasks'));

      // 2. pending tasks batao
      final taskCmd = VoiceCommandRouter.route(
        transcript: 'pending tasks batao',
        briefingState: controller.state,
        now: fixedNow,
      );
      expect(taskCmd.type, VoiceCommandType.listPendingTasks);
      expect(taskCmd.speechText, contains('Review morning market snapshot'));

      // 3. kal 5 baje meeting yaad dilana -> smart reminder draft
      final remCmd = VoiceCommandRouter.route(
        transcript: 'kal 5 baje meeting yaad dilana',
        briefingState: controller.state,
        now: fixedNow,
      );
      expect(remCmd.type, VoiceCommandType.createTaskOrReminder);
      expect(remCmd.reminderDraft, isNotNull);
      expect(remCmd.reminderDraft!.title.toLowerCase(), contains('meeting'));
      expect(remCmd.reminderDraft!.scheduledAt, DateTime(2026, 11, 27, 17, 0));
    });

    test('VoiceService handles unsupported STT platform gracefully with clear message', () async {
      final voice = VoiceService(languageSettingCode: 'hi');
      expect(voice.state.activeLocale, 'hi-IN');

      final available = await voice.checkAvailability();
      expect(available, isFalse);
      expect(voice.state.isSpeechSupported, isFalse);
      expect(voice.state.unsupportedMessage, isNotNull);
      expect(voice.state.unsupportedMessage!.toLowerCase(), contains('speech recognition'));
      voice.dispose();
    });
  });

  group('Feature 3: Hindi / Hinglish Support & Localization', () {
    test('LanguageService accurately detects Hindi Devanagari, Hinglish, and English', () {
      expect(LanguageService.detectLanguage('कल 5 बजे मीटिंग याद दिलाना'), DetectedLanguage.hindi);
      expect(LanguageService.detectLanguage('kal 5 baje meeting yaad dilana'), DetectedLanguage.hinglish);
      expect(LanguageService.detectLanguage('Summarize the quarterly budget report'), DetectedLanguage.english);
    });

    test('LanguageService resolves speech locales and app locales cleanly', () {
      expect(LanguageService.resolveSpeechLocale(settingCode: 'hi'), 'hi-IN');
      expect(LanguageService.resolveSpeechLocale(settingCode: 'hinglish'), 'en-IN');
      expect(LanguageService.resolveSpeechLocale(settingCode: 'en'), 'en-US');
      expect(LanguageService.resolveAppLocaleCode('hi'), 'hi');
      expect(LanguageService.resolveAppLocaleCode('auto'), 'en');
    });

    test('AppLocalizations returns Hindi Devanagari strings for hi mode', () {
      const loc = AppLocalizations(Locale('hi'), settingCode: 'hi');
      expect(loc.tr('docs_title'), equals('दस्तावेज़ लाइब्रेरी'));
      expect(loc.tr('reminder_confirm_title'), equals('स्मार्ट रिमाइंडर कन्फर्म करें'));
      expect(loc.tr('nav_documents'), equals('दस्तावेज़'));
      expect(loc.tr('briefing_pending_tasks'), equals('पेंडिंग टास्क'));
    });

    test('DocumentLibraryController rejects invalid/corrupt DOCX and extracts prompt metadata cleanly',
        () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final ctrl = container.read(documentLibraryProvider.notifier);
      final corruptDocx = await ctrl.uploadBytes(
        name: 'corrupt.docx',
        bytes: Uint8List.fromList([1, 2, 3, 4, 5]),
      );
      expect(corruptDocx, isNull);
      expect(container.read(documentLibraryProvider).errorMessage, isNotNull);
      expect(container.read(documentLibraryProvider).documents, isEmpty);

      final doc = await ctrl.uploadBytes(
        name: 'Policy.txt',
        bytes: Uint8List.fromList(utf8.encode('Page 1: Reserve minimum is \$5M.')),
      );
      final prompt = ctrl.buildGroundedPrompt(doc: doc!, userPrompt: 'What is reserve minimum?');
      expect(DocumentLibraryController.isGroundedPrompt(prompt), isTrue);
      expect(DocumentLibraryController.extractDocumentNameFromPrompt(prompt), equals('Policy.txt'));
      expect(DocumentLibraryController.extractUserQueryFromPrompt(prompt),
          equals('What is reserve minimum?'));
    });
  });

  group('Feature 4: Smart Reminders NLP Parser & Confirm Card + Task Sync', () {
    test('ReminderParserService parses Hindi, Hinglish, and English date/time expressions', () {
      final now = DateTime(2026, 11, 26, 11, 0); // Thursday

      final kal5 = ReminderParserService.parse('kal 5 baje meeting yaad dilana', now: now);
      expect(kal5, isNotNull);
      expect(kal5!.scheduledAt, DateTime(2026, 11, 27, 17, 0));
      expect(kal5.title.toLowerCase(), contains('meeting'));

      final hindiKal5 = ReminderParserService.parse('कल 5 बजे मीटिंग याद दिलाना', now: now);
      expect(hindiKal5, isNotNull);
      expect(hindiKal5!.scheduledAt, DateTime(2026, 11, 27, 17, 0));
      expect(hindiKal5.title, contains('मीटिंग'));

      final hindiNextMonday =
          ReminderParserService.parse('अगले सोमवार सुबह 9 बजे ऑडिट याद दिलाना', now: now);
      expect(hindiNextMonday, isNotNull);
      expect(hindiNextMonday!.scheduledAt, DateTime(2026, 11, 30, 9, 0));

      final aajShaam6 = ReminderParserService.parse('aaj shaam 6 baje client call yaad dilana', now: now);
      expect(aajShaam6, isNotNull);
      expect(aajShaam6!.scheduledAt, DateTime(2026, 11, 26, 18, 0));
      expect(aajShaam6.title.toLowerCase(), contains('client call'));

      final parsoSubah = ReminderParserService.parse('parso subah 8:30 baje gym jaana yaad dilana', now: now);
      expect(parsoSubah, isNotNull);
      expect(parsoSubah!.scheduledAt, DateTime(2026, 11, 28, 8, 30));

      final nextMonday = ReminderParserService.parse('remind me next Monday at 10 AM board audit', now: now);
      expect(nextMonday, isNotNull);
      expect(nextMonday!.scheduledAt, DateTime(2026, 11, 30, 10, 0));
      expect(nextMonday.title.toLowerCase(), contains('board audit'));
    });

    testWidgets('ReminderConfirmCard lets user edit title before confirming task into BriefingController',
        (tester) async {
      final container = ProviderContainer();

      final draft = SmartReminderDraft(
        id: 'rem-test-1',
        title: 'Meeting',
        scheduledAt: DateTime(2026, 11, 27, 17, 0),
        originalText: 'kal 5 baje meeting yaad dilana',
        detectedLanguage: DetectedLanguage.hinglish,
      );

      final initialTasks = container.read(briefingControllerProvider).tasks.length;

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: ReminderConfirmCard(
                draft: draft,
                onCancel: () {},
                onConfirm: (confirmed) async {
                  await container
                      .read(scheduledRemindersProvider.notifier)
                      .confirmAndSaveReminder(confirmed);
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify confirm card shows parsed title, date, time before creation
      expect(find.text('Meeting'), findsOneWidget);
      expect(find.text('5:00 PM'), findsOneWidget);

      // Edit title before confirming
      await tester.tap(find.byKey(const Key('reminder_edit_button')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('reminder_title_field')), 'Investor Pitch Meeting');
      await tester.tap(find.byKey(const Key('reminder_confirm_button')));
      await tester.pumpAndSettle();

      // Task now appears in Briefing / Pending Tasks list
      final updatedTasks = container.read(briefingControllerProvider).tasks;
      expect(updatedTasks.length, initialTasks + 1);
      expect(updatedTasks.first.title, equals('Investor Pitch Meeting'));
      expect(updatedTasks.first.dueTime, contains('5:00 PM'));

      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      container.dispose();
    });
  });
}

