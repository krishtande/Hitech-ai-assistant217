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
import 'package:hitech/core/ai/providers/pollinations_text_ai_provider.dart';
import 'package:hitech/core/ai/proxy_ai_provider.dart';
import 'package:hitech/core/config/app_backend_config.dart';
import 'package:hitech/features/memory/services/memory_service.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';
import 'package:hitech/models/chat_message.dart';

/// Build-time flag to force mock mode: flutter run --dart-define=FORCE_MOCK_AI=true
const bool kForceMockAi = bool.fromEnvironment('FORCE_MOCK_AI', defaultValue: false);
const String kEnvGeminiKey = String.fromEnvironment('GEMINI_API_KEY');

/// Resilient fallback provider that routes to real Google Gemini on-device when
/// an API key is present, tries the live zero-key Pollinations LLM engine next,
/// and gracefully cascades to the offline sovereign engine if disconnected.
class SmartSovereignFallbackAiProvider implements AiProvider {
  final String geminiApiKey;
  final MockAiProvider mockAi;
  final PollinationsTextAiProvider _pollinationsAi;

  SmartSovereignFallbackAiProvider({
    required this.geminiApiKey,
    required this.mockAi,
    PollinationsTextAiProvider? pollinationsAi,
  }) : _pollinationsAi = pollinationsAi ?? PollinationsTextAiProvider();

  bool _isLocalAppCommand(String text) {
    final lower = text.trim().toLowerCase();
    if (lower.contains('=== attached document context ===')) return true;
    const cmds = [
      '/help',
      '/command',
      '/shortcuts',
      '/briefing',
      '/vault',
      '/workflows',
      '/memory',
      '/plan',
      'plan my day',
      'aaj ka plan',
    ];
    return cmds.any((c) => lower == c || lower.startsWith('$c '));
  }

  @override
  Stream<String> streamReply(
    List<ChatMessage> history, {
    String? persona,
  }) async* {
    final lastUserText =
        history.where((m) => m.role == MessageRole.user).lastOrNull?.text ?? '';

    if (_isLocalAppCommand(lastUserText)) {
      yield* mockAi.streamReply(history, persona: persona);
      return;
    }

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

    // Try live zero-key LLM before local static knowledge fallback
    bool yieldedLive = false;
    try {
      await for (final chunk
          in _pollinationsAi.streamReply(history, persona: persona)) {
        yieldedLive = true;
        yield chunk;
      }
      if (yieldedLive) return;
    } catch (_) {
      if (yieldedLive) return;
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
  final rawBackendUrl = ref.watch(settingsControllerProvider.select((s) => s.backendUrl));
  final backendUrl = AppBackendConfig.resolveEffectiveUrl(rawBackendUrl);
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
