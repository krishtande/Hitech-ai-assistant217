import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';

@JS('SpeechSynthesisUtterance')
extension type _JSUtterance._(JSObject _) implements JSObject {
  external factory _JSUtterance(String text);
  external set rate(num value);
  external set pitch(num value);
  external set lang(String value);
  external set onend(JSFunction? callback);
  external set onerror(JSFunction? callback);
}

/// Browser Web SpeechSynthesis engine using Dart JS Interop.
class BriefingSpeechEngine {
  Timer? _fallbackTimer;
  bool _isSpeaking = false;

  bool get isWebSpeechAvailable => globalContext.has('speechSynthesis');
  bool get isSpeaking => _isSpeaking;

  Future<bool> speak(
    String text, {
    double rate = 1.0,
    VoidCallback? onEnd,
  }) async {
    stop();
    if (text.trim().isEmpty) return false;

    _isSpeaking = true;
    try {
      if (isWebSpeechAvailable) {
        final synth = globalContext['speechSynthesis'] as JSObject?;
        if (synth != null) {
          synth.callMethod('cancel'.toJS);
          final utterance = _JSUtterance(text);
          utterance.rate = rate.clamp(0.6, 2.0);
          utterance.pitch = 1.0;
          utterance.lang = 'en-US';
          utterance.onend = ((JSAny? _) {
            _fallbackTimer?.cancel();
            _isSpeaking = false;
            onEnd?.call();
          }).toJS;
          utterance.onerror = ((JSAny? _) {
            _fallbackTimer?.cancel();
            _isSpeaking = false;
            onEnd?.call();
          }).toJS;
          synth.callMethod('speak'.toJS, utterance);

          // Safety timer if headless browser suppresses speech callbacks
          final words = text.trim().split(RegExp(r'\s+')).length;
          final safetyMs = math.max(4000, ((words * 550) / rate).round());
          _fallbackTimer = Timer(Duration(milliseconds: safetyMs), () {
            if (_isSpeaking) {
              _isSpeaking = false;
              onEnd?.call();
            }
          });
          return true;
        }
      }
    } catch (_) {
      // Fallback cleanly if SpeechSynthesis throws in sandboxed webviews
    }

    final words = text.trim().split(RegExp(r'\s+')).length;
    final ms = math.max(1500, ((words * 290) / rate).round());
    _fallbackTimer = Timer(Duration(milliseconds: ms), () {
      _isSpeaking = false;
      onEnd?.call();
    });
    return false;
  }

  void stop() {
    _fallbackTimer?.cancel();
    _fallbackTimer = null;
    _isSpeaking = false;
    try {
      if (isWebSpeechAvailable) {
        final synth = globalContext['speechSynthesis'] as JSObject?;
        synth?.callMethod('cancel'.toJS);
      }
    } catch (_) {}
  }
}

