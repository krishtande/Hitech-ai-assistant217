class SettingsState {
  final String language; // 'en', 'hi', 'hinglish'
  final double accentIntensity; // 0.8 to 1.2
  final String selectedVoice; // 'Aura', 'Orion', 'Vesper'
  final double speechRate; // 0.75, 1.0, 1.25, 1.5
  final String selectedPersona; // 'Executive Advisor', 'Tech Strategist', 'Concise Operator'
  final bool simulateAiError;
  final int autoLockMinutes;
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
  final String aiBrain; // 'gemini' | 'ollama' | 'mock'
  final String geminiApiKey;
  final bool enableDocumentQa;
  final bool enableSmartTools;
  final bool enableUniversalCapture;
  final bool enableScreenAwareHelp;

  const SettingsState({
    this.language = 'en',
    this.accentIntensity = 1.0,
    this.selectedVoice = 'Aura',
    this.speechRate = 1.0,
    this.selectedPersona = 'Executive Advisor',
    this.simulateAiError = false,
    this.autoLockMinutes = 2,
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
    this.aiBrain = 'gemini',
    this.geminiApiKey = '',
    this.enableDocumentQa = true,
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
    bool? simulateAiError,
    int? autoLockMinutes,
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
    String? aiBrain,
    String? geminiApiKey,
    bool? enableDocumentQa,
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
      simulateAiError: simulateAiError ?? this.simulateAiError,
      autoLockMinutes: autoLockMinutes ?? this.autoLockMinutes,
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
      aiBrain: aiBrain ?? this.aiBrain,
      geminiApiKey: geminiApiKey ?? this.geminiApiKey,
      enableDocumentQa: enableDocumentQa ?? this.enableDocumentQa,
      enableSmartTools: enableSmartTools ?? this.enableSmartTools,
      enableUniversalCapture: enableUniversalCapture ?? this.enableUniversalCapture,
      enableScreenAwareHelp: enableScreenAwareHelp ?? this.enableScreenAwareHelp,
    );
  }
}
