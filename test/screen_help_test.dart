import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/features/screen_help/models/redaction_rect.dart';
import 'package:hitech/features/screen_help/models/screen_capture_payload.dart';
import 'package:hitech/features/screen_help/services/screen_capture_service.dart';
import 'package:hitech/features/screen_help/services/screen_vision_service.dart';
import 'package:hitech/features/settings/state/settings_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Module D: RedactionRect Unit Tests', () {
    test('Calculates normalized coordinates from pixel Rect', () {
      const imageSize = Size(1920, 1080);
      const pixelRect = Rect.fromLTWH(192, 108, 384, 216);

      final redaction = RedactionRect.fromPixelRect(
        id: 'red-1',
        pixelRect: pixelRect,
        imageSize: imageSize,
        label: 'API_KEY',
      );

      expect(redaction.id, 'red-1');
      expect(redaction.left, closeTo(0.1, 0.001));
      expect(redaction.top, closeTo(0.1, 0.001));
      expect(redaction.width, closeTo(0.2, 0.001));
      expect(redaction.height, closeTo(0.2, 0.001));
      expect(redaction.label, 'API_KEY');
      expect(redaction.isBlur, isFalse);
    });

    test('Converts normalized coordinates back to pixel Rect', () {
      const imageSize = Size(1000, 500);
      const redaction = RedactionRect(
        id: 'red-2',
        left: 0.25,
        top: 0.5,
        width: 0.5,
        height: 0.25,
        label: 'PASSWORD',
      );

      final pixelRect = redaction.toPixelRect(imageSize);
      expect(pixelRect.left, 250.0);
      expect(pixelRect.top, 250.0);
      expect(pixelRect.width, 500.0);
      expect(pixelRect.height, 125.0);
    });

    test('Serializes to and from JSON', () {
      const original = RedactionRect(
        id: 'red-3',
        left: 0.12,
        top: 0.34,
        width: 0.56,
        height: 0.78,
        label: 'CONFIDENTIAL',
        isBlur: true,
      );

      final json = original.toJson();
      final roundtrip = RedactionRect.fromJson(json);

      expect(roundtrip.id, original.id);
      expect(roundtrip.left, original.left);
      expect(roundtrip.top, original.top);
      expect(roundtrip.width, original.width);
      expect(roundtrip.height, original.height);
      expect(roundtrip.label, original.label);
      expect(roundtrip.isBlur, original.isBlur);
    });

    test('copyWith produces updated instances without modifying original', () {
      const red = RedactionRect(
        id: 'red-4',
        left: 0.1,
        top: 0.1,
        width: 0.2,
        height: 0.2,
      );

      final updated = red.copyWith(label: 'ACCOUNT_NUM', isBlur: true);
      expect(updated.label, 'ACCOUNT_NUM');
      expect(updated.isBlur, isTrue);
      expect(updated.left, 0.1);
      expect(red.label, 'REDACTED');
    });
  });

  group('Module D: ScreenCapturePayload Tests', () {
    test('Default payload is not cropped and has no redactions', () {
      final payload = ScreenCapturePayload(
        id: 'cap-1',
        rawImageBytes: Uint8List.fromList([1, 2, 3]),
        width: 1920,
        height: 1080,
        timestamp: DateTime(2026, 10, 23, 10, 0),
      );

      expect(payload.isCropped, isFalse);
      expect(payload.hasRedactions, isFalse);
    });

    test('Detects custom crop bounding region', () {
      final payload = ScreenCapturePayload(
        id: 'cap-2',
        rawImageBytes: Uint8List.fromList([1, 2, 3]),
        width: 1920,
        height: 1080,
        normalizedCrop: const Rect.fromLTWH(0.1, 0.1, 0.8, 0.8),
        timestamp: DateTime(2026, 10, 23, 10, 0),
      );

      expect(payload.isCropped, isTrue);
    });

    test('Formats augmented prompt with redaction and crop metadata headers', () {
      final payload = ScreenCapturePayload(
        id: 'cap-3',
        rawImageBytes: Uint8List.fromList([1, 2, 3]),
        width: 1920,
        height: 1080,
        normalizedCrop: const Rect.fromLTWH(0.2, 0.2, 0.6, 0.6),
        redactions: const [
          RedactionRect(id: 'r1', left: 0.1, top: 0.1, width: 0.2, height: 0.1, label: 'KEY'),
          RedactionRect(id: 'r2', left: 0.4, top: 0.4, width: 0.2, height: 0.1, label: 'BANK'),
        ],
        timestamp: DateTime(2026, 10, 23, 15, 30),
        userInstruction: 'Identify any performance bottlenecks visible on screen.',
      );

      expect(payload.hasRedactions, isTrue);
      expect(payload.isCropped, isTrue);

      final prompt = payload.toAugmentedPrompt();
      expect(prompt, contains('[Desktop Screen Capture · Oct 23, 2026 · 3:30 PM]'));
      expect(prompt, contains('[🔒 2 Sensitive Region(s) Redacted On-Device]'));
      expect(prompt, contains('[✂️ Region Cropped by User]'));
      expect(prompt, contains('Identify any performance bottlenecks visible on screen.'));
      expect(prompt, contains('Bottom-Line-Up-Front (BLUF)'));
      expect(prompt, contains('Do not speculate on redacted areas marked with [REDACTED]'));
    });
  });

  group('Module D: ScreenVisionService & Security Safeguards', () {
    test('Strictly rejects screen capture inside Private Vault to preserve sovereign security', () async {
      final service = ScreenVisionService();

      expect(
        () => service.captureAndValidate(
          isEnabled: true,
          isVaultActive: true,
        ),
        throwsA(isA<ScreenHelpSecurityException>().having(
          (e) => e.message,
          'message',
          contains('Private Vault Active'),
        )),
      );
    });

    test('Rejects screen capture when developer toggle is disabled in Settings', () async {
      final service = ScreenVisionService();

      expect(
        () => service.captureAndValidate(
          isEnabled: false,
          isVaultActive: false,
        ),
        throwsA(isA<ScreenHelpSecurityException>().having(
          (e) => e.message,
          'message',
          contains('Screen-Aware Help is disabled'),
        )),
      );
    });

    test('Permits capture and returns valid mock payload when enabled and Vault inactive', () async {
      final service = ScreenVisionService();

      final payload = await service.captureAndValidate(
        isEnabled: true,
        isVaultActive: false,
        forceMock: true,
      );

      expect(payload.id, isNotEmpty);
      expect(payload.rawImageBytes, isNotEmpty);
      expect(payload.width, 1280);
      expect(payload.height, 720);
      expect(payload.metadata['is_mock'], isTrue);
    });

    test('Validates standard executive vision presets', () {
      expect(ScreenVisionPreset.executiveBluf.title, 'Executive BLUF Summary');
      expect(ScreenVisionPreset.executiveBluf.instruction, contains('Bottom-Line-Up-Front'));

      expect(ScreenVisionPreset.uiUxAudit.title, 'UI/UX & Visual Bug Audit');
      expect(ScreenVisionPreset.uiUxAudit.instruction, contains('visual UI/UX audit'));

      expect(ScreenVisionPreset.ocrTableExtract.title, 'Extract Data & Tabular Metrics');
      expect(ScreenVisionPreset.ocrTableExtract.instruction, contains('tabular data'));

      expect(ScreenVisionPreset.codeTerminalReview.title, 'Code & Terminal Review');
      expect(ScreenVisionPreset.codeTerminalReview.instruction, contains('terminal outputs'));
    });
  });

  group('Module D: ScreenCaptureService Rasterization Tests', () {
    test('generateSyntheticExecutiveDesktop produces valid non-empty PNG bytes', () async {
      final service = ScreenCaptureService();
      final bytes = await service.generateSyntheticExecutiveDesktop();

      expect(bytes, isNotEmpty);
      // Valid PNG header starts with 0x89, 'P', 'N', 'G' (0x89, 0x50, 0x4E, 0x47)
      expect(bytes.length, greaterThan(100));
      expect(bytes[0], 0x89);
      expect(bytes[1], 0x50);
      expect(bytes[2], 0x4E);
      expect(bytes[3], 0x47);
    });

    test('applyCropAndRedactions outputs cropped image with blackout masks applied', () async {
      final service = ScreenCaptureService();
      final rawBytes = await service.generateSyntheticExecutiveDesktop();

      const crop = Rect.fromLTWH(0.1, 0.1, 0.5, 0.5);
      const redactions = [
        RedactionRect(id: 'r1', left: 0.15, top: 0.15, width: 0.2, height: 0.1, label: 'API_KEY'),
      ];

      final processedBytes = await service.applyCropAndRedactions(
        rawBytes: rawBytes,
        normalizedCrop: crop,
        redactions: redactions,
        sourceSize: const Size(1280, 720),
      );

      expect(processedBytes, isNotEmpty);
      expect(processedBytes[0], 0x89);
      expect(processedBytes[1], 0x50);
      expect(processedBytes[2], 0x4E);
      expect(processedBytes[3], 0x47);
    });
  });

  group('Module D: Settings Feature Flag Tests', () {
    test('SettingsState defaults enableScreenAwareHelp to false', () {
      const state = SettingsState();
      expect(state.enableScreenAwareHelp, isFalse);
    });

    test('SettingsState copyWith modifies enableScreenAwareHelp correctly', () {
      const state = SettingsState();
      final enabled = state.copyWith(enableScreenAwareHelp: true);
      expect(enabled.enableScreenAwareHelp, isTrue);

      final disabled = enabled.copyWith(enableScreenAwareHelp: false);
      expect(disabled.enableScreenAwareHelp, isFalse);
    });
  });
}
