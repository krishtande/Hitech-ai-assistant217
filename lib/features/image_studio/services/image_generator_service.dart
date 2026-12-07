import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:hitech/features/image_studio/services/image_studio_api_client.dart';

/// Preset visual style for AI image generation.
enum AiImageStyle {
  photorealistic(
    'Photoreal',
    'photoreal',
    'hyperrealistic, 8k resolution, studio or natural lighting, ultra detailed, sharp focus, professional photography',
  ),
  cinematic(
    'Cinematic',
    'cinematic',
    'cinematic movie still, 35mm film photography, dramatic atmospheric lighting, shallow depth of field, anamorphic',
  ),
  anime(
    'Anime',
    'anime',
    'anime illustration style, makoto shinkai aesthetic, vibrant colors, expressive framing, lush scenic backdrop',
  ),
  render3D(
    '3D Render',
    '3d_render',
    '3d blender render, octane render, ray tracing reflections, subsurface scattering, sculpted hero composition',
  ),
  digitalArt(
    'Illustration',
    'illustration',
    'editorial digital illustration style, intricate detail, atmospheric lighting, crisp linework',
  ),
  productShot(
    'Product Shot',
    'product_shot',
    'commercial studio product photography, dark marble backdrop, diffused softbox lighting, 90mm macro lens',
  ),
  cyberpunk(
    'Cyberpunk & Neon',
    'cinematic',
    'cyberpunk aesthetic, vibrant neon reflections, volumetric smoke, futuristic high-tech metropolis',
  ),
  oilPainting(
    'Classical Oil Painting',
    'illustration',
    'classical masterpiece oil painting on textured canvas, dramatic chiaroscuro, expressive brushwork',
  ),
  luxuryMinimal(
    'Luxury Obsidian & Gold',
    'product_shot',
    'luxury aesthetic, champagne gold and obsidian black marble, studio lighting, minimalist commercial composition',
  );

  final String label;
  final String apiKey;
  final String promptModifier;
  const AiImageStyle(this.label, this.apiKey, this.promptModifier);

  /// Primary 6 presets displayed as selectable chips in Image Studio.
  static const List<AiImageStyle> studioPresets = [
    photorealistic,
    cinematic,
    anime,
    render3D,
    digitalArt,
    productShot,
  ];

  static AiImageStyle fromApiKey(String raw) {
    final norm = raw.trim().toLowerCase();
    for (final s in values) {
      if (s.apiKey == norm || s.name.toLowerCase() == norm) return s;
    }
    return photorealistic;
  }
}

/// Supported aspect ratio presets.
enum AiAspectRatio {
  square('1:1 Square', '1:1', 1024, 1024, '1:1'),
  landscape('16:9 Widescreen', '16:9', 1280, 720, '16:9'),
  story('9:16 Story / Reel', '9:16', 768, 1344, '9:16'),
  portrait('4:5 Portrait', '4:5', 896, 1152, '4:5');

  final String label;
  final String shortLabel;
  final int width;
  final int height;
  final String apiAspect;
  const AiAspectRatio(this.label, this.shortLabel, this.width, this.height, this.apiAspect);

  static AiAspectRatio fromApi(String raw) {
    final norm = raw.trim().toLowerCase();
    for (final r in values) {
      if (r.apiAspect == norm || r.name.toLowerCase() == norm) return r;
    }
    return square;
  }
}

/// Generation response structure returned to UI.
class GeneratedResult {
  final Uint8List bytes;
  final String provider;
  final String model;
  final int seed;
  final String finalPrompt;
  final String negativePrompt;
  final bool isMock;
  final int latencyMs;
  final int? quotaRemaining;

  const GeneratedResult({
    required this.bytes,
    required this.provider,
    required this.model,
    required this.seed,
    required this.finalPrompt,
    required this.negativePrompt,
    required this.isMock,
    required this.latencyMs,
    this.quotaRemaining,
  });
}

/// High-definition AI image generator service.
/// Routes generation and editing through the sovereign FastAPI backend proxy.
/// Real generative models only — NO stock photo matching or Wikipedia interception.
class ImageGeneratorService {
  static final Random _rng = Random();

  /// Curated luxury prompt suggestions for instant one-click inspiration.
  static const List<String> samplePrompts = [
    'Iconic New York City Manhattan skyline at golden hour sunset',
    'Royal Enfield classic motorcycle parked on a scenic mountain highway',
    'Mumbai Marine Drive and Gateway of India at twilight with ocean waves',
    'Futuristic hypercar parked in rainy Tokyo street at midnight, neon reflections',
    'Luxury champagne gold wristwatch on dark obsidian marble with soft rim lighting',
    'Cute Disney-style character walking through an enchanted fairy forest',
    'Majestic royal Bengal tiger walking through morning Himalayan mist, 8k',
    'Minimalist zen Japanese garden with glowing bonsai tree and koi pond',
    'Cyberpunk penthouse lounge overlooking a neon cityscape, rain on glass',
  ];

  static ImageStudioApiClient _apiClient = ImageStudioApiClient();

  static ImageStudioApiClient get apiClient => _apiClient;

  static void setBackendUrl(String url) {
    _apiClient = ImageStudioApiClient(baseUrl: url);
  }

  /// Extracts clean subject from conversational questions.
  static String extractCleanSubject(String rawInput) {
    var clean = rawInput.trim();

    // Strip conversational prefixes
    clean = clean.replaceAll(
      RegExp(
        r'^(?:mujhe\s+|kya\s+tum\s+|kripya\s+|can\s+you\s+(?:generate|create|make|show)?\s*|'
        r'generate\s+(?:an?\s+)?image\s+of\s+|create\s+(?:an?\s+)?image\s+of\s+|'
        r'make\s+(?:an?\s+)?image\s+of\s+|draw\s+|photo\s+of\s+|image\s+of\s+|'
        r'ek\s+|kisi\s+|koi\s+|give\s+me\s+(?:a\s+)?|banao\s+|dikhao\s+|generate\s+karo\s+|chahiye\s*)+',
        caseSensitive: false,
      ),
      '',
    ).trim();

    // Strip conversational suffixes
    clean = clean.replaceAll(
      RegExp(
        r'(?:\s*(?:ki\s+photo|ki\s+image|ki\s+tasveer|ki\s+picture|banao|bana\s+do|dikhao|generate\s+karo|chahiye|please|plz))+\s*$',
        caseSensitive: false,
      ),
      '',
    ).trim();

    return clean.isEmpty ? rawInput.trim() : clean;
  }

  /// Returns a generative AI image URL for chat or preview.
  /// Points to sovereign backend proxy to generate real AI imagery.
  static String buildImageUrl({
    required String prompt,
    AiImageStyle style = AiImageStyle.photorealistic,
    AiAspectRatio aspectRatio = AiAspectRatio.square,
    int? seed,
  }) {
    final activeSeed = seed ?? (_rng.nextInt(900000) + 100000);
    final encodedPrompt = Uri.encodeComponent(prompt);
    final styleKey = style.name.toLowerCase();

    return '${_apiClient.baseUrl}/api/image/generate'
        '?prompt=$encodedPrompt&style=$styleKey&width=${aspectRatio.width}&height=${aspectRatio.height}&seed=$activeSeed';
  }

  /// Builds direct Pollinations AI URL
  static String buildDirectPollinationsUrl({
    required String prompt,
    AiImageStyle style = AiImageStyle.photorealistic,
    AiAspectRatio aspectRatio = AiAspectRatio.square,
    int? seed,
  }) {
    final activeSeed = seed ?? (_rng.nextInt(900000) + 100000);
    final fullPrompt = '$prompt, ${style.promptModifier}';
    final encoded = Uri.encodeComponent(fullPrompt);
    return 'https://image.pollinations.ai/prompt/$encoded'
        '?model=flux&width=${aspectRatio.width}&height=${aspectRatio.height}&seed=$activeSeed&nologo=true';
  }

  /// Alias for buildImageUrl to replace old Wikipedia search in chat.
  static Future<String> getVerifiedImageUrl(String prompt) async {
    return buildImageUrl(prompt: prompt);
  }

  /// Fetches rendered AI image bytes via backend proxy.
  /// Falls back to direct Pollinations FLUX or Mock provider if proxy unreachable.
  static Future<Uint8List> generateImageBytes({
    required String prompt,
    AiImageStyle style = AiImageStyle.photorealistic,
    AiAspectRatio aspectRatio = AiAspectRatio.square,
    int? seed,
  }) async {
    final res = await generateFullResult(
      prompt: prompt,
      style: style,
      aspectRatio: aspectRatio,
      seed: seed,
      variants: 1,
    );
    return res.bytes;
  }

  /// Generates image with rich provider metadata (provider name, model, latency).
  /// Propagates real backend errors instead of masking failures with mock bytes.
  static Future<GeneratedResult> generateFullResult({
    required String prompt,
    AiImageStyle style = AiImageStyle.photorealistic,
    AiAspectRatio aspectRatio = AiAspectRatio.square,
    int? seed,
    String? negativePrompt,
    bool magicPrompt = true,
    int variants = 1,
  }) async {
    final res = await _apiClient.generate(
      prompt: prompt,
      style: style.apiKey,
      aspect: aspectRatio.apiAspect,
      seed: seed,
      negativePrompt: negativePrompt,
      magicPrompt: magicPrompt,
      variants: variants,
    );

    if (res.images.isEmpty || res.isMock) {
      throw const ImageApiException(
        statusCode: 503,
        code: 'IMAGE_GENERATION_FAILED',
        message: 'No real image output returned by backend providers.',
      );
    }

    return GeneratedResult(
      bytes: res.images.first,
      provider: res.provider,
      model: res.model,
      seed: res.seed,
      finalPrompt: res.finalPrompt,
      negativePrompt: res.negativePrompt,
      isMock: res.isMock,
      latencyMs: res.latencyMs,
      quotaRemaining: res.quotaRemaining,
    );
  }

  /// Generates multi-variant images (1 to 4) strictly via backend API.
  static Future<List<GeneratedResult>> generateVariants({
    required String prompt,
    AiImageStyle style = AiImageStyle.photorealistic,
    AiAspectRatio aspectRatio = AiAspectRatio.square,
    int? seed,
    String? negativePrompt,
    bool magicPrompt = true,
    int variants = 4,
  }) async {
    final res = await _apiClient.generate(
      prompt: prompt,
      style: style.apiKey,
      aspect: aspectRatio.apiAspect,
      seed: seed,
      negativePrompt: negativePrompt,
      magicPrompt: magicPrompt,
      variants: variants,
    );

    if (res.images.isEmpty || res.isMock) {
      throw const ImageApiException(
        statusCode: 503,
        code: 'IMAGE_GENERATION_FAILED',
        message: 'No real image output returned by backend providers.',
      );
    }

    return res.images.asMap().entries.map((entry) {
      return GeneratedResult(
        bytes: entry.value,
        provider: res.provider,
        model: res.model,
        seed: res.seed + entry.key,
        finalPrompt: res.finalPrompt,
        negativePrompt: res.negativePrompt,
        isMock: res.isMock,
        latencyMs: res.latencyMs,
        quotaRemaining: res.quotaRemaining,
      );
    }).toList();
  }

  /// Generative image editing with text instructions
  static Future<ImageStudioEditResult> editImage({
    required Uint8List imageBytes,
    required String instruction,
    Uint8List? maskBytes,
    int? seed,
  }) async {
    return await _apiClient.edit(
      imageBytes: imageBytes,
      instruction: instruction,
      maskBytes: maskBytes,
      seed: seed,
    );
  }

  /// Describes image using AI vision
  static Future<ImageStudioDescribeResult> describeImage({
    required Uint8List imageBytes,
  }) async {
    return await _apiClient.describe(imageBytes: imageBytes);
  }
}
