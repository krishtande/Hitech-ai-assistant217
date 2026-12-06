import 'dart:convert';
import 'package:hitech/features/documents/state/document_library_controller.dart';
import 'package:hitech/models/chat_message.dart';

/// Shared helper to build follow-up suggestion prompts for `TITLE_MODEL`,
/// parse JSON outputs, and provide localized Hinglish/Hindi/English fallbacks.
class FollowUpHelper {
  FollowUpHelper._();

  static final RegExp _devanagariRe = RegExp(r'[\u0900-\u097F]');
  static final RegExp _hinglishMarkersRe = RegExp(
    r'\b(?:kya|hai|hain|kaise|kaisa|kaisi|abhi|aaj|kal|chal|raha|rahi|rahe|'
    r'batao|samjhao|likho|bana|banaye|karo|karna|chahiye|nahi|nhi|hota|hoti|'
    r'mein|me|aur|se|ko|ka|ki|ke|mujhe|mera|meri|hum|aap|yaar|bhai|kitna|kyu|kyon)\b',
    caseSensitive: false,
  );

  static String extractCompactUserText(String raw) {
    final trimmed = raw.trim();
    if (DocumentLibraryController.isGroundedPrompt(trimmed)) {
      final docName = DocumentLibraryController.extractDocumentNameFromPrompt(trimmed);
      final q = DocumentLibraryController.extractUserQueryFromPrompt(trimmed);
      return docName != null ? '$docName: $q' : q;
    }
    return trimmed;
  }

  /// Returns `'hi'` (Devanagari), `'hinglish'` (Roman Hindi+English), or `'en'`.
  static String detectLanguage(String userText, {String? languageCode}) {
    if (_devanagariRe.hasMatch(userText)) return 'hi';
    if (_hinglishMarkersRe.hasMatch(userText)) return 'hinglish';
    final hint = (languageCode ?? '').trim().toLowerCase();
    if (hint == 'hi' || hint == 'hindi') return 'hi';
    if (hint == 'hinglish') return 'hinglish';
    return 'en';
  }

  static ({String prompt, String detectedLang}) buildPrompt(
    List<ChatMessage> history, {
    String? languageCode,
  }) {
    final lastUserRaw = history.where((m) => m.isUser).lastOrNull?.text ?? '';
    final lastUser = extractCompactUserText(lastUserRaw);
    final lastAssistant =
        history.where((m) => !m.isUser).lastOrNull?.text ?? '';

    final lang = detectLanguage(lastUser, languageCode: languageCode);
    final langLabel = switch (lang) {
      'hi' => 'Hindi (Devanagari script only)',
      'hinglish' => 'Hinglish (Hindi words mixed with English in Roman/Latin script only)',
      _ => 'English',
    };

    final clippedUser =
        lastUser.length > 400 ? lastUser.substring(0, 400) : lastUser;
    final clippedAssistant = lastAssistant.length > 700
        ? lastAssistant.substring(0, 700)
        : lastAssistant;

    final prompt = 'Language requirement: write ALL 3 follow-up suggestions strictly in $langLabel.\n'
        'Generate exactly 3 short, natural follow-up questions or next-step prompts the user '
        'might click next based on this exchange. Keep each under 60 characters, with no numbering.\n'
        'Return ONLY valid JSON matching: {"suggestions": ["...", "...", "..."]}\n\n'
        'User question: $clippedUser\n'
        'Assistant answer snippet: $clippedAssistant';

    return (prompt: prompt, detectedLang: lang);
  }

  static List<String> parseSuggestions(String rawText) {
    var cleaned = rawText.trim();
    if (cleaned.isEmpty) return const [];

    if (cleaned.startsWith('```')) {
      cleaned = cleaned
          .replaceFirst(RegExp(r'^```(?:json)?\s*', caseSensitive: false), '')
          .replaceFirst(RegExp(r'\s*```$'), '')
          .trim();
    }

    var candidates = <String>[];
    try {
      final decoded = jsonDecode(cleaned);
      if (decoded is Map) {
        final list = decoded['suggestions'] ?? decoded['followups'] ?? decoded['items'];
        if (list is List) {
          candidates = list.map((e) => e.toString()).toList();
        }
      } else if (decoded is List) {
        candidates = decoded.map((e) => e.toString()).toList();
      }
    } catch (_) {
      final objMatch = RegExp(r'\{[\s\S]*\}').firstMatch(cleaned);
      if (objMatch != null) {
        try {
          final decoded = jsonDecode(objMatch.group(0)!);
          if (decoded is Map) {
            final list = decoded['suggestions'] ?? decoded['followups'];
            if (list is List) {
              candidates = list.map((e) => e.toString()).toList();
            }
          }
        } catch (_) {}
      }
      if (candidates.isEmpty) {
        candidates = cleaned.split('\n');
      }
    }

    final results = <String>[];
    final seen = <String>{};
    for (final rawItem in candidates) {
      var item = rawItem
          .replaceFirst(RegExp(r'^\s*(?:[-*•]+|\d+[.)])\s*'), '')
          .trim()
          .replaceAll(RegExp("^[\"'`]+|[\"'`]+\$"), '')
          .trim();
      if (item.length < 4) continue;
      if (item.length > 90) {
        item = '${item.substring(0, 87).trimRight()}...';
      }
      final key = item.toLowerCase();
      if (seen.add(key)) {
        results.add(item);
        if (results.length == 3) break;
      }
    }
    return results;
  }

  static List<String> fallbackForLanguage(String lang) {
    if (lang == 'hi') {
      return const [
        'इसे एक सरल उदाहरण से समझाइए',
        'इसमें किन मुख्य बातों का ध्यान रखें?',
        'अगला कदम क्या होना चाहिए?',
      ];
    }
    if (lang == 'hinglish') {
      return const [
        'Isse ek simple example ke saath samjhao',
        'Isme kin important points ka dhyan rakhein?',
        'Iske baad next step kya lena chahiye?',
      ];
    }
    return const [
      'Explain with a simple example',
      'What are the key takeaways?',
      'What should I check next?',
    ];
  }

  static List<String> ensureThree(List<String> parsed, String lang) {
    final results = List<String>.from(parsed.take(3));
    final seen = results.map((e) => e.toLowerCase()).toSet();
    for (final candidate in fallbackForLanguage(lang)) {
      if (results.length == 3) break;
      if (seen.add(candidate.toLowerCase())) {
        results.add(candidate);
      }
    }
    return List<String>.unmodifiable(results.take(3));
  }
}
