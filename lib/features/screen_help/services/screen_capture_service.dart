import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';
import 'package:hitech/features/screen_help/models/redaction_rect.dart';
import 'package:hitech/features/screen_help/models/screen_capture_payload.dart';

/// One-Shot Desktop Screen Capture Engine.
///
/// Guarantees:
/// - Strictly ONE-SHOT: zero continuous background monitoring, zero periodic polling.
/// - Mandatory user confirmation before sending anywhere.
/// - Native Windows, macOS, and Linux screen grab support with graceful synthetic fallback.
/// - Hardware-accelerated on-device cropping & redaction rasterization.
class ScreenCaptureService {
  static const _uuid = Uuid();

  /// Captures a single desktop frame.
  /// If [forceMock] is true or on platforms without native access (or headless tests),
  /// generates a high-fidelity synthetic executive workspace frame.
  Future<ScreenCapturePayload> captureOneShot({bool forceMock = false}) async {
    final startTime = DateTime.now();
    final captureId = _uuid.v4();

    if (forceMock || kIsWeb) {
      final mockBytes = await generateSyntheticExecutiveDesktop();
      return ScreenCapturePayload(
        id: captureId,
        rawImageBytes: mockBytes,
        width: 1280,
        height: 720,
        timestamp: startTime,
        metadata: {
          'platform': 'synthetic_mock',
          'is_mock': true,
          'duration_ms': DateTime.now().difference(startTime).inMilliseconds,
        },
      );
    }

    try {
      if (Platform.isWindows) {
        final winBytes = await _captureWindows();
        if (winBytes != null && winBytes.isNotEmpty) {
          final decoded = await _decodeSize(winBytes);
          return ScreenCapturePayload(
            id: captureId,
            rawImageBytes: winBytes,
            width: decoded.width.toInt(),
            height: decoded.height.toInt(),
            timestamp: startTime,
            metadata: {
              'platform': 'windows_native',
              'is_mock': false,
              'duration_ms': DateTime.now().difference(startTime).inMilliseconds,
            },
          );
        }
      } else if (Platform.isMacOS) {
        final macBytes = await _captureMac();
        if (macBytes != null && macBytes.isNotEmpty) {
          final decoded = await _decodeSize(macBytes);
          return ScreenCapturePayload(
            id: captureId,
            rawImageBytes: macBytes,
            width: decoded.width.toInt(),
            height: decoded.height.toInt(),
            timestamp: startTime,
            metadata: {
              'platform': 'macos_native',
              'is_mock': false,
              'duration_ms': DateTime.now().difference(startTime).inMilliseconds,
            },
          );
        }
      } else if (Platform.isLinux) {
        final linuxBytes = await _captureLinux();
        if (linuxBytes != null && linuxBytes.isNotEmpty) {
          final decoded = await _decodeSize(linuxBytes);
          return ScreenCapturePayload(
            id: captureId,
            rawImageBytes: linuxBytes,
            width: decoded.width.toInt(),
            height: decoded.height.toInt(),
            timestamp: startTime,
            metadata: {
              'platform': 'linux_native',
              'is_mock': false,
              'duration_ms': DateTime.now().difference(startTime).inMilliseconds,
            },
          );
        }
      }
    } catch (e) {
      debugPrint('[ScreenCaptureService] Native capture failed, falling back to synthetic: $e');
    }

    // Fallback if native capture unavailable or permissions not granted
    final fallbackBytes = await generateSyntheticExecutiveDesktop();
    return ScreenCapturePayload(
      id: captureId,
      rawImageBytes: fallbackBytes,
      width: 1280,
      height: 720,
      timestamp: startTime,
      metadata: {
        'platform': 'synthetic_fallback',
        'is_mock': true,
        'duration_ms': DateTime.now().difference(startTime).inMilliseconds,
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Native Platform Implementations
  // ---------------------------------------------------------------------------

  Future<Uint8List?> _captureWindows() async {
    final tempDir = Directory.systemTemp;
    final tempFile = File('${tempDir.path}\\hitech_screen_${_uuid.v4()}.png');

    const script = '''
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
\$bounds = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
\$bmp = New-Object System.Drawing.Bitmap(\$bounds.Width, \$bounds.Height)
\$g = [System.Drawing.Graphics]::FromImage(\$bmp)
\$g.CopyFromScreen(\$bounds.Location, [System.Drawing.Point]::Empty, \$bounds.Size)
\$bmp.Save(\$args[0], [System.Drawing.Imaging.ImageFormat]::Png)
\$g.Dispose()
\$bmp.Dispose()
''';

    try {
      final result = await Process.run(
        'powershell',
        ['-NoProfile', '-Command', script, tempFile.path],
      ).timeout(const Duration(seconds: 4));

      if (result.exitCode == 0 && await tempFile.exists()) {
        final bytes = await tempFile.readAsBytes();
        return bytes;
      }
    } finally {
      if (await tempFile.exists()) {
        try {
          await tempFile.delete();
        } catch (_) {}
      }
    }
    return null;
  }

  Future<Uint8List?> _captureMac() async {
    final tempDir = Directory.systemTemp;
    final tempFile = File('${tempDir.path}/hitech_screen_${_uuid.v4()}.png');

    try {
      final result = await Process.run(
        '/usr/sbin/screencapture',
        ['-x', tempFile.path],
      ).timeout(const Duration(seconds: 4));

      if (result.exitCode == 0 && await tempFile.exists()) {
        final bytes = await tempFile.readAsBytes();
        return bytes;
      }
    } finally {
      if (await tempFile.exists()) {
        try {
          await tempFile.delete();
        } catch (_) {}
      }
    }
    return null;
  }

  Future<Uint8List?> _captureLinux() async {
    final tempDir = Directory.systemTemp;
    final tempFile = File('${tempDir.path}/hitech_screen_${_uuid.v4()}.png');

    try {
      // Try grim first (Wayland standard)
      var result = await Process.run('grim', [tempFile.path]).catchError((_) => ProcessResult(0, 1, '', ''));
      if (result.exitCode != 0) {
        // Fallback to scrot (X11)
        result = await Process.run('scrot', [tempFile.path]).catchError((_) => ProcessResult(0, 1, '', ''));
      }

      if (result.exitCode == 0 && await tempFile.exists()) {
        final bytes = await tempFile.readAsBytes();
        return bytes;
      }
    } finally {
      if (await tempFile.exists()) {
        try {
          await tempFile.delete();
        } catch (_) {}
      }
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Redaction & Crop Rasterization Engine
  // ---------------------------------------------------------------------------

  /// Renders cropped and redacted image to final PNG bytes
  Future<Uint8List> applyCropAndRedactions({
    required Uint8List rawBytes,
    required Rect normalizedCrop,
    required List<RedactionRect> redactions,
    required Size sourceSize,
  }) async {
    final codec = await ui.instantiateImageCodec(rawBytes);
    final frameInfo = await codec.getNextFrame();
    final img = frameInfo.image;

    final imgW = img.width.toDouble();
    final imgH = img.height.toDouble();

    // Calculate source rect in pixel coordinates
    final srcLeft = (normalizedCrop.left * imgW).clamp(0.0, imgW);
    final srcTop = (normalizedCrop.top * imgH).clamp(0.0, imgH);
    final srcWidth = (normalizedCrop.width * imgW).clamp(1.0, imgW - srcLeft);
    final srcHeight = (normalizedCrop.height * imgH).clamp(1.0, imgH - srcTop);
    final srcRect = Rect.fromLTWH(srcLeft, srcTop, srcWidth, srcHeight);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // 1. Draw cropped region of the image
    final dstRect = Rect.fromLTWH(0, 0, srcWidth, srcHeight);
    canvas.drawImageRect(img, srcRect, dstRect, Paint()..filterQuality = FilterQuality.high);

    // 2. Draw each redaction onto the canvas
    for (final red in redactions) {
      final redPixelRect = red.toPixelRect(Size(imgW, imgH));

      // Translate coordinates relative to the crop origin
      final localLeft = redPixelRect.left - srcLeft;
      final localTop = redPixelRect.top - srcTop;
      final localRect = Rect.fromLTWH(localLeft, localTop, redPixelRect.width, redPixelRect.height);

      // Only draw if intersects the visible cropped area
      if (!localRect.overlaps(dstRect)) continue;

      final clippedRect = localRect.intersect(dstRect);

      // Draw Noir blackout fill
      final fillPaint = Paint()
        ..color = const Color(0xFF0A0A0C)
        ..style = PaintingStyle.fill;
      canvas.drawRect(clippedRect, fillPaint);

      // Draw Champagne Gold border
      final borderPaint = Paint()
        ..color = const Color(0xFFD4AF37)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      canvas.drawRect(clippedRect, borderPaint);

      // Draw Redaction label
      final labelText = red.label.isNotEmpty ? red.label : '[REDACTED]';
      final textPainter = TextPainter(
        text: TextSpan(
          text: labelText,
          style: const TextStyle(
            color: Color(0xFFD4AF37),
            fontSize: 12.0,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      );
      textPainter.layout(maxWidth: clippedRect.width);

      if (clippedRect.width > 40 && clippedRect.height > 18) {
        final textOffset = Offset(
          clippedRect.left + (clippedRect.width - textPainter.width) / 2,
          clippedRect.top + (clippedRect.height - textPainter.height) / 2,
        );
        textPainter.paint(canvas, textOffset);
      }
    }

    final picture = recorder.endRecording();
    final outImg = await picture.toImage(srcWidth.toInt().clamp(1, 4096), srcHeight.toInt().clamp(1, 4096));
    final byteData = await outImg.toByteData(format: ui.ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  }

  // ---------------------------------------------------------------------------
  // Synthetic Executive Desktop Generator
  // ---------------------------------------------------------------------------

  /// Generates a photorealistic synthetic luxury desktop frame for tests & headless platforms
  Future<Uint8List> generateSyntheticExecutiveDesktop() async {
    const width = 1280.0;
    const height = 720.0;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // Dark luxury workspace background
    final bgPaint = Paint()..color = const Color(0xFF0E0E12);
    canvas.drawRect(const Rect.fromLTWH(0, 0, width, height), bgPaint);

    // Desktop wallpaper gradient
    final wallPaint = Paint()
      ..shader = ui.Gradient.linear(
        const Offset(0, 0),
        const Offset(width, height),
        [const Color(0xFF14141A), const Color(0xFF0A0A0C)],
      );
    canvas.drawRect(const Rect.fromLTWH(0, 0, width, height), wallPaint);

    // Window frame
    const winRect = Rect.fromLTWH(80, 60, 1120, 600);
    final winRRect = RRect.fromRectAndRadius(winRect, const Radius.circular(12.0));
    canvas.drawRRect(winRRect, Paint()..color = const Color(0xFF1A1A24));
    canvas.drawRRect(winRRect, Paint()
      ..color = const Color(0xFFD4AF37).withValues(alpha: 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5);

    // Window Header
    const headerRect = Rect.fromLTWH(80, 60, 1120, 44);
    canvas.drawRRect(
      RRect.fromRectAndCorners(headerRect, topLeft: const Radius.circular(12), topRight: const Radius.circular(12)),
      Paint()..color = const Color(0xFF121218),
    );

    // Header buttons (Mac style)
    canvas.drawCircle(const Offset(105, 82), 6, Paint()..color = const Color(0xFFFF5F56));
    canvas.drawCircle(const Offset(125, 82), 6, Paint()..color = const Color(0xFFFFBD2E));
    canvas.drawCircle(const Offset(145, 82), 6, Paint()..color = const Color(0xFF27C93F));

    // Header title
    _paintText(canvas, 'HiTech Strategic Terminal — Alpha Portfolio & Ledger Analysis',
        const Offset(170, 74), const TextStyle(color: Color(0xFFE5E5E5), fontSize: 13, fontWeight: FontWeight.w600));

    // KPI Card 1
    _paintCard(canvas, const Rect.fromLTWH(110, 130, 320, 100), 'Net Liquidity (USD)', '\$42,850,000', '+14.2% QoQ', const Color(0xFF27C93F));
    // KPI Card 2
    _paintCard(canvas, const Rect.fromLTWH(460, 130, 320, 100), 'Client Account', 'Morgan Stanley #8921-39', 'Tier 1 Private', const Color(0xFFD4AF37));
    // KPI Card 3
    _paintCard(canvas, const Rect.fromLTWH(810, 130, 320, 100), 'Sovereign Core Status', 'Zero Leakage Enforced', 'AES-256 Active', const Color(0xFF64B5F6));

    // Sample data table with sensitive credentials to test redactions
    const tableRect = Rect.fromLTWH(110, 260, 1020, 360);
    canvas.drawRRect(RRect.fromRectAndRadius(tableRect, const Radius.circular(8)), Paint()..color = const Color(0xFF14141C));
    canvas.drawRRect(RRect.fromRectAndRadius(tableRect, const Radius.circular(8)), Paint()
      ..color = const Color(0xFF333344)
      ..style = PaintingStyle.stroke);

    _paintText(canvas, 'EXECUTIVE ACCESS KEYS & LEDGER CONFIGURATION', const Offset(130, 280),
        const TextStyle(color: Color(0xFFD4AF37), fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.5));

    _paintText(canvas, 'Master API Key: sk-live-8923-secret-key-production-us-east', const Offset(130, 320),
        const TextStyle(color: Color(0xFFE5E5E5), fontSize: 13, fontFamily: 'monospace'));

    _paintText(canvas, 'Routing Number: 021000089 (Citibank N.A. Private Wealth)', const Offset(130, 360),
        const TextStyle(color: Color(0xFFE5E5E5), fontSize: 13, fontFamily: 'monospace'));

    _paintText(canvas, 'Treasury Allocations: [US 3M T-Bills: 60%, Physical Gold: 25%, Sovereign Tech: 15%]', const Offset(130, 400),
        const TextStyle(color: Color(0xFFCCCCCC), fontSize: 13));

    _paintText(canvas, 'Session Log: Authenticated via FIDO2 Hardware Key (YubiKey 5C NFC) at 2026-10-23 19:45:00 UTC', const Offset(130, 440),
        const TextStyle(color: Color(0xFF888899), fontSize: 12));

    final picture = recorder.endRecording();
    final img = await picture.toImage(width.toInt(), height.toInt());
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  }

  void _paintCard(Canvas canvas, Rect rect, String title, String value, String sub, Color accent) {
    canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(8)), Paint()..color = const Color(0xFF12121A));
    canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(8)), Paint()
      ..color = accent.withValues(alpha: 0.3)
      ..style = PaintingStyle.stroke);

    _paintText(canvas, title, Offset(rect.left + 16, rect.top + 14),
        const TextStyle(color: Color(0xFF888899), fontSize: 11, fontWeight: FontWeight.w500));
    _paintText(canvas, value, Offset(rect.left + 16, rect.top + 34),
        const TextStyle(color: Color(0xFFFFFFFF), fontSize: 18, fontWeight: FontWeight.bold));
    _paintText(canvas, sub, Offset(rect.left + 16, rect.top + 68),
        TextStyle(color: accent, fontSize: 12, fontWeight: FontWeight.w600));
  }

  void _paintText(Canvas canvas, String text, Offset offset, TextStyle style) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, offset);
  }

  Future<Size> _decodeSize(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    return Size(frame.image.width.toDouble(), frame.image.height.toDouble());
  }
}
