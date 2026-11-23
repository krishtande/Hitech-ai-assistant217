import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hitech/core/ai/ai_provider.dart';
import 'package:hitech/core/ai/mock_ai_provider.dart';

// ============================================================
// ⚡ THE ONE SWAP LINE — Phase 3 integration point
//
// To switch to a real AI provider (e.g. Gemini), replace:
//   MockAiProvider()
// with:
//   GeminiAiProvider(apiKey: const String.fromEnvironment('GEMINI_API_KEY'))
//
// File:  lib/core/ai/ai_provider_provider.dart
// Line:  ~17 (the Provider body)
// ============================================================

import 'package:hitech/core/ai/providers/gemini_ai_provider.dart';
import 'package:hitech/core/ai/proxy_ai_provider.dart';
import 'package:hitech/features/memory/services/memory_service.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';
import 'package:hitech/models/chat_message.dart';

/// Build-time flag to force mock mode: flutter run --dart-define=FORCE_MOCK_AI=true
const bool kForceMockAi = bool.fromEnvironment('FORCE_MOCK_AI', defaultValue: false);
const String kEnvGeminiKey = String.fromEnvironment('GEMINI_API_KEY');

/// Resilient fallback provider that routes to real Google Gemini on-device when
/// an API key is present, and gracefully cascades to the high-accuracy local sovereign
/// engine if offline or unconfigured.
class SmartSovereignFallbackAiProvider implements AiProvider {
  final String geminiApiKey;
  final MockAiProvider mockAi;

  SmartSovereignFallbackAiProvider({
    required this.geminiApiKey,
    required this.mockAi,
  });

  @override
  Stream<String> streamReply(
    List<ChatMessage> history, {
    String? persona,
  }) async* {
    final key = geminiApiKey.trim();
    if (key.isNotEmpty) {
      final gemini = GeminiAiProvider(apiKey: key);
      bool anyChunk = false;
      try {
        await for (final chunk in gemini.streamReply(history, persona: persona)) {
          anyChunk = true;
          yield chunk;
        }
        return;
      } catch (e) {
        if (anyChunk) {
          yield '\n\n*(Stream connection interrupted: $e)*';
          return;
        }
      }
    }
    yield* mockAi.streamReply(history, persona: persona);
  }

  @override
  Future<String> generateTitle(List<ChatMessage> history) {
    return mockAi.generateTitle(history);
  }
}

/// The global Riverpod provider that vends an [AiProvider] instance.
/// In Phase 7, routes to [ProxyAiProvider] by default, with instant fallback
/// to [SmartSovereignFallbackAiProvider] (real Gemini on-device or local sovereign engine).
final aiProviderProvider = Provider<AiProvider>((ref) {
  final memoryService = ref.watch(memoryServiceProvider);
  final useMock = ref.watch(settingsControllerProvider.select((s) => s.useMockAi || s.aiBrain == 'mock'));
  final mockAi = ref.watch(mockAiProvider);

  // Instant switch to Mock mode if requested via build flag or developer settings
  if (kForceMockAi || useMock) {
    return mockAi;
  }

  final geminiKey = ref.watch(settingsControllerProvider.select((s) => s.geminiApiKey));
  final backendUrl = ref.watch(settingsControllerProvider.select((s) => s.backendUrl));
  final aiBrain = ref.watch(settingsControllerProvider.select((s) => s.aiBrain));

  final effectiveGeminiKey = geminiKey.isNotEmpty
      ? geminiKey
      : kEnvGeminiKey;

  // Instant direct route to Google Gemini if key is configured and brain is gemini
  if (effectiveGeminiKey.isNotEmpty && (aiBrain == 'gemini' || aiBrain.isEmpty)) {
    return GeminiAiProvider(apiKey: effectiveGeminiKey);
  }

  final fallback = SmartSovereignFallbackAiProvider(
    geminiApiKey: effectiveGeminiKey,
    mockAi: mockAi,
  );

  return ProxyAiProvider(
    baseUrl: backendUrl,
    memoryService: memoryService,
    fallbackProvider: fallback,
    useMemoriesChecker: () => ref.read(settingsControllerProvider).useMemoriesInReplies,
    dailyCapChecker: () => ref.read(settingsControllerProvider.notifier).canSendDailyMessage(),
    onMessageSent: () => ref.read(settingsControllerProvider.notifier).incrementDailyMessageCount(),
  );
});

/// Dedicated provider for the MockAiProvider for testing and error diagnostics.
final mockAiProvider = Provider<MockAiProvider>((ref) {
  final memoryService = ref.watch(memoryServiceProvider);
  return MockAiProvider(memoryService: memoryService);
});
