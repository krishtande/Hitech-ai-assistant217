/// Supported assistant response / UI language modes.
enum AppLanguageMode {
  auto('auto'),
  english('en'),
  hindi('hi'),
  hinglish('hinglish');

  final String code;
  const AppLanguageMode(this.code);

  static AppLanguageMode fromCode(String? code) {
    return switch (code?.trim().toLowerCase()) {
      'hi' || 'hindi' => AppLanguageMode.hindi,
      'hinglish' => AppLanguageMode.hinglish,
      'en' || 'english' => AppLanguageMode.english,
      _ => AppLanguageMode.auto,
    };
  }
}

/// Detected natural language category of a user utterance.
enum DetectedLanguage {
  hindi,
  hinglish,
  english,
}

/// Language detector and prompt/voice locale resolver for Auto / English / Hindi / Hinglish.
class LanguageService {
  LanguageService._();

  static final RegExp _devanagariRegex = RegExp(r'[\u0900-\u097F]');

  // High-signal Romanized Hindi / Hinglish conversational markers.
  static const Set<String> _hinglishMarkers = {
    'aaj',
    'kal',
    'parso',
    'parson',
    'subah',
    'shaam',
    'raat',
    'baje',
    'kya',
    'kaise',
    'kaisa',
    'kaisi',
    'hai',
    'hain',
    'hoon',
    'hun',
    'ho',
    'tha',
    'thi',
    'the',
    'karo',
    'karna',
    'kardo',
    'kar',
    'karke',
    'mera',
    'meri',
    'mere',
    'mujhe',
    'mujhko',
    'humko',
    'aap',
    'tum',
    'batao',
    'bata',
    'btao',
    'sunao',
    'banao',
    'banana',
    'bana',
    'yaad',
    'dilana',
    'dilao',
    'dila',
    'chahiye',
    'nahi',
    'nhi',
    'haan',
    'ha',
    'theek',
    'thik',
    'achha',
    'accha',
    'abhi',
    'pehle',
    'baad',
    'aur',
    'lekin',
    'kyunki',
    'kyun',
    'kyu',
    'kahan',
    'kab',
    'kaun',
    'kitna',
    'kitne',
    'sab',
    'kuch',
    'koi',
    'wala',
    'wali',
    'wale',
    'mein',
    'me',
    'se',
    'ko',
    'ke',
    'ki',
    'ka',
    'par',
    'pe',
    'yeh',
    'ye',
    'woh',
    'wo',
    'isliye',
    'samjhao',
    'likho',
    'dikhao',
    'bhejo',
    'rakho',
    'hatao',
    'jodo',
    'naya',
    'nayi',
    'purana',
    'kaam',
    'din',
    'mahina',
    'saal',
    'dhanyawad',
    'shukriya',
    'namaste',
    'sahi',
    'galat',
  };

  /// Ambiguous short words that overlap with English (`me`, `ho`, `ha`, `he`, `is`, `in`, `no`).
  /// We require either 2+ strong markers or 1 strong marker + unambiguous Hinglish word.
  static const Set<String> _ambiguousShortWords = {
    'me',
    'ho',
    'ha',
    'pe',
    'se',
    'the',
    'ka',
    'ki',
    'ko',
    'ke',
    'par',
    'din',
  };

  /// Detects whether [text] is Hindi (Devanagari), Hinglish (Romanized Hindi), or English.
  static DetectedLanguage detectLanguage(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return DetectedLanguage.english;

    if (_devanagariRegex.hasMatch(trimmed)) {
      return DetectedLanguage.hindi;
    }

    final words = trimmed
        .toLowerCase()
        .replaceAll(RegExp(r"[^\w\s']"), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();

    if (words.isEmpty) return DetectedLanguage.english;

    int strongMatches = 0;
    int weakMatches = 0;
    for (final w in words) {
      if (_ambiguousShortWords.contains(w)) {
        if (_hinglishMarkers.contains(w)) weakMatches++;
      } else if (_hinglishMarkers.contains(w)) {
        strongMatches++;
      }
    }

    // Single-word explicit Hindi greeting/command like "namaste" or "batao"
    if (words.length <= 2 && strongMatches >= 1) {
      return DetectedLanguage.hinglish;
    }
    if (strongMatches >= 2 || (strongMatches >= 1 && weakMatches >= 1)) {
      return DetectedLanguage.hinglish;
    }
    if (strongMatches >= 1 && words.length <= 6) {
      return DetectedLanguage.hinglish;
    }
    return DetectedLanguage.english;
  }

  /// Resolves the target [DetectedLanguage] given [settingCode] and latest user [input].
  static DetectedLanguage resolveEffectiveLanguage({
    required String settingCode,
    required String input,
  }) {
    final mode = AppLanguageMode.fromCode(settingCode);
    switch (mode) {
      case AppLanguageMode.hindi:
        return DetectedLanguage.hindi;
      case AppLanguageMode.hinglish:
        return DetectedLanguage.hinglish;
      case AppLanguageMode.english:
        return DetectedLanguage.english;
      case AppLanguageMode.auto:
        return detectLanguage(input);
    }
  }

  /// Returns an explicit system directive instructing the LLM which language/script to answer in.
  static String buildLanguageInstruction({
    required String settingCode,
    required String latestUserInput,
  }) {
    final effective = resolveEffectiveLanguage(
      settingCode: settingCode,
      input: latestUserInput,
    );
    switch (effective) {
      case DetectedLanguage.hindi:
        return 'LANGUAGE RULE: Respond clearly in natural Hindi (Devanagari script, e.g. नमस्ते, मैं आपकी मदद कर सकता हूँ). Keep technical terms easy to understand.';
      case DetectedLanguage.hinglish:
        return 'LANGUAGE RULE: Respond naturally in Hinglish (Hindi mixed with conversational English written in Roman/Latin script, e.g. "Haan bilkul, aaj ka summary yeh hai...").';
      case DetectedLanguage.english:
        return 'LANGUAGE RULE: Respond clearly and concisely in English.';
    }
  }

  /// Returns TTS / STT locale tag (`hi-IN`, `en-IN`, or `en-US`).
  static String resolveSpeechLocale({
    required String settingCode,
    String? sampleText,
  }) {
    final mode = AppLanguageMode.fromCode(settingCode);
    if (mode == AppLanguageMode.hindi) return 'hi-IN';
    if (mode == AppLanguageMode.hinglish) return 'en-IN';
    if (mode == AppLanguageMode.english) return 'en-US';
    if (sampleText != null && sampleText.trim().isNotEmpty) {
      final detected = detectLanguage(sampleText);
      if (detected == DetectedLanguage.hindi) return 'hi-IN';
      if (detected == DetectedLanguage.hinglish) return 'en-IN';
    }
    // Default in Auto mode supports Indian English / Hindi-friendly locale gracefully
    return 'en-IN';
  }

  /// Returns UI MaterialApp Locale (`hi` only when Hindi is explicitly selected, else `en`).
  static String resolveAppLocaleCode(String settingCode) {
    final mode = AppLanguageMode.fromCode(settingCode);
    if (mode == AppLanguageMode.hindi) return 'hi';
    return 'en';
  }
}
