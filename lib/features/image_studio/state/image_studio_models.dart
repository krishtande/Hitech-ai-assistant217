import 'dart:typed_data';
import 'package:hitech/features/image_studio/services/image_generator_service.dart';
import 'package:hitech/features/image_studio/services/image_studio_api_client.dart';

/// Live multi-step pipeline stage for Image Studio progress feedback.
enum ImageGenerationStage {
  idle('Ready'),
  enhancingPrompt('Enhancing prompt'),
  generating('Generating'),
  finalising('Finalising');

  final String label;
  const ImageGenerationStage(this.label);

  static ImageGenerationStage fromWire(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'enhancing':
      case 'enhancingprompt':
      case 'enhancing_prompt':
        return ImageGenerationStage.enhancingPrompt;
      case 'generating':
        return ImageGenerationStage.generating;
      case 'finalising':
      case 'finalizing':
        return ImageGenerationStage.finalising;
      default:
        return ImageGenerationStage.idle;
    }
  }
}

/// Action type stored so the user can retry failed actions cleanly with one tap.
enum ImageRetryAction {
  generate,
  makeVariation,
  edit,
}

/// Categorized friendly errors surfaced directly to the user with Retry support.
enum ImageErrorType {
  quotaReached,
  providerDown,
  contentBlocked,
  offline,
  generic,
}

class ImageStudioError {
  final ImageErrorType type;
  final String title;
  final String message;
  final String? code;
  final ImageRetryAction retryAction;
  final bool canRetry;

  const ImageStudioError({
    required this.type,
    required this.title,
    required this.message,
    this.code,
    this.retryAction = ImageRetryAction.generate,
    this.canRetry = true,
  });

  factory ImageStudioError.fromException(
    Object error, {
    ImageRetryAction retryAction = ImageRetryAction.generate,
  }) {
    String? rawCode;
    int? statusCode;
    String rawMsg;

    if (error is ImageApiException) {
      rawCode = error.code;
      statusCode = error.statusCode;
      rawMsg = error.message;
    } else {
      rawMsg = error.toString().replaceFirst(RegExp(r'^Exception:\s*'), '').trim();
    }

    final combined = '${rawCode ?? ''} $rawMsg'.toLowerCase();

    if (combined.contains('offline mode') || combined.contains('no internet')) {
      return ImageStudioError(
        type: ImageErrorType.offline,
        title: 'You are Offline',
        message: 'Connect to the internet to generate or edit AI images, then tap Retry.',
        code: rawCode ?? 'OFFLINE',
        retryAction: retryAction,
        canRetry: true,
      );
    }

    if (statusCode == 429 ||
        combined.contains('quota') ||
        combined.contains('daily limit') ||
        combined.contains('neuron_limit') ||
        combined.contains('rate_limit') ||
        combined.contains('rate limit')) {
      return ImageStudioError(
        type: ImageErrorType.quotaReached,
        title: 'Daily Quota Reached',
        message:
            'Daily free image quota has been reached. Wait for the limit to reset or tap Retry later.',
        code: rawCode ?? 'IMAGE_QUOTA_EXCEEDED',
        retryAction: retryAction,
        canRetry: true,
      );
    }

    if (combined.contains('content_blocked') ||
        combined.contains('safety') ||
        combined.contains('prohibited') ||
        combined.contains('nsfw') ||
        combined.contains('policy') ||
        combined.contains('blocked')) {
      return ImageStudioError(
        type: ImageErrorType.contentBlocked,
        title: 'Content Blocked',
        message:
            'This prompt triggered the AI safety filter. Try adjusting restricted terms and tap Retry.',
        code: rawCode ?? 'CONTENT_BLOCKED',
        retryAction: retryAction,
        canRetry: true,
      );
    }

    if (statusCode == 502 ||
        statusCode == 503 ||
        statusCode == 504 ||
        combined.contains('image_generation_failed') ||
        combined.contains('provider') ||
        combined.contains('unavailable') ||
        combined.contains('timed out') ||
        combined.contains('timeout') ||
        combined.contains('socketexception') ||
        combined.contains('connection refused') ||
        combined.contains('failed host lookup')) {
      return ImageStudioError(
        type: ImageErrorType.providerDown,
        title: 'Image Provider Unavailable',
        message:
            'Image providers could not respond right now (fallback chain exhausted or backend unreachable). Please tap Retry.',
        code: rawCode ?? 'IMAGE_GENERATION_FAILED',
        retryAction: retryAction,
        canRetry: true,
      );
    }

    return ImageStudioError(
      type: ImageErrorType.generic,
      title: 'Generation Could Not Complete',
      message: rawMsg.isNotEmpty ? rawMsg : 'Unexpected error while processing image request.',
      code: rawCode,
      retryAction: retryAction,
      canRetry: true,
    );
  }
}

class GeneratedImageItem {
  final String id;
  final String prompt;
  final String finalPrompt;
  final String negativePrompt;
  final AiImageStyle style;
  final AiAspectRatio aspectRatio;
  final int seed;
  final Uint8List bytes;
  final String provider;
  final String model;
  final int latencyMs;
  final bool cached;
  final bool isMock;
  final DateTime createdAt;

  const GeneratedImageItem({
    required this.id,
    required this.prompt,
    this.finalPrompt = '',
    this.negativePrompt = '',
    required this.style,
    required this.aspectRatio,
    this.seed = 0,
    required this.bytes,
    this.provider = 'gemini',
    this.model = 'gemini-3.1-flash-lite-image',
    this.latencyMs = 0,
    this.cached = false,
    this.isMock = false,
    required this.createdAt,
  });

  String get effectivePrompt =>
      finalPrompt.trim().isNotEmpty ? finalPrompt.trim() : prompt;

  String get formattedProvider {
    switch (provider.toLowerCase()) {
      case 'gemini':
        return 'Gemini';
      case 'cloudflare':
        return 'Cloudflare';
      case 'pollinations':
        return 'Pollinations';
      case 'aihorde':
        return 'AI Horde';
      default:
        return provider;
    }
  }

  bool matchesSearch(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return prompt.toLowerCase().contains(q) ||
        finalPrompt.toLowerCase().contains(q) ||
        model.toLowerCase().contains(q) ||
        provider.toLowerCase().contains(q) ||
        style.label.toLowerCase().contains(q) ||
        aspectRatio.shortLabel.toLowerCase().contains(q);
  }

  Map<String, dynamic> toMetadataJson({String? inlineBytesB64}) {
    return {
      'id': id,
      'prompt': prompt,
      'final_prompt': finalPrompt,
      'negative_prompt': negativePrompt,
      'style': style.apiKey,
      'aspect_ratio': aspectRatio.apiAspect,
      'seed': seed,
      'provider': provider,
      'model': model,
      'latency_ms': latencyMs,
      'cached': cached,
      'created_at': createdAt.toIso8601String(),
      if (inlineBytesB64 != null) 'bytes_b64': inlineBytesB64,
    };
  }
}

class ImageEditStep {
  final String id;
  final String instruction;
  final String finalInstruction;
  final Uint8List inputBytes;
  final Uint8List outputBytes;
  final String provider;
  final String model;
  final bool isMock;
  final int latencyMs;
  final DateTime timestamp;

  const ImageEditStep({
    required this.id,
    required this.instruction,
    required this.finalInstruction,
    required this.inputBytes,
    required this.outputBytes,
    required this.provider,
    required this.model,
    required this.isMock,
    required this.latencyMs,
    required this.timestamp,
  });
}
