class SettingsState {
  final String language; // 'en', 'hi', 'hinglish', 'auto'
  final double accentIntensity; // 0.8 to 1.2
  final String selectedVoice; // 'Aura', 'Orion', 'Vesper'
  final double speechRate; // 0.75, 1.0, 1.25, 1.5
  final String selectedPersona; // 'Friendly Advisor', 'Tech Strategist', 'Concise Helper'
  final String userName; // Optional user display name for personalized greetings
  final bool simulateAiError;
  final int autoLockMinutes;
  final int autoLockSeconds; // 0 = Immediately, 30 = 30 sec, 60 = 1 min, 300 = 5 min
  final bool biometricUnlockEnabled;
  final bool appLockEnabled;
  final bool hasSeenOnboarding;
  final bool reduceMotion;
  final bool isLoaded;
  final bool isExporting;
  final bool isPurging;
  final bool closeToTray;
  final bool launchAtStartup;
  final String quickAskHotkey; // e.g. 'Control + Space'
  final bool ambientGlowEnabled;
  final bool useMemoriesInReplies;
  final int dailyMessageCap;
  final int dailyMessageCount;
  final bool useMockAi;
  final String backendUrl;
  final String backendUrlOverride;
  final String aiBrain; // 'gemini' | 'ollama' | 'mock'
  final String chatMode; // 'factual' (0.4 temp) | 'creative' (0.8 temp)
  final String geminiApiKey;
  final bool enableDocumentQa;
  final bool allowCloudAiForDocuments;
  final bool enableSmartTools;
  final bool enableUniversalCapture;
  final bool enableScreenAwareHelp;

  const SettingsState({
    this.language = 'en',
    this.accentIntensity = 1.0,
    this.selectedVoice = 'Aura',
    this.speechRate = 1.0,
    this.selectedPersona = 'Friendly Advisor',
    this.userName = '',
    this.simulateAiError = false,
    this.autoLockMinutes = 1,
    this.autoLockSeconds = 60,
    this.biometricUnlockEnabled = true,
    this.appLockEnabled = false,
    this.hasSeenOnboarding = false,
    this.reduceMotion = false,
    this.isLoaded = false,
    this.isExporting = false,
    this.isPurging = false,
    this.closeToTray = false,
    this.launchAtStartup = false,
    this.quickAskHotkey = 'Control + Space',
    this.ambientGlowEnabled = true,
    this.useMemoriesInReplies = true,
    this.dailyMessageCap = 0,
    this.dailyMessageCount = 0,
    this.useMockAi = false,
    this.backendUrl = 'http://localhost:8000',
    this.backendUrlOverride = '',
    this.aiBrain = 'gemini',
    this.chatMode = 'factual',
    this.geminiApiKey = '',
    this.enableDocumentQa = true,
    this.allowCloudAiForDocuments = false,
    this.enableSmartTools = true,
    this.enableUniversalCapture = true,
    this.enableScreenAwareHelp = false,
  });

  SettingsState copyWith({
    String? language,
    double? accentIntensity,
    String? selectedVoice,
    double? speechRate,
    String? selectedPersona,
    String? userName,
    bool? simulateAiError,
    int? autoLockMinutes,
    int? autoLockSeconds,
    bool? biometricUnlockEnabled,
    bool? appLockEnabled,
    bool? hasSeenOnboarding,
    bool? reduceMotion,
    bool? isLoaded,
    bool? isExporting,
    bool? isPurging,
    bool? closeToTray,
    bool? launchAtStartup,
    String? quickAskHotkey,
    bool? ambientGlowEnabled,
    bool? useMemoriesInReplies,
    int? dailyMessageCap,
    int? dailyMessageCount,
    bool? useMockAi,
    String? backendUrl,
    String? backendUrlOverride,
    String? aiBrain,
    String? chatMode,
    String? geminiApiKey,
    bool? enableDocumentQa,
    bool? allowCloudAiForDocuments,
    bool? enableSmartTools,
    bool? enableUniversalCapture,
    bool? enableScreenAwareHelp,
  }) {
    return SettingsState(
      language: language ?? this.language,
      accentIntensity: accentIntensity ?? this.accentIntensity,
      selectedVoice: selectedVoice ?? this.selectedVoice,
      speechRate: speechRate ?? this.speechRate,
      selectedPersona: selectedPersona ?? this.selectedPersona,
      userName: userName ?? this.userName,
      simulateAiError: simulateAiError ?? this.simulateAiError,
      autoLockMinutes: autoLockMinutes ?? this.autoLockMinutes,
      autoLockSeconds: autoLockSeconds ?? this.autoLockSeconds,
      biometricUnlockEnabled: biometricUnlockEnabled ?? this.biometricUnlockEnabled,
      appLockEnabled: appLockEnabled ?? this.appLockEnabled,
      hasSeenOnboarding: hasSeenOnboarding ?? this.hasSeenOnboarding,
      reduceMotion: reduceMotion ?? this.reduceMotion,
      isLoaded: isLoaded ?? this.isLoaded,
      isExporting: isExporting ?? this.isExporting,
      isPurging: isPurging ?? this.isPurging,
      closeToTray: closeToTray ?? this.closeToTray,
      launchAtStartup: launchAtStartup ?? this.launchAtStartup,
      quickAskHotkey: quickAskHotkey ?? this.quickAskHotkey,
      ambientGlowEnabled: ambientGlowEnabled ?? this.ambientGlowEnabled,
      useMemoriesInReplies: useMemoriesInReplies ?? this.useMemoriesInReplies,
      dailyMessageCap: dailyMessageCap ?? this.dailyMessageCap,
      dailyMessageCount: dailyMessageCount ?? this.dailyMessageCount,
      useMockAi: useMockAi ?? this.useMockAi,
      backendUrl: backendUrl ?? this.backendUrl,
      backendUrlOverride: backendUrlOverride ?? this.backendUrlOverride,
      aiBrain: aiBrain ?? this.aiBrain,
      chatMode: chatMode ?? this.chatMode,
      geminiApiKey: geminiApiKey ?? this.geminiApiKey,
      enableDocumentQa: enableDocumentQa ?? this.enableDocumentQa,
      allowCloudAiForDocuments:
          allowCloudAiForDocuments ?? this.allowCloudAiForDocuments,
      enableSmartTools: enableSmartTools ?? this.enableSmartTools,
      enableUniversalCapture: enableUniversalCapture ?? this.enableUniversalCapture,
      enableScreenAwareHelp: enableScreenAwareHelp ?? this.enableScreenAwareHelp,
    );
  }
}
