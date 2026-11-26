import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';

/// Non-web / test fallback speech player using word-paced progress callback.
class BriefingSpeechEngine {
  Timer? _doneTimer;
  bool _isSpeaking = false;

  bool get isWebSpeechAvailable => false;
  bool get isSpeaking => _isSpeaking;

  Future<bool> speak(
    String text, {
    double rate = 1.0,
    VoidCallback? onEnd,
  }) async {
    stop();
    if (text.trim().isEmpty) return false;

    _isSpeaking = true;
    final words = text.trim().split(RegExp(r'\s+')).length;
    final ms = math.max(1200, ((words * 290) / rate).round());

    _doneTimer = Timer(Duration(milliseconds: ms), () {
      _isSpeaking = false;
      onEnd?.call();
    });
    return true;
  }

  void stop() {
    _doneTimer?.cancel();
    _doneTimer = null;
    _isSpeaking = false;
  }
}

