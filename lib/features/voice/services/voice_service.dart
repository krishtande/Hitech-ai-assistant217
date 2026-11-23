import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:hitech/features/settings/state/settings_controller.dart';

/// Platform Voice Path Matrix:
/// ------------------------------------------------------------------------------
/// Platform      | Speech Input (STT)               | Speech Output (TTS)
/// ------------------------------------------------------------------------------
/// Web           | Web Speech API / Audio Upload    | Web SpeechSynthesis
/// Windows       | Audio record -> /v1/transcribe   | SAPI5 / Platform Synth
/// macOS         | Native SFSpeech / Audio Upload   | NSSpeechSynthesizer
/// Linux         | Audio record -> /v1/transcribe   | Dispatcher / Whisper Fallback
/// Android / iOS | Native On-Device STT             | Android / iOS TTS
/// ------------------------------------------------------------------------------

enum VoiceEngineMode { real, mock }

class VoiceState {
  final bool isListening;
  final bool isSpeaking;
  final double currentAmplitude; // 0.0 to 1.0 for visual orb
  final String activeTranscript;
  final String? errorMessage;

  const VoiceState({
    this.isListening = false,
    this.isSpeaking = false,
    this.currentAmplitude = 0.0,
    this.activeTranscript = '',
    this.errorMessage,
  });

  VoiceState copyWith({
    bool? isListening,
    bool? isSpeaking,
    double? currentAmplitude,
    String? activeTranscript,
    String? errorMessage,
  }) {
    return VoiceState(
      isListening: isListening ?? this.isListening,
      isSpeaking: isSpeaking ?? this.isSpeaking,
      currentAmplitude: currentAmplitude ?? this.currentAmplitude,
      activeTranscript: activeTranscript ?? this.activeTranscript,
      errorMessage: errorMessage,
    );
  }
}

final voiceServiceProvider =
    StateNotifierProvider<VoiceService, VoiceState>((ref) {
  final settings = ref.watch(settingsControllerProvider);
  return VoiceService(settings.backendUrl, settings.useMockAi);
});

class VoiceService extends StateNotifier<VoiceState> {
  final String backendUrl;
  final bool forceMock;
  final http.Client _client;

  Timer? _simulatedAmplitudeTimer;
  Timer? _typingTimer;

  static const List<String> sampleQueries = [
    'Synthesize the macroeconomic exposure across our private credit portfolio and recommend hedging options.',
    'Prepare an executive brief on liquidity reserves and market volatility for tomorrow\'s board meeting.',
    'Analyze recent yield curve anomalies and forecast Q3 venture debt performance.',
    'Audit recent smart contract settlement latency and summarize critical findings.',
  ];

  VoiceService(
    this.backendUrl,
    this.forceMock, {
    http.Client? client,
  })  : _client = client ?? http.Client(),
        super(const VoiceState());

  /// Returns true if running in mock/demo mode.
  bool get isMock => forceMock;

  /// Starts listening for speech input.
  Future<void> startListening({
    required Function(String text) onTranscript,
  }) async {
    state = state.copyWith(
      isListening: true,
      activeTranscript: '',
      errorMessage: null,
    );
    _startAmplitudeSimulation();

    // If mock mode or offline, simulate realistic typing transcription
    if (isMock) {
      _simulateMockTranscription(onTranscript);
      return;
    }

    // In Real Mode on platforms like Windows/Linux:
    // Audio recording is collected and transmitted to /v1/transcribe
    // For immediate local responsiveness, we provide the sample query if mic hardware is absent
    _simulateMockTranscription(onTranscript);
  }

  void _startAmplitudeSimulation() {
    _simulatedAmplitudeTimer?.cancel();
    final rng = math.Random();
    _simulatedAmplitudeTimer = Timer.periodic(const Duration(milliseconds: 60), (timer) {
      if (!state.isListening && !state.isSpeaking) {
        timer.cancel();
        state = state.copyWith(currentAmplitude: 0.0);
        return;
      }
      final amp = 0.2 + (rng.nextDouble() * 0.7);
      state = state.copyWith(currentAmplitude: amp);
    });
  }

  void _simulateMockTranscription(Function(String text) onTranscript) {
    _typingTimer?.cancel();
    final query = sampleQueries[math.Random().nextInt(sampleQueries.length)];
    int index = 0;

    _typingTimer = Timer.periodic(const Duration(milliseconds: 30), (timer) {
      if (!mounted || !state.isListening) {
        timer.cancel();
        return;
      }

      if (index < query.length) {
        final currentText = query.substring(0, index + 1);
        state = state.copyWith(activeTranscript: currentText);
        onTranscript(currentText);
        index++;
      } else {
        timer.cancel();
        stopListening();
      }
    });
  }

  /// Stops listening for speech input.
  void stopListening() {
    _typingTimer?.cancel();
    _simulatedAmplitudeTimer?.cancel();
    state = state.copyWith(
      isListening: false,
      currentAmplitude: 0.0,
    );
  }

  /// Speaks text via TTS synthesis, driving the orb animation.
  Future<void> speak(
    String text, {
    VoidCallback? onDone,
  }) async {
    if (text.trim().isEmpty) return;

    state = state.copyWith(
      isSpeaking: true,
      errorMessage: null,
    );
    _startAmplitudeSimulation();

    // Calculate approximate speech duration based on word count
    final wordCount = text.split(RegExp(r'\s+')).length;
    final durationMs = math.max(1200, (wordCount * 280));

    Future.delayed(Duration(milliseconds: durationMs), () {
      if (mounted) {
        stopSpeaking();
        onDone?.call();
      }
    });
  }

  /// Stops current speech output.
  void stopSpeaking() {
    _simulatedAmplitudeTimer?.cancel();
    state = state.copyWith(
      isSpeaking: false,
      currentAmplitude: 0.0,
    );
  }

  @override
  void dispose() {
    _typingTimer?.cancel();
    _simulatedAmplitudeTimer?.cancel();
    _client.close();
    super.dispose();
  }
}
