import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hitech/core/ai/ai_provider.dart';
import 'package:hitech/core/ai/mock_ai_provider.dart';
import 'package:hitech/core/ai/prompts/system_prompt.dart';
import 'package:hitech/core/ai/providers/gemini_ai_provider.dart';
import 'package:hitech/core/ai/providers/pollinations_text_ai_provider.dart';
import 'package:hitech/core/ai/proxy_ai_provider.dart';
import 'package:hitech/core/config/app_backend_config.dart';
import 'package:hitech/core/localization/language_service.dart';
import 'package:hitech/core/network/backend_health_controller.dart';
import 'package:hitech/core/network/connectivity_controller.dart';
import 'package:hitech/features/documents/state/document_library_controller.dart';
import 'package:hitech/features/image_studio/services/image_generator_service.dart';
import 'package:hitech/features/memory/services/memory_service.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';
import 'package:hitech/models/chat_message.dart';

/// Build-time flag to force mock mode: flutter run --dart-define=FORCE_MOCK_AI=true
const bool kForceMockAi = bool.fromEnvironment('FORCE_MOCK_AI', defaultValue: false);
const String kEnvGeminiKey = String.fromEnvironment('GEMINI_API_KEY');

/// Routes to live Google Gemini when a personal API key is configured (propagating
/// stream errors transparently for Retry), and uses Pollinations zero-key or Mock
/// only as an explicit offline/no-key fallback (badged with 'Offline mode: limited answers').
class SmartSovereignFallbackAiProvider implements AiProvider, FollowUpGenerator {
  final String geminiApiKey;
  final MockAiProvider mockAi;
  final PollinationsTextAiProvider _pollinationsAi;
  final String Function()? languageCodeProvider;
  final bool Function()? isOfflineChecker;
  final bool Function()? allowCloudForDocumentsChecker;

  SmartSovereignFallbackAiProvider({
    required this.geminiApiKey,
    required this.mockAi,
    PollinationsTextAiProvider? pollinationsAi,
    this.languageCodeProvider,
    this.isOfflineChecker,
    this.allowCloudForDocumentsChecker,
  }) : _pollinationsAi = pollinationsAi ?? PollinationsTextAiProvider();

  bool _isLocalUiHelpCommand(String text) {
    final lower = text.trim().toLowerCase();
    const cmds = ['/help', '/command', '/shortcuts'];
    return cmds.any((c) => lower == c || lower.startsWith('$c '));
  }

  @override
  Stream<String> streamReply(
    List<ChatMessage> history, {
    String? persona,
    bool creativeMode = false,
    void Function(List<ChatSource>)? onSources,
    void Function(ChatReplyMeta)? onMeta,
  }) async* {
    final lastUserText =
        history.where((m) => m.role == MessageRole.user).lastOrNull?.text ?? '';

    if (_isLocalUiHelpCommand(lastUserText)) {
      yield* mockAi.streamReply(
        history,
        persona: persona,
        creativeMode: creativeMode,
        onSources: onSources,
        onMeta: onMeta,
      );
      return;
    }

    // Privacy barrier: keep attached documents on-device unless user explicitly enabled cloud AI for documents.
    if (DocumentLibraryController.isGroundedPrompt(lastUserText) &&
        !(allowCloudForDocumentsChecker?.call() ?? false)) {
      yield* mockAi.streamReply(
        history,
        persona: persona,
        creativeMode: creativeMode,
        onSources: onSources,
        onMeta: onMeta,
      );
      return;
    }

    final settingLang = languageCodeProvider?.call() ?? 'auto';
    final hasLangRule = persona != null && persona.contains('LANGUAGE RULE:');
    final langInstruction = hasLangRule
        ? ''
        : LanguageService.buildLanguageInstruction(
            settingCode: settingLang,
            latestUserInput: lastUserText,
          );
    final basePersona = (persona != null && persona.isNotEmpty) ? persona : 'Executive Advisor';
    final effectivePersona =
        langInstruction.isEmpty ? basePersona : '$basePersona\n$langInstruction';

    final key = geminiApiKey.trim();
    if (key.isNotEmpty) {
      // Real Gemini direct path — never silently switch engines on errors
      final gemini = GeminiAiProvider(apiKey: key);
      await for (final chunk in gemini.streamReply(
        history,
        persona: effectivePersona,
        creativeMode: creativeMode,
        onSources: onSources,
        onMeta: onMeta,
      )) {
        yield chunk;
      }
      return;
    }

    // Explicit offline / no-key fallback mode
    if (isOfflineChecker?.call() == true) {
      yield* mockAi.streamReply(
        history,
        persona: persona,
        creativeMode: creativeMode,
        onSources: onSources,
        onMeta: onMeta,
      );
      return;
    }

    try {
      await for (final chunk in _pollinationsAi.streamReply(
        history,
        persona: effectivePersona,
        creativeMode: creativeMode,
        onSources: onSources,
        onMeta: onMeta,
      )) {
        yield chunk;
      }
    } on AiProviderException {
      rethrow;
    } catch (e) {
      throw AiSystemPrompt.classifyError(e, providerName: 'Pollinations Fallback AI');
    }
  }

  @override
  Future<String> generateTitle(List<ChatMessage> history) async {
    final firstUserText = history.where((m) => m.role == MessageRole.user).firstOrNull?.text ?? '';
    if (DocumentLibraryController.isGroundedPrompt(firstUserText) &&
        !(allowCloudForDocumentsChecker?.call() ?? false)) {
      return mockAi.generateTitle(history);
    }

    final key = geminiApiKey.trim();
    if (key.isNotEmpty) {
      try {
        final geminiTitle = await GeminiAiProvider(apiKey: key).generateTitle(history);
        if (geminiTitle.trim().isNotEmpty) {
          return geminiTitle.trim();
        }
      } catch (_) {}
    }

    if (isOfflineChecker?.call() != true) {
      try {
        final polyTitle = await _pollinationsAi.generateTitle(history);
        if (polyTitle.trim().isNotEmpty) {
          return polyTitle.trim();
        }
      } catch (_) {}
    }

    return mockAi.generateTitle(history);
  }

  @override
  Future<List<String>> generateFollowUps(
    List<ChatMessage> history, {
    String? languageCode,
  }) async {
    final lastUserText = history.where((m) => m.isUser).lastOrNull?.text ?? '';
    final effectiveLang = languageCode ?? languageCodeProvider?.call();
    if (DocumentLibraryController.isGroundedPrompt(lastUserText) &&
        !(allowCloudForDocumentsChecker?.call() ?? false)) {
      return mockAi.generateFollowUps(history, languageCode: effectiveLang);
    }

    final key = geminiApiKey.trim();
    if (key.isNotEmpty) {
      try {
        final items = await GeminiAiProvider(apiKey: key)
            .generateFollowUps(history, languageCode: effectiveLang);
        if (items.isNotEmpty) return items;
      } catch (_) {}
    }

    if (isOfflineChecker?.call() != true) {
      try {
        final items = await _pollinationsAi
            .generateFollowUps(history, languageCode: effectiveLang);
        if (items.isNotEmpty) return items;
      } catch (_) {}
    }

    return mockAi.generateFollowUps(history, languageCode: effectiveLang);
  }
}

/// The global Riverpod provider that vends an [AiProvider] instance.
final aiProviderProvider = Provider<AiProvider>((ref) {
  final memoryService = ref.watch(memoryServiceProvider);
  final useMock = ref.watch(settingsControllerProvider.select((s) => s.useMockAi || s.aiBrain == 'mock'));
  final mockAi = ref.watch(mockAiProvider);

  // Explicit mock mode when requested via build flag or developer settings
  if (kForceMockAi || useMock) {
    return mockAi;
  }

  final geminiKey = ref.watch(settingsControllerProvider.select((s) => s.geminiApiKey));
  final rawBackendUrl = ref.watch(settingsControllerProvider.select((s) => s.backendUrl));
  final backendUrl = AppBackendConfig.resolveEffectiveUrl(rawBackendUrl);
  final aiBrain = ref.watch(settingsControllerProvider.select((s) => s.aiBrain));
  final isBackendOfflineDemo = ref.watch(
    backendHealthProvider.select((h) => h.isOfflineDemo),
  );

  // Keep singleton ImageGeneratorService synchronized with active backend URL
  ImageGeneratorService.setBackendUrl(backendUrl);

  final effectiveGeminiKey = geminiKey.isNotEmpty ? geminiKey : kEnvGeminiKey;

  final fallback = SmartSovereignFallbackAiProvider(
    geminiApiKey: effectiveGeminiKey,
    mockAi: mockAi,
    languageCodeProvider: () => ref.read(settingsControllerProvider).language,
    isOfflineChecker: () {
      try {
        return ref.read(connectivityProvider).isOffline;
      } catch (_) {
        return false;
      }
    },
    allowCloudForDocumentsChecker: () {
      try {
        return ref.read(settingsControllerProvider).allowCloudAiForDocuments;
      } catch (_) {
        return false;
      }
    },
  );

  if (effectiveGeminiKey.isNotEmpty && (aiBrain == 'gemini' || aiBrain.isEmpty)) {
    return fallback;
  }

  return ProxyAiProvider(
    baseUrl: backendUrl,
    memoryService: memoryService,
    fallbackProvider: fallback,
    useMemoriesChecker: () => ref.read(settingsControllerProvider).useMemoriesInReplies,
    dailyCapChecker: () => ref.read(settingsControllerProvider.notifier).canSendDailyMessage(),
    allowCloudForDocumentsChecker: () =>
        ref.read(settingsControllerProvider).allowCloudAiForDocuments,
    onMessageSent: () => ref.read(settingsControllerProvider.notifier).incrementDailyMessageCount(),
    forceFallback: isBackendOfflineDemo || backendUrl.isEmpty,
  );
});

/// Dedicated provider for the MockAiProvider for testing and explicit offline fallback.
final mockAiProvider = Provider<MockAiProvider>((ref) {
  final memoryService = ref.watch(memoryServiceProvider);
  return MockAiProvider(
    memoryService: memoryService,
    languageCodeProvider: () => ref.read(settingsControllerProvider).language,
  );
});
