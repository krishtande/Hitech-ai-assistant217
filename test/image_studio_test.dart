import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:hitech/core/ai/services/local_knowledge_engine.dart';
import 'package:hitech/features/image_studio/services/image_filter_service.dart';
import 'package:hitech/features/image_studio/services/image_generator_service.dart';
import 'package:hitech/features/image_studio/services/sample_image_provider.dart';
import 'package:hitech/features/image_studio/state/image_studio_controller.dart';

void main() {
  group('HiTech Image Studio Tests (Generate, Clear, Edit)', () {
    test('ImageGeneratorService builds valid prompt URLs with styles and aspect ratios', () {
      final proxyUrl = ImageGeneratorService.buildImageUrl(
        prompt: 'Luxury gold wristwatch',
        style: AiImageStyle.photorealistic,
        aspectRatio: AiAspectRatio.landscape,
        seed: 42,
      );

      expect(proxyUrl, contains('/api/image/generate'));
      expect(proxyUrl, contains('width=1280'));
      expect(proxyUrl, contains('height=720'));
      expect(proxyUrl, contains('seed=42'));

      final directUrl = ImageGeneratorService.buildDirectPollinationsUrl(
        prompt: 'Luxury gold wristwatch',
        style: AiImageStyle.photorealistic,
        aspectRatio: AiAspectRatio.landscape,
        seed: 42,
      );

      expect(directUrl, contains('image.pollinations.ai/prompt/'));
      expect(directUrl, contains('width=1280'));
      expect(directUrl, contains('height=720'));
      expect(directUrl, contains('seed=42'));
    });

    test('ImageFilterService generates valid 20-element color matrices for all presets', () {
      for (final filter in StudioImageFilter.values) {
        final matrix = ImageFilterService.composeMatrix(
          filter: filter,
          brightness: 0.1,
          contrast: 0.2,
          saturation: 1.1,
        );

        expect(matrix.length, equals(20));
        // Ensure no NaN or infinite values
        for (final val in matrix) {
          expect(val.isNaN, isFalse);
          expect(val.isInfinite, isFalse);
        }
      }
    });

    test('ImageFilterService calculates enhancement matrices for all clarity modes', () {
      for (int mode = 0; mode < 4; mode++) {
        final matrix = ImageFilterService.getEnhancementMatrix(
          mode: mode,
          intensity: 0.8,
        );

        expect(matrix.length, equals(20));
        for (final val in matrix) {
          expect(val.isNaN, isFalse);
          expect(val.isInfinite, isFalse);
        }
      }
    });

    test('ImageStudioNotifier manages tabs, transfers, and adjustments properly', () {
      final notifier = ImageStudioNotifier();

      expect(notifier.state.activeTab, equals(0)); // Generator

      // Switch to Enhancer
      notifier.setTab(1);
      expect(notifier.state.activeTab, equals(1));

      // Switch to Editor
      notifier.setTab(2);
      expect(notifier.state.activeTab, equals(2));

      // Test transfer to enhancer
      final fakeBytes = Uint8List.fromList([1, 2, 3, 4]);
      notifier.transferToEnhancer(fakeBytes);
      expect(notifier.state.activeTab, equals(1));
      expect(notifier.state.enhancerImageBytes, equals(fakeBytes));

      // Test transfer to editor
      notifier.transferToEditor(fakeBytes);
      expect(notifier.state.activeTab, equals(2));
      expect(notifier.state.editorImageBytes, equals(fakeBytes));

      // Test adjustments & rotation
      notifier.setBrightness(0.25);
      notifier.setContrast(0.5);
      notifier.rotateClockwise();
      notifier.toggleFlipHorizontal();

      expect(notifier.state.brightness, equals(0.25));
      expect(notifier.state.contrast, equals(0.5));
      expect(notifier.state.rotationTurns, equals(1));
      expect(notifier.state.flipHorizontal, isTrue);

      // Reset
      notifier.resetEditorAdjustments();
      expect(notifier.state.brightness, equals(0.0));
      expect(notifier.state.contrast, equals(0.0));
      expect(notifier.state.rotationTurns, equals(0));
      expect(notifier.state.flipHorizontal, isFalse);
      expect(notifier.state.vignetteIntensity, equals(0.0));
      expect(notifier.state.overlayText, isEmpty);
      expect(notifier.state.showWatermark, isFalse);
    });

    test('Creative Studio high-demand features: vignette, text overlay, watermark, and aspect ratio', () {
      final notifier = ImageStudioNotifier();

      // Test Vignette
      notifier.setVignette(0.75);
      expect(notifier.state.vignetteIntensity, equals(0.75));

      // Test Text Overlay
      notifier.setOverlayText('LUXURY 2026');
      notifier.setOverlayTextSize(32.0);
      notifier.setOverlayTextPosition('topCenter');
      expect(notifier.state.overlayText, equals('LUXURY 2026'));
      expect(notifier.state.overlayTextSize, equals(32.0));
      expect(notifier.state.overlayTextPosition, equals('topCenter'));

      // Test Watermark Badge Toggle
      notifier.toggleWatermark();
      expect(notifier.state.showWatermark, isTrue);

      // Test Aspect Ratio Presets
      notifier.setActiveAspectRatio('9:16 Reel');
      expect(notifier.state.activeAspectRatio, equals('9:16 Reel'));
    });

    test('SampleImageProvider generates valid 24-bit BMP bitmap bytes offline', () {
      final bytes = SampleImageProvider.generateOfflinePattern('blurry_night');
      expect(bytes.length, greaterThan(54));
      // Verify standard BMP magic bytes 'BM' (0x42, 0x4D)
      expect(bytes[0], equals(0x42));
      expect(bytes[1], equals(0x4D));
    });

    test('LocalKnowledgeEngine provides natural conversational answers for Hindi/Hinglish inquiries', () {
      final greeting = LocalKnowledgeEngine.findAnswer('kaise ho');
      expect(greeting, isNotNull);
      expect(greeting, contains('Namaste!'));
      expect(greeting, contains('Image Studio'));

      final joke = LocalKnowledgeEngine.findAnswer('joke sunao');
      expect(joke, isNotNull);
      expect(joke, contains('chutkula'));

      final improve = LocalKnowledgeEngine.findAnswer('esa dikha raha hai toh improvement karo');
      expect(improve, isNotNull);
      expect(improve, contains('Image Studio'));
      expect(improve, contains('Clear & Enhance'));
    });
  });
}
