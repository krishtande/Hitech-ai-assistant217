import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:hitech/core/config/app_backend_config.dart';

class ImageApiException implements Exception {
  final int statusCode;
  final String? code;
  final String message;

  const ImageApiException({
    required this.statusCode,
    this.code,
    required this.message,
  });

  @override
  String toString() =>
      (code != null && code!.isNotEmpty) ? '$code: $message' : message;
}

class ImageProgressEvent {
  final String stage; // 'enhancing' | 'generating' | 'finalising'
  final String provider;
  final String model;
  final String message;
  final String? enhancedPrompt;
  final String? negativePrompt;

  const ImageProgressEvent({
    required this.stage,
    this.provider = '',
    this.model = '',
    this.message = '',
    this.enhancedPrompt,
    this.negativePrompt,
  });
}

class ImageStudioGenerateResult {
  final List<Uint8List> images;
  final String mimeType;
  final int seed;
  final String provider;
  final String model;
  final String originalPrompt;
  final String finalPrompt;
  final String negativePrompt;
  final bool isMock;
  final bool cached;
  final int latencyMs;
  final int? quotaRemaining;

  const ImageStudioGenerateResult({
    required this.images,
    required this.mimeType,
    required this.seed,
    required this.provider,
    required this.model,
    required this.originalPrompt,
    required this.finalPrompt,
    required this.negativePrompt,
    required this.isMock,
    this.cached = false,
    required this.latencyMs,
    this.quotaRemaining,
  });
}

class ImageStudioEditResult {
  final Uint8List image;
  final String mimeType;
  final String provider;
  final String model;
  final String instruction;
  final String finalInstruction;
  final bool isMock;
  final int latencyMs;

  const ImageStudioEditResult({
    required this.image,
    required this.mimeType,
    required this.provider,
    required this.model,
    required this.instruction,
    required this.finalInstruction,
    required this.isMock,
    required this.latencyMs,
  });
}

class ImageStudioDescribeResult {
  final String prompt;
  final List<String> tags;
  final List<String> subjects;
  final List<String> colors;

  const ImageStudioDescribeResult({
    required this.prompt,
    required this.tags,
    required this.subjects,
    required this.colors,
  });
}

class ImageStudioMagicPromptResult {
  final String originalPrompt;
  final String detectedLanguage;
  final String translatedSubject;
  final String enhancedPrompt;
  final String negativePrompt;

  const ImageStudioMagicPromptResult({
    required this.originalPrompt,
    required this.detectedLanguage,
    required this.translatedSubject,
    required this.enhancedPrompt,
    required this.negativePrompt,
  });
}

class ImageStudioIntentResult {
  final String intent; // 'GENERATE_NEW' | 'EDIT_UPLOADED' | 'CONTINUE_EDIT'
  final String explanation;
  final String refinedInstruction;
  final bool editSupported;

  const ImageStudioIntentResult({
    required this.intent,
    required this.explanation,
    required this.refinedInstruction,
    required this.editSupported,
  });
}

class ImageProviderInfo {
  final String name;
  final bool configured;
  final bool supportsGenerate;
  final bool supportsEdit;
  final bool supportsDescribe;

  const ImageProviderInfo({
    required this.name,
    required this.configured,
    required this.supportsGenerate,
    required this.supportsEdit,
    required this.supportsDescribe,
  });
}

class ImageStudioApiClient {
  final String baseUrl;
  final http.Client _client;

  ImageStudioApiClient({String? baseUrl, http.Client? client})
      : baseUrl = baseUrl == null
            ? AppBackendConfig.defaultBackendUrl
            : (baseUrl.trim().isEmpty
                ? ''
                : (AppBackendConfig.normalizeAndValidateUrl(baseUrl) ?? '')),
        _client = client ?? http.Client();

  Uri _endpoint(String path) {
    if (baseUrl.isEmpty) {
      throw StateError('Backend URL is not configured.');
    }
    return Uri.parse('$baseUrl$path');
  }

  /// Generate image(s) via backend proxy
  Future<ImageStudioGenerateResult> generate({
    required String prompt,
    String style = 'photorealistic',
    String aspect = '1:1',
    int? seed,
    String? negativePrompt,
    bool magicPrompt = true,
    int variants = 1,
  }) async {
    final uri = _endpoint('/v1/image/generate');
    final payload = {
      'prompt': prompt,
      'style': style,
      'aspect': aspect,
      if (seed != null) 'seed': seed,
      if (negativePrompt != null) 'negative_prompt': negativePrompt,
      'magic_prompt': magicPrompt,
      'variants': variants.clamp(1, 4),
    };

    final resp = await _client
        .post(
          uri,
          headers: {'Content-Type': 'application/json', 'Accept': 'application/json'},
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 60));

    if (resp.statusCode != 200) {
      throw _buildApiException(resp.body, resp.statusCode);
    }

    return _parseGenerateResponse(jsonDecode(resp.body) as Map<String, dynamic>, prompt);
  }

  /// Generate image(s) while streaming live backend progress events (`enhancing`, `generating`, `finalising`).
  Future<ImageStudioGenerateResult> generateWithProgress({
    required String prompt,
    String style = 'photoreal',
    String aspect = '1:1',
    int? seed,
    String? negativePrompt,
    bool magicPrompt = true,
    int variants = 1,
    void Function(ImageProgressEvent event)? onProgress,
  }) async {
    final uri = _endpoint('/v1/image/generate/stream');
    final payload = {
      'prompt': prompt,
      'style': style,
      'aspect': aspect,
      if (seed != null) 'seed': seed,
      if (negativePrompt != null) 'negative_prompt': negativePrompt,
      'magic_prompt': magicPrompt,
      'variants': variants.clamp(1, 4),
    };

    final req = http.Request('POST', uri)
      ..headers['Content-Type'] = 'application/json'
      ..headers['Accept'] = 'text/event-stream, application/json'
      ..body = jsonEncode(payload);

    final streamed = await _client.send(req).timeout(const Duration(seconds: 120));

    if (streamed.statusCode == 404 || streamed.statusCode == 405) {
      await streamed.stream.drain<void>();
      return generate(
        prompt: prompt,
        style: style,
        aspect: aspect,
        seed: seed,
        negativePrompt: negativePrompt,
        magicPrompt: magicPrompt,
        variants: variants,
      );
    }

    final contentType = streamed.headers['content-type'] ?? '';
    if (streamed.statusCode != 200 || !contentType.contains('text/event-stream')) {
      final resp = await http.Response.fromStream(streamed);
      if (resp.statusCode != 200) {
        throw _buildApiException(resp.body, resp.statusCode);
      }
      return _parseGenerateResponse(jsonDecode(resp.body) as Map<String, dynamic>, prompt);
    }

    String currentEvent = '';
    final dataBuffer = StringBuffer();
    ImageStudioGenerateResult? finalResult;

    void handleBlock(String eventName, String rawData) {
      if (rawData.trim().isEmpty) return;
      final parsed = jsonDecode(rawData) as Map<String, dynamic>;
      if (eventName == 'progress') {
        onProgress?.call(
          ImageProgressEvent(
            stage: parsed['stage']?.toString() ?? 'generating',
            provider: parsed['provider']?.toString() ?? '',
            model: parsed['model']?.toString() ?? '',
            message: parsed['message']?.toString() ?? '',
          ),
        );
      } else if (eventName == 'enhanced') {
        onProgress?.call(
          ImageProgressEvent(
            stage: 'enhancing',
            provider: 'gemini',
            enhancedPrompt: parsed['final_prompt']?.toString(),
            negativePrompt: parsed['negative_prompt']?.toString(),
          ),
        );
      } else if (eventName == 'result') {
        finalResult = _parseGenerateResponse(parsed, prompt);
      } else if (eventName == 'error') {
        throw ImageApiException(
          statusCode: (parsed['status_code'] as num?)?.toInt() ?? 503,
          code: parsed['code']?.toString(),
          message: parsed['message']?.toString() ?? 'Image generation failed.',
        );
      }
    }

    await for (final line in streamed.stream.transform(utf8.decoder).transform(const LineSplitter())) {
      if (line.isEmpty) {
        if (dataBuffer.isNotEmpty) {
          handleBlock(currentEvent, dataBuffer.toString());
          currentEvent = '';
          dataBuffer.clear();
        }
        continue;
      }
      if (line.startsWith('event:')) {
        currentEvent = line.substring(6).trim();
      } else if (line.startsWith('data:')) {
        if (dataBuffer.isNotEmpty) dataBuffer.write('\n');
        dataBuffer.write(line.substring(5).trimLeft());
      }
    }

    if (dataBuffer.isNotEmpty) {
      handleBlock(currentEvent, dataBuffer.toString());
    }

    if (finalResult == null) {
      throw const ImageApiException(
        statusCode: 503,
        code: 'IMAGE_STREAM_INCOMPLETE',
        message: 'Image stream closed without delivering a result.',
      );
    }
    return finalResult!;
  }

  ImageStudioGenerateResult _parseGenerateResponse(Map<String, dynamic> data, String fallbackPrompt) {
    final rawImages = (data['images'] as List<dynamic>?) ?? [];
    final imageByteList = rawImages
        .map((imgB64) => base64Decode(imgB64.toString()))
        .toList();

    return ImageStudioGenerateResult(
      images: imageByteList,
      mimeType: data['mime_type'] as String? ?? 'image/jpeg',
      seed: (data['seed'] as num?)?.toInt() ?? 0,
      provider: data['provider'] as String? ?? 'unknown',
      model: data['model'] as String? ?? 'unknown',
      originalPrompt: data['original_prompt'] as String? ?? fallbackPrompt,
      finalPrompt: data['final_prompt'] as String? ?? fallbackPrompt,
      negativePrompt: data['negative_prompt'] as String? ?? '',
      isMock: data['is_mock'] as bool? ?? false,
      cached: data['cached'] as bool? ?? false,
      latencyMs: (data['latency_ms'] as num?)?.toInt() ?? 0,
      quotaRemaining: (data['quota_remaining'] as num?)?.toInt(),
    );
  }

  /// Edit existing image with instruction via backend proxy
  Future<ImageStudioEditResult> edit({
    required Uint8List imageBytes,
    required String instruction,
    Uint8List? maskBytes,
    int? seed,
    String? preferredProvider,
  }) async {
    final uri = _endpoint('/v1/image/edit');
    final req = http.MultipartRequest('POST', uri);

    req.fields['instruction'] = instruction;
    if (seed != null) req.fields['seed'] = seed.toString();
    if (preferredProvider != null) req.fields['preferred_provider'] = preferredProvider;

    final imageMediaType = _detectImageMediaType(imageBytes);
    final ext = imageMediaType.subtype == 'png' ? 'png' : (imageMediaType.subtype == 'webp' ? 'webp' : 'jpg');

    req.files.add(
      http.MultipartFile.fromBytes(
        'image',
        imageBytes,
        filename: 'source_image.$ext',
        contentType: imageMediaType,
      ),
    );

    if (maskBytes != null) {
      req.files.add(
        http.MultipartFile.fromBytes(
          'mask',
          maskBytes,
          filename: 'mask.png',
          contentType: MediaType('image', 'png'),
        ),
      );
    }

    final streamedResp = await req.send().timeout(const Duration(seconds: 60));
    final resp = await http.Response.fromStream(streamedResp);

    if (resp.statusCode != 200) {
      throw _buildApiException(resp.body, resp.statusCode);
    }

    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final imgB64 = data['image'] as String;
    final bytes = base64Decode(imgB64);

    return ImageStudioEditResult(
      image: bytes,
      mimeType: data['mime_type'] as String? ?? 'image/jpeg',
      provider: data['provider'] as String? ?? 'unknown',
      model: data['model'] as String? ?? 'unknown',
      instruction: data['instruction'] as String? ?? instruction,
      finalInstruction: data['final_instruction'] as String? ?? instruction,
      isMock: data['is_mock'] as bool? ?? false,
      latencyMs: (data['latency_ms'] as num?)?.toInt() ?? 0,
    );
  }

  /// Analyze image and return prompt + tags
  Future<ImageStudioDescribeResult> describe({
    required Uint8List imageBytes,
    String? preferredProvider,
  }) async {
    final uri = _endpoint('/v1/image/describe');
    final req = http.MultipartRequest('POST', uri);

    if (preferredProvider != null) req.fields['preferred_provider'] = preferredProvider;
    final imageMediaType = _detectImageMediaType(imageBytes);
    final ext = imageMediaType.subtype == 'png' ? 'png' : (imageMediaType.subtype == 'webp' ? 'webp' : 'jpg');

    req.files.add(
      http.MultipartFile.fromBytes(
        'image',
        imageBytes,
        filename: 'inspect.$ext',
        contentType: imageMediaType,
      ),
    );

    final streamedResp = await req.send().timeout(const Duration(seconds: 30));
    final resp = await http.Response.fromStream(streamedResp);

    if (resp.statusCode != 200) {
      throw _buildApiException(resp.body, resp.statusCode);
    }

    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return ImageStudioDescribeResult(
      prompt: data['prompt'] as String? ?? 'High quality image',
      tags: (data['tags'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      subjects: (data['subjects'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      colors: (data['colors'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
    );
  }

  /// Query Magic Prompt expansion & Hinglish translation
  Future<ImageStudioMagicPromptResult> getMagicPrompt({
    required String prompt,
    String style = 'photorealistic',
    String aspect = '1:1',
  }) async {
    final uri = _endpoint('/v1/image/magic-prompt');
    final resp = await _client.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'prompt': prompt, 'style': style, 'aspect': aspect}),
    ).timeout(const Duration(seconds: 15));

    if (resp.statusCode != 200) {
      throw _buildApiException(resp.body, resp.statusCode);
    }

    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return ImageStudioMagicPromptResult(
      originalPrompt: data['original_prompt'] as String? ?? prompt,
      detectedLanguage: data['detected_language'] as String? ?? 'english',
      translatedSubject: data['translated_subject'] as String? ?? prompt,
      enhancedPrompt: data['enhanced_prompt'] as String? ?? prompt,
      negativePrompt: data['negative_prompt'] as String? ?? '',
    );
  }

  /// Classify user prompt intent
  Future<ImageStudioIntentResult> classifyIntent({
    required String prompt,
    bool hasImage = false,
    bool hasPreviousImage = false,
  }) async {
    final uri = _endpoint('/v1/image/intent');
    final resp = await _client.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'prompt': prompt,
        'has_image': hasImage,
        'has_previous_image': hasPreviousImage,
      }),
    ).timeout(const Duration(seconds: 10));

    if (resp.statusCode != 200) {
      throw Exception('Intent classification failed: ${resp.body}');
    }

    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return ImageStudioIntentResult(
      intent: data['intent'] as String? ?? 'GENERATE_NEW',
      explanation: data['explanation'] as String? ?? '',
      refinedInstruction: data['refined_instruction'] as String? ?? prompt,
      editSupported: data['edit_supported'] as bool? ?? true,
    );
  }

  /// Query available providers and quota
  Future<List<ImageProviderInfo>> getProviders() async {
    final uri = _endpoint('/v1/image/providers');
    final resp = await _client.get(uri).timeout(const Duration(seconds: 10));
    if (resp.statusCode != 200) return [];

    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final list = (data['providers'] as List<dynamic>?) ?? [];
    return list.map((p) {
      final m = p as Map<String, dynamic>;
      return ImageProviderInfo(
        name: m['name'] as String? ?? '',
        configured: m['configured'] as bool? ?? false,
        supportsGenerate: m['supports_generate'] as bool? ?? false,
        supportsEdit: m['supports_edit'] as bool? ?? false,
        supportsDescribe: m['supports_describe'] as bool? ?? false,
      );
    }).toList();
  }

  static MediaType _detectImageMediaType(Uint8List bytes) {
    if (bytes.length > 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return MediaType('image', 'png');
    }
    if (bytes.length > 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return MediaType('image', 'webp');
    }
    return MediaType('image', 'jpeg');
  }

  static ImageApiException _buildApiException(String body, int statusCode) {
    try {
      final json = jsonDecode(body) as Map<String, dynamic>;
      final code = json['code']?.toString().trim();
      final msg = (json['detail'] ?? json['message'])?.toString().trim();
      if (msg != null && msg.isNotEmpty) {
        return ImageApiException(
          statusCode: statusCode,
          code: (code != null && code.isNotEmpty) ? code : null,
          message: msg,
        );
      }
    } catch (_) {}
    return ImageApiException(
      statusCode: statusCode,
      message: 'Image Studio API error ($statusCode): $body',
    );
  }
}
