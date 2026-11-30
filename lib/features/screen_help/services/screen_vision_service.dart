import 'package:material_ui/material_ui.dart';
import 'package:hitech/features/screen_help/models/screen_capture_payload.dart';
import 'package:hitech/features/screen_help/services/screen_capture_service.dart';

/// Exception thrown when screen capture violates security or feature settings
class ScreenHelpSecurityException implements Exception {
  final String message;
  const ScreenHelpSecurityException(this.message);

  @override
  String toString() => 'ScreenHelpSecurityException: $message';
}

/// Vision analysis intent presets for executive review
enum ScreenVisionPreset {
  executiveBluf(
    'Executive BLUF Summary',
    'Synthesize this screen into an executive Bottom-Line-Up-Front (BLUF) briefing highlighting key metrics, statuses, and critical takeaways.',
  ),
  uiUxAudit(
    'UI/UX & Visual Bug Audit',
    'Perform a rigorous visual UI/UX audit of this interface. Identify layout glitches, contrast issues, alignment errors, and design recommendations.',
  ),
  ocrTableExtract(
    'Extract Data & Tabular Metrics',
    'Extract all visible text, numbers, metrics, and tabular data from this screen into a clean, structured Markdown table.',
  ),
  codeTerminalReview(
    'Code & Terminal Review',
    'Analyze visible code, logs, stack traces, or terminal outputs. Identify potential bugs, security vulnerabilities, and recommended fixes.',
  );

  final String title;
  final String instruction;
  const ScreenVisionPreset(this.title, this.instruction);
}

/// Central coordinator for Screen-Aware Help vision pipeline
class ScreenVisionService {
  final ScreenCaptureService _captureService;

  ScreenVisionService({ScreenCaptureService? captureService})
      : _captureService = captureService ?? ScreenCaptureService();

  /// Initiates one-shot screen capture after verifying security gates
  Future<ScreenCapturePayload> captureAndValidate({
    required bool isEnabled,
    required bool isVaultActive,
    bool forceMock = false,
  }) async {
    // 1. Vault Guard: Strictly disallow screen capture when inside Private Vault
    if (isVaultActive) {
      throw const ScreenHelpSecurityException(
        'Private Vault Active: Screen capture is strictly prohibited inside encrypted sessions to guarantee zero-knowledge sovereign security.',
      );
    }

    // 2. Feature Guard: Must be explicitly enabled in Settings
    if (!isEnabled) {
      throw const ScreenHelpSecurityException(
        'Screen-Aware Help is disabled. Please enable it in Settings > Developer Preferences before triggering screen analysis.',
      );
    }

    // 3. Perform strictly one-shot capture
    return await _captureService.captureOneShot(forceMock: forceMock);
  }

  /// Finalizes the capture payload by applying user's crop and redaction masks
  Future<ScreenCapturePayload> finalizePayload({
    required ScreenCapturePayload payload,
  }) async {
    final processedBytes = await _captureService.applyCropAndRedactions(
      rawBytes: payload.rawImageBytes,
      normalizedCrop: payload.normalizedCrop,
      redactions: payload.redactions,
      sourceSize: Size(payload.width.toDouble(), payload.height.toDouble()),
    );

    return payload.copyWith(processedImageBytes: processedBytes);
  }
}
