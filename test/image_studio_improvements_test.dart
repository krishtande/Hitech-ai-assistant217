import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/core/theme/app_theme.dart';
import 'package:hitech/features/image_studio/presentation/widgets/image_generator_view.dart';
import 'package:hitech/features/image_studio/services/image_generator_service.dart';
import 'package:hitech/features/image_studio/services/image_studio_api_client.dart';
import 'package:hitech/features/image_studio/state/image_studio_controller.dart';

// Valid 2x2 RGBA PNG
const String _kSamplePngBase64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAYAAABytg0kAAAAFUlEQVR4nGP8nyf1n4GBgYEJRIAwACd9AopwLvy6AAAAAElFTkSuQmCC';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('Enhance preview, optional seed, real SSE stages, makeVariation, history search, and friendly error retry', () async {
    final recordedRequests = <Map<String, dynamic>>[];
    int generateAttempts = 0;

    final mockClient = MockClient.streaming((request, bodyStream) async {
      final rawBody = await bodyStream.bytesToString();
      if (request.url.path == '/v1/image/magic-prompt') {
        final reqJson = jsonDecode(rawBody) as Map<String, dynamic>;
        expect(reqJson['prompt'], 'barish me chai ki tapri');
        return http.StreamedResponse(
          Stream.value(utf8.encode(jsonEncode({
            'original_prompt': 'barish me chai ki tapri',
            'detected_language': 'hinglish',
            'translated_subject': 'roadside tea stall in rain',
            'enhanced_prompt': 'Cozy Indian roadside tea stall during monsoon rain, warm golden bulb glow, 35mm lens',
            'negative_prompt': 'blurry, extra fingers, deformed, watermark, text artifacts',
          }))),
          200,
          headers: {'content-type': 'application/json'},
        );
      }

      if (request.url.path == '/v1/image/generate/stream') {
        final reqJson = jsonDecode(rawBody) as Map<String, dynamic>;
        recordedRequests.add(reqJson);
        generateAttempts++;

        if (generateAttempts == 2) {
          // Simulate provider failure on 2nd request so retry flow can be verified.
          return http.StreamedResponse(
            Stream.value(utf8.encode(jsonEncode({
              'status': 'error',
              'code': 'IMAGE_GENERATION_FAILED',
              'message': 'All providers unavailable temporarily',
            }))),
            503,
            headers: {'content-type': 'application/json'},
          );
        }

        final seedUsed = reqJson['seed'] ?? 4242;
        final ssePayload = [
          'event: progress\ndata: ${jsonEncode({"stage": "generating", "provider": "cloudflare", "model": "@cf/black-forest-labs/flux-1-schnell"})}\n\n',
          'event: progress\ndata: ${jsonEncode({"stage": "finalising", "provider": "cloudflare", "model": "@cf/black-forest-labs/flux-1-schnell"})}\n\n',
          'event: result\ndata: ${jsonEncode({
            "status": "ok",
            "images": [_kSamplePngBase64],
            "mime_type": "image/png",
            "seed": seedUsed,
            "provider": "cloudflare",
            "model": "@cf/black-forest-labs/flux-1-schnell",
            "original_prompt": reqJson["prompt"],
            "final_prompt": reqJson["prompt"],
            "negative_prompt": "blurry, watermark",
            "is_mock": false,
            "cached": false,
            "latency_ms": 940,
            "quota_remaining": 48,
          })}\n\n',
        ].join();

        return http.StreamedResponse(
          Stream.value(utf8.encode(ssePayload)),
          200,
          headers: {'content-type': 'text/event-stream'},
        );
      }

      return http.StreamedResponse(Stream.value(utf8.encode('{}')), 404);
    });

    final apiClient = ImageStudioApiClient(baseUrl: 'http://127.0.0.1:8000', client: mockClient);
    final notifier = ImageStudioNotifier(null, apiClient);
    addTearDown(notifier.dispose);

    final stagesObserved = <ImageGenerationStage>[];
    final providersObserved = <String>[];
    final sub = notifier.addListener((st) {
      if (st.generationStage != ImageGenerationStage.idle &&
          (stagesObserved.isEmpty || stagesObserved.last != st.generationStage)) {
        stagesObserved.add(st.generationStage);
      }
      if (st.progressProvider.isNotEmpty) {
        providersObserved.add(st.progressProvider);
      }
    });
    addTearDown(sub);

    // 1. Prompt & Enhance Preview (editable before generating)
    notifier.setPrompt('barish me chai ki tapri');
    notifier.setStyle(AiImageStyle.cinematic);
    notifier.setAspectRatio(AiAspectRatio.landscape);
    notifier.setCustomSeed(777);

    await notifier.enhancePromptPreview();
    expect(notifier.state.hasEnhancedPreview, isTrue);
    expect(notifier.state.enhancedDetectedLanguage, 'hinglish');
    expect(notifier.state.enhancedPromptPreview, contains('monsoon rain'));

    // Edit the enhanced English prompt manually before generation
    notifier.setEnhancedPromptPreview('Rainy Mumbai tea stall at dusk, neon signage, cinematic 35mm film');
    await notifier.generateImage();

    expect(recordedRequests.length, 1);
    expect(recordedRequests.first['prompt'], 'Rainy Mumbai tea stall at dusk, neon signage, cinematic 35mm film');
    expect(recordedRequests.first['style'], 'cinematic');
    expect(recordedRequests.first['aspect'], '16:9');
    expect(recordedRequests.first['seed'], 777);
    expect(recordedRequests.first['magic_prompt'], false);

    expect(stagesObserved, containsAll([
      ImageGenerationStage.enhancingPrompt,
      ImageGenerationStage.generating,
      ImageGenerationStage.finalising,
    ]));
    expect(providersObserved, contains('cloudflare'));
    expect(notifier.state.activeModel, '@cf/black-forest-labs/flux-1-schnell');
    expect(notifier.state.activeProvider, 'cloudflare');
    expect(notifier.state.history.length, 1);

    // 2. Make variation fails on attempt 2 -> friendly providerDown error + Retry recovers!
    await notifier.makeVariation();
    expect(notifier.state.structuredError, isNotNull);
    expect(notifier.state.structuredError!.type, ImageErrorType.providerDown);

    await notifier.retryLastAction();
    expect(notifier.state.structuredError, isNull);
    expect(notifier.state.history.length, 2);
    expect(notifier.state.activeSeed, isNot(equals(777)));

    // 3. History search filters cleanly across prompt & model
    notifier.setHistorySearchQuery('cloudflare');
    expect(notifier.state.filteredHistory.length, 2);
    notifier.setHistorySearchQuery('nonexistent_xyz');
    expect(notifier.state.filteredHistory, isEmpty);

    // 4. Error taxonomy checks (quota + content blocked)
    final quotaErr = ImageStudioError.fromException(
      const ImageApiException(statusCode: 429, code: 'IMAGE_QUOTA_EXCEEDED', message: 'Daily quota reached'),
    );
    expect(quotaErr.type, ImageErrorType.quotaReached);

    final blockedErr = ImageStudioError.fromException(
      const ImageApiException(statusCode: 400, code: 'CONTENT_BLOCKED', message: 'Blocked by safety filter'),
    );
    expect(blockedErr.type, ImageErrorType.contentBlocked);
  });

  testWidgets('ImageGeneratorView renders Enhance preview, chips, seed, result actions, model badge, friendly errors with Retry, and searchable gallery',
      (tester) async {
    String? copiedClipboard;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copiedClipboard = (call.arguments as Map)['text']?.toString();
      }
      return null;
    });

    bool failNext = false;
    final mockClient = MockClient((req) async {
      if (req.url.path == '/v1/image/magic-prompt') {
        return http.Response(
          jsonEncode({
            'original_prompt': 'ek sher',
            'detected_language': 'hinglish',
            'translated_subject': 'majestic Bengal lion',
            'enhanced_prompt': 'Majestic lion in golden light, 50mm portrait lens',
            'negative_prompt': 'blurry, watermark',
          }),
          200,
        );
      }
      if (req.url.path == '/v1/image/generate' || req.url.path == '/v1/image/generate/stream') {
        if (failNext) {
          return http.Response(
            jsonEncode({
              'status': 'error',
              'code': 'IMAGE_QUOTA_EXCEEDED',
              'message': 'Daily limit reached',
            }),
            429,
          );
        }
        return http.Response(
          jsonEncode({
            'status': 'ok',
            'images': [_kSamplePngBase64],
            'mime_type': 'image/png',
            'seed': 888,
            'provider': 'gemini',
            'model': 'gemini-3.1-flash-lite-image',
            'original_prompt': 'ek sher',
            'final_prompt': 'Majestic lion in golden light, 50mm portrait lens',
            'negative_prompt': 'blurry, watermark',
            'is_mock': false,
            'cached': false,
            'latency_ms': 420,
            'quota_remaining': 49,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('{}', 404);
    });

    final apiClient = ImageStudioApiClient(baseUrl: 'http://127.0.0.1:8000', client: mockClient);
    final customNotifier = ImageStudioNotifier(null, apiClient);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          imageStudioControllerProvider.overrideWith((_) => customNotifier),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: ImageGeneratorView(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> tapVisible(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pumpAndSettle();
    }

    // Check style chips, aspect ratios, optional seed, and gallery widgets render
    expect(find.text('Photoreal'), findsOneWidget);
    expect(find.text('Cinematic'), findsOneWidget);
    expect(find.text('Anime'), findsOneWidget);
    expect(find.text('3D Render'), findsOneWidget);
    expect(find.text('Illustration'), findsOneWidget);
    expect(find.text('Product Shot'), findsOneWidget);
    expect(find.text('Seed (optional)'), findsOneWidget);
    expect(find.text('Local History Gallery'), findsOneWidget);

    // Enter prompt and tap Enhance preview
    await tester.ensureVisible(find.byType(TextField).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'ek sher');
    await tapVisible(find.text('Enhance'));

    expect(find.text('Enhanced English Prompt (Editable)'), findsOneWidget);
    expect(find.text('Majestic lion in golden light, 50mm portrait lens'), findsOneWidget);

    // Generate image cleanly
    await tapVisible(find.text('Generate Image'));

    // Verify Model attribution badge + Result actions appear
    expect(find.text('Model: gemini-3.1-flash-lite-image · Gemini'), findsOneWidget);
    expect(find.text('Download'), findsOneWidget);
    expect(find.text('Copy prompt'), findsOneWidget);
    expect(find.text('Regenerate'), findsOneWidget);
    expect(find.text('Make variation'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Gemini · gemini-3.1-flash-lite-image'), findsOneWidget); // History card model pill

    // Copy prompt updates clipboard
    await tapVisible(find.text('Copy prompt'));
    expect(copiedClipboard, 'Majestic lion in golden light, 50mm portrait lens');

    // Trigger quota error & verify Friendly Error Card + Retry recovers
    failNext = true;
    await tapVisible(find.text('Regenerate'));

    expect(find.text('Daily Quota Reached'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    failNext = false;
    await tapVisible(find.text('Retry'));
    expect(find.text('Daily Quota Reached'), findsNothing);
  });
}
