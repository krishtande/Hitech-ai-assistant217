import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/core/ai/ai_provider_provider.dart';
import 'package:hitech/core/ai/models/ai_provider_config.dart';
import 'package:hitech/core/ai/services/api_key_vault_service.dart';
import 'package:hitech/core/config/app_backend_config.dart';
import 'package:hitech/core/constants/motion_helper.dart';
import 'package:hitech/core/desktop/desktop_service.dart';
import 'package:hitech/data/repositories/conversation_repository.dart';
import 'package:hitech/features/chat/state/chat_controller.dart';
import 'package:hitech/features/chat/state/conversation_list_controller.dart';
import 'package:hitech/features/memory/state/memory_controller.dart';
import 'package:hitech/features/settings/state/settings_state.dart';
import 'package:hitech/features/vault/state/vault_controller.dart';

final settingsControllerProvider =
    StateNotifierProvider<SettingsController, SettingsState>((ref) {
  final repo = ref.watch(conversationRepositoryProvider);
  return SettingsController(ref, repo);
});

class SettingsController extends StateNotifier<SettingsState> {
  static const String _kKeyLanguage = 'hitech_settings_language';
  static const String _kKeyAccent = 'hitech_settings_accent';
  static const String _kKeyVoice = 'hitech_settings_voice';
  static const String _kKeySpeechRate = 'hitech_settings_speech_rate';
  static const String _kKeyPersona = 'hitech_settings_persona';
  static const String _kKeyUserName = 'hitech_settings_user_name';
  static const String _kKeySimulateError = 'hitech_settings_simulate_error';
  static const String _kKeyAutoLock = 'hitech_settings_auto_lock';
  static const String _kKeyAutoLockSeconds = 'hitech_settings_auto_lock_seconds';
  static const String _kKeyBiometricUnlock = 'hitech_settings_biometric_unlock';
  static const String _kKeyAppLockEnabled = 'hitech_settings_app_lock_enabled';
  static const String _kKeyOnboardingSeen = 'hitech_onboarding_seen_v1';
  static const String _kKeyReduceMotion = 'hitech_reduce_motion_v1';
  static const String _kKeyCloseToTray = 'hitech_settings_close_to_tray';
  static const String _kKeyLaunchAtStartup = 'hitech_settings_launch_at_startup';
  static const String _kKeyHotkey = 'hitech_settings_hotkey';
  static const String _kKeyAmbientGlow = 'hitech_settings_ambient_glow';
  static const String _kKeyUseMemories = 'hitech_settings_use_memories';
  static const String _kKeyDailyCap = 'hitech_settings_daily_cap';
  static const String _kKeyDailyCount = 'hitech_settings_daily_count';
  static const String _kKeyDailyDate = 'hitech_settings_daily_date';
  static const String _kKeyUseMockAi = 'hitech_settings_use_mock_ai';
  static const String _kKeyBackendUrl = 'hitech_settings_backend_url';
  static const String _kKeyAiBrain = 'hitech_settings_ai_brain';
  static const String _kKeyChatMode = 'hitech_settings_chat_mode';
  static const String _kKeyGeminiApiKey = 'hitech_gemini_api_key';
  static const String _kKeyEnableDocQa = 'hitech_settings_enable_doc_qa';
  static const String _kKeyAllowCloudAiDocs = 'hitech_settings_allow_cloud_ai_for_documents';
  static const String _kKeyEnableSmartTools = 'hitech_settings_enable_smart_tools';
  static const String _kKeyEnableUniversalCapture = 'hitech_settings_enable_universal_capture';
  static const String _kKeyEnableScreenAwareHelp = 'hitech_settings_enable_screen_aware_help';

  final Ref _ref;
  final ConversationRepository _repo;
  bool _geminiKeyMutated = false;
  bool _backendUrlMutated = false;

  SettingsController(this._ref, this._repo)
      : super(SettingsState(
          language: 'auto',
          backendUrl: AppBackendConfig.defaultBackendUrl,
        )) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final language = prefs.getString(_kKeyLanguage) ?? 'auto';
      final accent = prefs.getDouble(_kKeyAccent) ?? 1.0;
      final voice = prefs.getString(_kKeyVoice) ?? 'Aura';
      final speechRate = prefs.getDouble(_kKeySpeechRate) ?? 1.0;
      final rawPersona = prefs.getString(_kKeyPersona) ?? 'Friendly Advisor';
      final persona = _normalizePersona(rawPersona);
      final userName = (prefs.getString(_kKeyUserName) ?? '').trim();
      final simulateError = prefs.getBool(_kKeySimulateError) ?? false;
      final legacyAutoLockMin = prefs.getInt(_kKeyAutoLock) ?? 1;
      final autoLockSec = prefs.getInt(_kKeyAutoLockSeconds) ?? (legacyAutoLockMin * 60);
      final autoLockMin = autoLockSec == 0 ? 0 : (autoLockSec / 60).ceil();
      final biometricUnlock = prefs.getBool(_kKeyBiometricUnlock) ?? true;
      final appLockEnabled = prefs.getBool(_kKeyAppLockEnabled) ?? false;
      final hasSeenOnboarding = prefs.getBool(_kKeyOnboardingSeen) ?? false;
      final reduceMotion = prefs.getBool(_kKeyReduceMotion) ?? false;
      final closeToTray = prefs.getBool(_kKeyCloseToTray) ?? false;
      final launchStartup = prefs.getBool(_kKeyLaunchAtStartup) ?? false;
      final hotkey = prefs.getString(_kKeyHotkey) ?? 'Control + Space';
      final ambientGlow = prefs.getBool(_kKeyAmbientGlow) ?? true;
      final useMemories = prefs.getBool(_kKeyUseMemories) ?? true;
      final dailyCap = prefs.getInt(_kKeyDailyCap) ?? 0;
      final useMockAi = prefs.getBool(_kKeyUseMockAi) ?? false;
      final storedBackendOverride = AppBackendConfig.normalizeAndValidateUrl(
        prefs.getString(_kKeyBackendUrl),
      );
      final backendUrl =
          AppBackendConfig.resolveEffectiveUrl(storedBackendOverride);
      final backendUrlOverride = storedBackendOverride != null &&
              backendUrl == storedBackendOverride
          ? storedBackendOverride
          : '';
      final aiBrain = prefs.getString(_kKeyAiBrain) ?? 'gemini';
      final rawChatMode = prefs.getString(_kKeyChatMode) ?? 'factual';
      final chatMode = rawChatMode == 'creative' ? 'creative' : 'factual';
      final legacyPlainKey = (prefs.getString(_kKeyGeminiApiKey) ?? '').trim();
      final enableDocQa = prefs.getBool(_kKeyEnableDocQa) ?? true;
      final allowCloudAiDocs = prefs.getBool(_kKeyAllowCloudAiDocs) ?? false;
      final enableSmartTools = prefs.getBool(_kKeyEnableSmartTools) ?? true;
      final enableUniversalCapture = prefs.getBool(_kKeyEnableUniversalCapture) ?? true;
      final enableScreenAwareHelp = prefs.getBool(_kKeyEnableScreenAwareHelp) ?? false;

      // Check daily counter date reset
      final todayStr = DateTime.now().toIso8601String().substring(0, 10);
      final storedDate = prefs.getString(_kKeyDailyDate) ?? todayStr;
      int dailyCount = prefs.getInt(_kKeyDailyCount) ?? 0;
      if (storedDate != todayStr) {
        dailyCount = 0;
        await prefs.setString(_kKeyDailyDate, todayStr);
        await prefs.setInt(_kKeyDailyCount, 0);
      }

      // Sync mock AI provider error flag
      try {
        final mockAi = _ref.read(mockAiProvider);
        mockAi.forceError = simulateError;
      } catch (_) {}

      // Sync vault auto lock, biometrics & reduce motion
      try {
        final vaultNotifier = _ref.read(vaultControllerProvider.notifier);
        vaultNotifier.setAutoLockSeconds(autoLockSec);
        vaultNotifier.setBiometricsEnabled(biometricUnlock);
      } catch (_) {}
      try {
        _ref.read(reduceMotionProvider.notifier).state = reduceMotion;
      } catch (_) {}

      if (!mounted) return;
      state = state.copyWith(
        language: language,
        accentIntensity: accent,
        selectedVoice: voice,
        speechRate: speechRate,
        selectedPersona: persona,
        userName: userName,
        simulateAiError: simulateError,
        autoLockMinutes: autoLockMin,
        autoLockSeconds: autoLockSec,
        biometricUnlockEnabled: biometricUnlock,
        appLockEnabled: appLockEnabled,
        hasSeenOnboarding: hasSeenOnboarding,
        reduceMotion: reduceMotion,
        isLoaded: true,
        closeToTray: closeToTray,
        launchAtStartup: launchStartup,
        quickAskHotkey: hotkey,
        ambientGlowEnabled: ambientGlow,
        useMemoriesInReplies: useMemories,
        dailyMessageCap: dailyCap,
        dailyMessageCount: dailyCount,
        useMockAi: useMockAi,
        backendUrl: _backendUrlMutated ? state.backendUrl : backendUrl,
        backendUrlOverride:
            _backendUrlMutated ? state.backendUrlOverride : backendUrlOverride,
        aiBrain: aiBrain,
        chatMode: chatMode,
        geminiApiKey: legacyPlainKey,
        enableDocumentQa: enableDocQa,
        allowCloudAiForDocuments: allowCloudAiDocs,
        enableSmartTools: enableSmartTools,
        enableUniversalCapture: enableUniversalCapture,
        enableScreenAwareHelp: enableScreenAwareHelp,
      );

      // Load/migrate encrypted Gemini key after synchronous prefs state commit
      await _loadOrMigrateEncryptedGeminiKey(prefs, legacyPlainKey);
    } catch (_) {
      if (mounted) {
        state = state.copyWith(isLoaded: true);
      }
    }
  }

  Future<void> _loadOrMigrateEncryptedGeminiKey(
    SharedPreferences prefs,
    String legacyPlainKey,
  ) async {
    try {
      final keyVault = _ref.read(apiKeyVaultServiceProvider);
      if (legacyPlainKey.isNotEmpty) {
        await keyVault.storeApiKey(AiProviderType.gemini, legacyPlainKey);
        await prefs.remove(_kKeyGeminiApiKey);
        return;
      }
      final encryptedKey = (await keyVault.getApiKey(AiProviderType.gemini)) ?? '';
      if (mounted && !_geminiKeyMutated && encryptedKey != state.geminiApiKey) {
        state = state.copyWith(geminiApiKey: encryptedKey);
      }
    } catch (_) {}
  }

  Future<void> setLanguage(String lang) async {
    state = state.copyWith(language: lang);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kKeyLanguage, lang);
    } catch (_) {}
  }

  Future<void> setAccentIntensity(double val) async {
    state = state.copyWith(accentIntensity: val);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_kKeyAccent, val);
    } catch (_) {}
  }

  Future<void> setSelectedVoice(String voice) async {
    state = state.copyWith(selectedVoice: voice);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kKeyVoice, voice);
    } catch (_) {}
  }

  Future<void> setSpeechRate(double rate) async {
    state = state.copyWith(speechRate: rate);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_kKeySpeechRate, rate);
    } catch (_) {}
  }

  static String _normalizePersona(String raw) {
    final trimmed = raw.trim();
    if (trimmed == 'Executive Advisor' || trimmed.isEmpty) return 'Friendly Advisor';
    if (trimmed == 'Concise Operator') return 'Concise Helper';
    return trimmed;
  }

  Future<void> setSelectedPersona(String persona) async {
    state = state.copyWith(selectedPersona: persona);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kKeyPersona, persona);
    } catch (_) {}
  }

  Future<void> setUserName(String name) async {
    final cleaned = name.trim();
    state = state.copyWith(userName: cleaned);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kKeyUserName, cleaned);
    } catch (_) {}
  }

  Future<void> setChatMode(String mode) async {
    final normalized = mode.trim().toLowerCase() == 'creative' ? 'creative' : 'factual';
    state = state.copyWith(chatMode: normalized);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kKeyChatMode, normalized);
    } catch (_) {}
  }

  Future<void> toggleSimulateAiError(bool value) async {
    state = state.copyWith(simulateAiError: value);
    try {
      final mockAi = _ref.read(mockAiProvider);
      mockAi.forceError = value;
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kKeySimulateError, value);
    } catch (_) {}
  }

  Future<void> setAutoLockMinutes(int minutes) async {
    final seconds = minutes <= 0 ? 0 : minutes * 60;
    state = state.copyWith(
      autoLockMinutes: minutes,
      autoLockSeconds: seconds,
    );
    try {
      _ref.read(vaultControllerProvider.notifier).setAutoLockSeconds(seconds);
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_kKeyAutoLock, minutes);
      await prefs.setInt(_kKeyAutoLockSeconds, seconds);
    } catch (_) {}
  }

  /// Sets unified Vault & App auto-lock timeout in seconds:
  /// `0` = Immediately, `30` = 30 sec, `60` = 1 min, `300` = 5 min.
  Future<void> setAutoLockSeconds(int seconds) async {
    final safeSeconds = seconds < 0 ? 0 : seconds;
    final minutes = safeSeconds == 0 ? 0 : (safeSeconds / 60).ceil();
    state = state.copyWith(
      autoLockSeconds: safeSeconds,
      autoLockMinutes: minutes,
    );
    try {
      _ref.read(vaultControllerProvider.notifier).setAutoLockSeconds(safeSeconds);
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_kKeyAutoLockSeconds, safeSeconds);
      await prefs.setInt(_kKeyAutoLock, minutes);
    } catch (_) {}
  }

  Future<void> toggleBiometricUnlock(bool value) async {
    state = state.copyWith(biometricUnlockEnabled: value);
    try {
      _ref.read(vaultControllerProvider.notifier).setBiometricsEnabled(value);
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kKeyBiometricUnlock, value);
    } catch (_) {}
  }

  Future<void> toggleAppLockEnabled(bool value) async {
    state = state.copyWith(appLockEnabled: value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kKeyAppLockEnabled, value);
    } catch (_) {}
  }

  Future<void> completeOnboarding() async {
    state = state.copyWith(hasSeenOnboarding: true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kKeyOnboardingSeen, true);
    } catch (_) {}
  }

  Future<void> resetOnboarding() async {
    state = state.copyWith(hasSeenOnboarding: false);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kKeyOnboardingSeen, false);
    } catch (_) {}
  }

  Future<void> toggleReduceMotion(bool value) async {
    state = state.copyWith(reduceMotion: value);
    try {
      _ref.read(reduceMotionProvider.notifier).state = value;
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kKeyReduceMotion, value);
    } catch (_) {}
  }

  Future<void> toggleCloseToTray(bool value) async {
    state = state.copyWith(closeToTray: value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kKeyCloseToTray, value);
    } catch (_) {}
    try {
      DesktopService.instance.setCloseToTray(value);
    } catch (_) {}
  }

  Future<void> setCloseToTray(bool value) => toggleCloseToTray(value);

  Future<void> toggleLaunchAtStartup(bool value) async {
    state = state.copyWith(launchAtStartup: value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kKeyLaunchAtStartup, value);
    } catch (_) {}
    try {
      await DesktopService.instance.setLaunchAtStartupEnabled(value);
    } catch (_) {}
  }

  Future<void> setLaunchAtStartup(bool value) => toggleLaunchAtStartup(value);

  Future<void> setQuickAskHotkey(String hotkey) async {
    state = state.copyWith(quickAskHotkey: hotkey);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kKeyHotkey, hotkey);
    } catch (_) {}
  }

  Future<void> toggleAmbientGlow(bool value) async {
    state = state.copyWith(ambientGlowEnabled: value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kKeyAmbientGlow, value);
    } catch (_) {}
  }

  Future<void> setUseMemoriesInReplies(bool value) async {
    state = state.copyWith(useMemoriesInReplies: value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kKeyUseMemories, value);
    } catch (_) {}
  }

  Future<void> setDailyMessageCap(int cap) async {
    state = state.copyWith(dailyMessageCap: cap);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_kKeyDailyCap, cap);
    } catch (_) {}
  }

  bool canSendDailyMessage() {
    if (state.dailyMessageCap <= 0) return true;
    return state.dailyMessageCount < state.dailyMessageCap;
  }

  Future<void> incrementDailyMessageCount() async {
    final nextCount = state.dailyMessageCount + 1;
    state = state.copyWith(dailyMessageCount: nextCount);
    try {
      final prefs = await SharedPreferences.getInstance();
      final todayStr = DateTime.now().toIso8601String().substring(0, 10);
      await prefs.setString(_kKeyDailyDate, todayStr);
      await prefs.setInt(_kKeyDailyCount, nextCount);
    } catch (_) {}
  }

  Future<void> setUseMockAi(bool value) async {
    state = state.copyWith(useMockAi: value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kKeyUseMockAi, value);
    } catch (_) {}
  }

  /// Validates and persists an optional Settings override for the backend URL.
  /// Passing an empty string clears the override and reverts to [AppBackendConfig.defaultBackendUrl].
  /// Returns a validation error message if invalid, or `null` on success.
  Future<String?> setBackendUrl(String url) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty) {
      _backendUrlMutated = true;
      final fallback = AppBackendConfig.defaultBackendUrl;
      state = state.copyWith(
        backendUrl: fallback,
        backendUrlOverride: '',
      );
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_kKeyBackendUrl);
      } catch (_) {}
      return null;
    }

    final normalized = AppBackendConfig.normalizeAndValidateUrl(trimmed);
    if (normalized == null) {
      return AppBackendConfig.validateOverrideInput(trimmed);
    }

    _backendUrlMutated = true;
    state = state.copyWith(
      backendUrl: normalized,
      backendUrlOverride: normalized,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kKeyBackendUrl, normalized);
    } catch (_) {}
    return null;
  }

  Future<void> resetBackendUrlOverride() => setBackendUrl('');

  Future<void> setAiBrain(String brain) async {
    state = state.copyWith(aiBrain: brain);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kKeyAiBrain, brain);
    } catch (_) {}
  }

  Future<void> setGeminiApiKey(String key) async {
    _geminiKeyMutated = true;
    final cleanKey = key.trim();
    state = state.copyWith(geminiApiKey: cleanKey);
    try {
      final keyVault = _ref.read(apiKeyVaultServiceProvider);
      await keyVault.storeApiKey(AiProviderType.gemini, cleanKey);
      if (cleanKey.isNotEmpty) {
        await keyVault.setActiveProvider(AiProviderType.gemini);
      }
      // Ensure no legacy plaintext copy remains in SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kKeyGeminiApiKey);
    } catch (_) {}
  }

  Future<void> toggleEnableDocumentQa(bool value) async {
    state = state.copyWith(enableDocumentQa: value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kKeyEnableDocQa, value);
    } catch (_) {}
  }

  Future<void> toggleAllowCloudAiForDocuments(bool value) async {
    state = state.copyWith(allowCloudAiForDocuments: value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kKeyAllowCloudAiDocs, value);
    } catch (_) {}
  }

  Future<void> toggleEnableSmartTools(bool value) async {
    state = state.copyWith(enableSmartTools: value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kKeyEnableSmartTools, value);
    } catch (_) {}
  }

  Future<void> toggleEnableUniversalCapture(bool value) async {
    state = state.copyWith(enableUniversalCapture: value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kKeyEnableUniversalCapture, value);
    } catch (_) {}
  }

  Future<void> toggleEnableScreenAwareHelp(bool value) async {
    state = state.copyWith(enableScreenAwareHelp: value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kKeyEnableScreenAwareHelp, value);
    } catch (_) {}
  }

  Future<void> clearChatHistory() async {
    await _repo.clearAllChatHistory();
    _ref.read(chatControllerProvider.notifier).newChat();
    _ref.read(conversationListControllerProvider.notifier).clearSelection();
  }

  Future<String> exportDataAsJsonString() async {
    state = state.copyWith(isExporting: true);
    try {
      final data = await _repo.exportAllData();
      const encoder = JsonEncoder.withIndent('  ');
      return encoder.convert(data);
    } finally {
      state = state.copyWith(isExporting: false);
    }
  }

  Future<void> purgeAllApplicationData() async {
    state = state.copyWith(isPurging: true);
    try {
      await _repo.purgeAllData();
      _ref.read(chatControllerProvider.notifier).newChat();
      _ref.read(conversationListControllerProvider.notifier).clearSelection();
      _ref.read(memoryControllerProvider.notifier).clearAllMemories();
      await _ref.read(apiKeyVaultServiceProvider).removeApiKey(AiProviderType.gemini);
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      state = state.copyWith(geminiApiKey: '', userName: '');
    } finally {
      state = state.copyWith(isPurging: false);
    }
  }
}
