import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:hitech/core/localization/language_service.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';

class VoiceState {
  final bool isListening;
  final bool isSpeaking;
  final double currentAmplitude; // 0.0 to 1.0 for visual orb & equalizer bars
  final String activeTranscript;
  final String? errorMessage;
  final bool isSpeechSupported;
  final String? unsupportedMessage;
  final String activeLocale;

  const VoiceState({
    this.isListening = false,
    this.isSpeaking = false,
    this.currentAmplitude = 0.0,
    this.activeTranscript = '',
    this.errorMessage,
    this.isSpeechSupported = true,
    this.unsupportedMessage,
    this.activeLocale = 'en-IN',
  });

  VoiceState copyWith({
    bool? isListening,
    bool? isSpeaking,
    double? currentAmplitude,
    String? activeTranscript,
    String? errorMessage,
    bool clearError = false,
    bool? isSpeechSupported,
    String? unsupportedMessage,
    bool clearUnsupported = false,
    String? activeLocale,
  }) {
    return VoiceState(
      isListening: isListening ?? this.isListening,
      isSpeaking: isSpeaking ?? this.isSpeaking,
      currentAmplitude: currentAmplitude ?? this.currentAmplitude,
      activeTranscript: activeTranscript ?? this.activeTranscript,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isSpeechSupported: isSpeechSupported ?? this.isSpeechSupported,
      unsupportedMessage:
          clearUnsupported ? null : (unsupportedMessage ?? this.unsupportedMessage),
      activeLocale: activeLocale ?? this.activeLocale,
    );
  }
}

final voiceServiceProvider =
    StateNotifierProvider<VoiceService, VoiceState>((ref) {
  final settings = ref.watch(settingsControllerProvider);
  return VoiceService(
    backendUrl: settings.backendUrl,
    languageSettingCode: settings.language,
    speechRate: settings.speechRate,
  );
});

/// Cross-platform Speech-to-Text (`speech_to_text`) & Text-to-Speech (`flutter_tts`) service
/// supporting English, Hindi (`hi-IN`), and Hinglish (`en-IN`), with clear unsupported checks.
class VoiceService extends StateNotifier<VoiceState> {
  final String backendUrl;
  final String languageSettingCode;
  final double speechRate;

  final SpeechToText _stt = SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _sttInitialized = false;
  bool _ttsInitialized = false;
  Timer? _amplitudeTimer;
  Timer? _speechTimeoutTimer;
  VoidCallback? _pendingOnDone;

  VoiceService({
    this.backendUrl = 'http://localhost:8000',
    this.languageSettingCode = 'auto',
    this.speechRate = 1.0,
  }) : super(
          VoiceState(
            activeLocale: LanguageService.resolveSpeechLocale(
              settingCode: languageSettingCode,
            ),
          ),
        );

  /// Checks device/browser STT capability cleanly and records clear message if unavailable.
  Future<bool> checkAvailability() async {
    try {
      if (_sttInitialized && _stt.isAvailable) {
        if (mounted) {
          state = state.copyWith(isSpeechSupported: true, clearUnsupported: true);
        }
        return true;
      }

      final available = await _stt.initialize(
        onStatus: _handleSttStatus,
        onError: _handleSttError,
      );
      _sttInitialized = available;

      if (!available) {
        if (mounted) {
          state = state.copyWith(
            isSpeechSupported: false,
            isListening: false,
            unsupportedMessage:
                'Speech recognition is not supported on this browser or device (or microphone permission was denied). Use Chrome/Edge/mobile or type your command below.',
          );
        }
        return false;
      }

      if (mounted) {
        state = state.copyWith(isSpeechSupported: true, clearUnsupported: true);
      }
      return true;
    } catch (e) {
      if (mounted) {
        state = state.copyWith(
          isSpeechSupported: false,
          isListening: false,
          unsupportedMessage:
              'Speech recognition is unavailable on this platform ($e). Type or pick a voice command below.',
        );
      }
      return false;
    }
  }

  /// Starts microphone speech recognition with locale (`hi-IN`, `en-IN`, `en-US`).
  Future<void> startListening({
    required void Function(String text) onTranscript,
    void Function(String finalText)? onFinalResult,
    String? localeOverride,
  }) async {
    await stopSpeaking();

    final localeId = localeOverride ??
        LanguageService.resolveSpeechLocale(settingCode: languageSettingCode);

    if (mounted) {
      state = state.copyWith(
        activeLocale: localeId,
        activeTranscript: '',
        clearError: true,
      );
    }

    final available = await checkAvailability();
    if (!available) return;

    try {
      if (mounted) {
        state = state.copyWith(
          isListening: true,
          currentAmplitude: 0.35,
          clearError: true,
          clearUnsupported: true,
        );
      }
      _startVisualAmplitudeLoop();

      await _stt.listen(
        onResult: (SpeechRecognitionResult result) {
          final words = result.recognizedWords.trim();
          if (!mounted) return;
          if (words.isNotEmpty) {
            state = state.copyWith(activeTranscript: words);
            onTranscript(words);
          }
          if (result.finalResult) {
            stopListening();
            if (words.isNotEmpty) {
              onFinalResult?.call(words);
            }
          }
        },
        onSoundLevelChange: (level) {
          if (!mounted || !state.isListening) return;
          final normalized = ((level + 2.0) / 12.0).clamp(0.15, 1.0);
          state = state.copyWith(currentAmplitude: normalized);
        },
        listenOptions: SpeechListenOptions(
          listenMode: ListenMode.dictation,
          partialResults: true,
          cancelOnError: false,
          localeId: localeId,
          listenFor: const Duration(seconds: 35),
          pauseFor: const Duration(seconds: 4),
        ),
      );
    } catch (e) {
      if (mounted) {
        state = state.copyWith(
          isListening: false,
          currentAmplitude: 0.0,
          isSpeechSupported: false,
          unsupportedMessage:
              'Microphone capture could not start on this platform. You can still type or tap a voice command chip below.',
        );
      }
      _amplitudeTimer?.cancel();
    }
  }

  /// Stops microphone listening immediately.
  Future<void> stopListening() async {
    _amplitudeTimer?.cancel();
    try {
      if (_sttInitialized && _stt.isListening) {
        await _stt.stop();
      }
    } catch (_) {}
    if (mounted) {
      state = state.copyWith(
        isListening: false,
        currentAmplitude: 0.0,
      );
    }
  }

  /// Speaks [text] aloud using `flutter_tts` in the selected / detected language (`hi-IN` or `en-IN` / `en-US`).
  Future<void> speak(
    String text, {
    String? localeOverride,
    double? rateOverride,
    VoidCallback? onDone,
  }) async {
    final clean = text
        .replaceAll(RegExp(r'[#*`>_]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (clean.isEmpty) {
      onDone?.call();
      return;
    }

    await stopSpeaking();
    _pendingOnDone = onDone;

    final targetLocale = localeOverride ??
        LanguageService.resolveSpeechLocale(
          settingCode: languageSettingCode,
          sampleText: clean,
        );
    final effectiveRate = (rateOverride ?? speechRate).clamp(0.4, 1.6);

    if (mounted) {
      state = state.copyWith(
        isSpeaking: true,
        activeLocale: targetLocale,
        clearError: true,
      );
    }
    _startVisualAmplitudeLoop();

    try {
      if (!_ttsInitialized) {
        _tts.setCompletionHandler(() {
          _completeSpeaking();
        });
        _tts.setCancelHandler(() {
          _completeSpeaking();
        });
        _tts.setErrorHandler((msg) {
          _completeSpeaking();
        });
        _ttsInitialized = true;
      }

      await _tts.setLanguage(targetLocale);
      // flutter_tts takes 0.0..1.0 natively (with 0.5 ~ normal on some engines, 1.0 on web)
      final pluginRate = kIsWeb
          ? effectiveRate.clamp(0.6, 1.8)
          : (effectiveRate * 0.5).clamp(0.3, 0.95);
      await _tts.setSpeechRate(pluginRate);
      await _tts.setPitch(1.0);
      await _tts.speak(clean);

      // Safety watchdog in case platform engine drops completion callback
      final words = clean.split(RegExp(r'\s+')).length;
      final timeoutMs = math.max(3000, ((words * 650) / effectiveRate).round());
      _speechTimeoutTimer?.cancel();
      _speechTimeoutTimer = Timer(Duration(milliseconds: timeoutMs), _completeSpeaking);
    } catch (e) {
      debugPrint('[VoiceService] TTS fallback timing only: $e');
      final words = clean.split(RegExp(r'\s+')).length;
      final durationMs = math.max(1200, ((words * 280) / effectiveRate).round());
      _speechTimeoutTimer?.cancel();
      _speechTimeoutTimer = Timer(Duration(milliseconds: durationMs), _completeSpeaking);
    }
  }

  /// Interrupts speaking immediately (Stop button).
  Future<void> stopSpeaking() async {
    _speechTimeoutTimer?.cancel();
    _speechTimeoutTimer = null;
    _amplitudeTimer?.cancel();
    _pendingOnDone = null;
    if (_ttsInitialized || state.isSpeaking) {
      try {
        await _tts.stop();
      } catch (_) {}
    }
    if (mounted) {
      state = state.copyWith(
        isSpeaking: false,
        currentAmplitude: 0.0,
      );
    }
  }

  Future<void> stopAll() async {
    await stopListening();
    await stopSpeaking();
  }

  void _completeSpeaking() {
    _speechTimeoutTimer?.cancel();
    _speechTimeoutTimer = null;
    _amplitudeTimer?.cancel();
    final cb = _pendingOnDone;
    _pendingOnDone = null;
    if (mounted) {
      state = state.copyWith(
        isSpeaking: false,
        currentAmplitude: 0.0,
      );
    }
    cb?.call();
  }

  void _handleSttStatus(String status) {
    if (!mounted) return;
    if (status == 'done' || status == 'notListening') {
      _amplitudeTimer?.cancel();
      state = state.copyWith(
        isListening: false,
        currentAmplitude: 0.0,
      );
    }
  }

  void _handleSttError(SpeechRecognitionError error) {
    if (!mounted) return;
    _amplitudeTimer?.cancel();
    final msg = error.errorMsg;
    final unsupported = msg.contains('permission') ||
        msg.contains('not_available') ||
        msg.contains('language');
    state = state.copyWith(
      isListening: false,
      currentAmplitude: 0.0,
      isSpeechSupported: !unsupported ? state.isSpeechSupported : false,
      errorMessage: 'Voice recognition issue: $msg',
    );
  }

  void _startVisualAmplitudeLoop() {
    _amplitudeTimer?.cancel();
    final rng = math.Random();
    _amplitudeTimer = Timer.periodic(const Duration(milliseconds: 90), (t) {
      if (!mounted || (!state.isListening && !state.isSpeaking)) {
        t.cancel();
        if (mounted) {
          state = state.copyWith(currentAmplitude: 0.0);
        }
        return;
      }
      // Subtle floor pulse while real onSoundLevelChange overrides dynamically
      if (state.isSpeaking) {
        state = state.copyWith(currentAmplitude: 0.25 + rng.nextDouble() * 0.65);
      }
    });
  }

  @override
  void dispose() {
    _amplitudeTimer?.cancel();
    _speechTimeoutTimer?.cancel();
    _tts.stop().catchError((_) {});
    _stt.cancel().catchError((_) {});
    super.dispose();
  }
}
