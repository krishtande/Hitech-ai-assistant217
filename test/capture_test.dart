import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/features/capture/models/captured_item.dart';
import 'package:hitech/features/capture/services/capture_service.dart';
import 'package:hitech/features/capture/services/smart_widget_service.dart';
import 'package:hitech/features/settings/state/settings_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Module C - CapturedItem Model Tests', () {
    test('CapturedItem instantiates with correct fields and attribution', () {
      final item = CapturedItem(
        id: 'cap-101',
        text: 'Acquisition terms: \$50M valuation at 4x ARR',
        source: CaptureSource.clipboard,
        timestamp: DateTime(2026, 10, 21, 14, 30),
      );

      expect(item.id, 'cap-101');
      expect(item.source, CaptureSource.clipboard);
      expect(item.attributionHeader, contains('Clipboard'));
      expect(item.attributionHeader, contains('Oct 21, 2026'));
      expect(item.source.icon, '📋');
      expect(item.source.attributionTag, '[Captured via Clipboard]');
    });

    test('CapturedItem toAugmentedPrompt builds markdown with instruction', () {
      final item = CapturedItem(
        id: 'cap-102',
        text: 'Series B term sheet received.\nKey liquidation preference: 1.5x non-participating.',
        source: CaptureSource.shareSheet,
        timestamp: DateTime(2026, 10, 21, 15, 0),
      );

      final augmented = item.toAugmentedPrompt(
        instruction: 'Extract all liquidation preferences and valuation impacts.',
      );

      expect(augmented, contains('[Captured via Share Sheet]'));
      expect(augmented, contains('> Series B term sheet received.'));
      expect(augmented, contains('> Key liquidation preference: 1.5x non-participating.'));
      expect(augmented, contains('Extract all liquidation preferences and valuation impacts.'));
    });

    test('CapturedItem toAugmentedPrompt uses sensible default when instruction is null/empty', () {
      final item = CapturedItem(
        id: 'cap-103',
        text: 'Federal Reserve holds benchmark rate unchanged at 4.75%.',
        source: CaptureSource.quickAsk,
        timestamp: DateTime(2026, 10, 21, 16, 0),
      );

      final defaultPrompt = item.toAugmentedPrompt();
      expect(defaultPrompt, contains('Please analyze this captured information'));
      expect(defaultPrompt, contains('Federal Reserve holds benchmark rate'));
    });

    test('CapturedItem JSON serialization roundtrip preserves all fields', () {
      final original = CapturedItem(
        id: 'cap-roundtrip',
        text: 'Confidential strategic sync',
        source: CaptureSource.manual,
        timestamp: DateTime(2026, 10, 21, 18, 45),
        url: 'https://internal.hitech.systems/memo/42',
        metadata: const {'priority': 'high', 'category': 'm&a'},
        tags: const ['m&a', 'confidential'],
      );

      final json = original.toJson();
      final restored = CapturedItem.fromJson(json);

      expect(restored.id, original.id);
      expect(restored.text, original.text);
      expect(restored.source, CaptureSource.manual);
      expect(restored.url, 'https://internal.hitech.systems/memo/42');
      expect(restored.metadata['priority'], 'high');
      expect(restored.tags, contains('m&a'));
    });
  });

  group('Module C - CaptureService Storage & Ingestion Tests', () {
    late CaptureService captureService;

    setUp(() {
      captureService = CaptureService();
    });

    test('createManualCapture stores item and retrieves in recent captures', () async {
      final item = await captureService.createManualCapture(
        'Executive board agenda for November',
        tags: ['board', 'planning'],
      );

      expect(item.text, 'Executive board agenda for November');
      expect(item.source, CaptureSource.manual);
      expect(item.tags, contains('board'));

      final recents = await captureService.getRecentCaptures();
      expect(recents.isNotEmpty, isTrue);
      expect(recents.first.text, 'Executive board agenda for November');
    });

    test('createFromShareSheet correctly captures URL and metadata', () async {
      final item = await captureService.createFromShareSheet(
        text: 'Market volatility spikes to 6-month high',
        url: 'https://ft.com/markets/volatility',
        metadata: {'platform': 'ios'},
      );

      expect(item.source, CaptureSource.shareSheet);
      expect(item.url, 'https://ft.com/markets/volatility');
      expect(item.metadata['platform'], 'ios');

      final recents = await captureService.getRecentCaptures();
      expect(recents.any((i) => i.id == item.id), isTrue);
    });

    test('createFromQuickAsk attributes source correctly', () async {
      final item = await captureService.createFromQuickAsk('What is our gross margin trend?');
      expect(item.source, CaptureSource.quickAsk);
      expect(item.text, 'What is our gross margin trend?');
    });

    test('saveCapturedItem deduplicates identical text and source', () async {
      await captureService.createManualCapture('Duplicate test entry');
      await captureService.createManualCapture('Duplicate test entry');

      final recents = await captureService.getRecentCaptures();
      final matching = recents.where((i) => i.text == 'Duplicate test entry').toList();
      expect(matching.length, 1);
    });

    test('getRecentCaptures caps history at 50 items', () async {
      for (int i = 0; i < 55; i++) {
        await captureService.createManualCapture('Scratchpad note #$i');
      }

      final recents = await captureService.getRecentCaptures();
      expect(recents.length, lessThanOrEqualTo(50));
      expect(recents.first.text, 'Scratchpad note #54');
    });
  });

  group('Module C - SmartWidgetService & Payload Tests', () {
    late SmartWidgetService widgetService;

    setUp(() {
      widgetService = SmartWidgetService();
    });

    test('SmartWidgetPayload initializes with resilient defaults', () {
      final payload = SmartWidgetPayload.fromJson({});
      expect(payload.topTask, isNotEmpty);
      expect(payload.briefingHeadline, isNotEmpty);
      expect(payload.isVaultLocked, isTrue);
      expect(payload.deepLinks['quick_ask'], 'hitech://quick_ask');
      expect(payload.deepLinks['voice'], 'hitech://voice');
    });

    test('updateWidgetData writes to SharedPreferences and getWidgetData reads payload', () async {
      await widgetService.updateWidgetData(
        topTask: 'Finalize Singapore Sovereign Wealth Fund Agreement',
        briefingHeadline: 'APAC Markets rally +2.4%',
        isVaultLocked: false,
        activeSessionsCount: 7,
      );

      final payload = await widgetService.getWidgetData();
      expect(payload.topTask, 'Finalize Singapore Sovereign Wealth Fund Agreement');
      expect(payload.briefingHeadline, 'APAC Markets rally +2.4%');
      expect(payload.isVaultLocked, isFalse);
      expect(payload.activeSessionsCount, 7);
      expect(payload.lastUpdatedTime, isNotEmpty);

      // Verify native key writes
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('widget_top_task'), 'Finalize Singapore Sovereign Wealth Fund Agreement');
      expect(prefs.getBool('widget_vault_locked'), isFalse);
      expect(prefs.getInt('widget_active_sessions'), 7);
    });

    test('appGroupId returns group.com.hitech.executive', () {
      expect(widgetService.appGroupId, 'group.com.hitech.executive');
    });
  });

  group('Module C - Settings Feature Flag Tests', () {
    test('SettingsState defaults enableUniversalCapture to true', () {
      const state = SettingsState();
      expect(state.enableUniversalCapture, isTrue);
    });

    test('SettingsState copyWith modifies enableUniversalCapture', () {
      const state = SettingsState();
      final disabled = state.copyWith(enableUniversalCapture: false);
      expect(disabled.enableUniversalCapture, isFalse);

      final reEnabled = disabled.copyWith(enableUniversalCapture: true);
      expect(reEnabled.enableUniversalCapture, isTrue);
    });
  });
}
