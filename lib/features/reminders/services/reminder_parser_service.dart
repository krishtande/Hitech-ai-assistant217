import 'package:hitech/core/localization/language_service.dart';
import 'package:hitech/features/reminders/models/smart_reminder.dart';

/// Deterministic multilingual Smart Reminder NLP parser supporting Hindi, Hinglish, and English.
class ReminderParserService {
  ReminderParserService._();

  static final RegExp _intentTriggerRegex = RegExp(
    r'(\bremind\s+me\b|\bset\s+(?:a\s+)?reminder\b|\badd\s+(?:a\s+)?(?:task|reminder)\b|\bcreate\s+(?:a\s+)?task\b|\bremember\s+to\b|\byaad\s+dila(?:na|o)?\b|\byad\s+dila(?:na|o)?\b|\breminder\s+(?:laga|lagao|lagana|set|kar|kardo)\b|\b(?:naya\s+)?task\s+(?:bana|banao|banana|add)\b|याद\s*दिला(?:ना|ओ)?|रिमाइंडर|नया\s*टास्क|टास्क\s*बनाओ)',
    caseSensitive: false,
  );

  static const Map<String, int> _weekdays = {
    'monday': DateTime.monday,
    'mon': DateTime.monday,
    'somwar': DateTime.monday,
    'सोमवार': DateTime.monday,
    'tuesday': DateTime.tuesday,
    'tue': DateTime.tuesday,
    'mangalwar': DateTime.tuesday,
    'मंगलवार': DateTime.tuesday,
    'wednesday': DateTime.wednesday,
    'wed': DateTime.wednesday,
    'budhwar': DateTime.wednesday,
    'बुधवार': DateTime.wednesday,
    'thursday': DateTime.thursday,
    'thu': DateTime.thursday,
    'guruwar': DateTime.thursday,
    'veerwar': DateTime.thursday,
    'गुरुवार': DateTime.thursday,
    'friday': DateTime.friday,
    'fri': DateTime.friday,
    'shukrawar': DateTime.friday,
    'शुक्रवार': DateTime.friday,
    'saturday': DateTime.saturday,
    'sat': DateTime.saturday,
    'shaniwar': DateTime.saturday,
    'शनिवार': DateTime.saturday,
    'sunday': DateTime.sunday,
    'sun': DateTime.sunday,
    'raviwar': DateTime.sunday,
    'itwar': DateTime.sunday,
    'रविवार': DateTime.sunday,
  };

  /// Returns `true` if [text] looks like a smart reminder / scheduled task creation request
  /// rather than a simple countdown timer (`timer 25m`) or question (`pending tasks batao`).
  static bool isReminderRequest(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return false;
    // Skip countdown timer pattern handled by LocalToolsService unless it specifies a clock/day expression
    final lower = trimmed.toLowerCase();
    if (RegExp(r'^(?:timer|remind me in)\s+\d+\s*(?:m|min|mins|minutes|s|sec|seconds)\b').hasMatch(lower) &&
        !lower.contains('baje') &&
        !lower.contains('kal') &&
        !lower.contains('aaj') &&
        !lower.contains('parso')) {
      return false;
    }
    return _intentTriggerRegex.hasMatch(trimmed);
  }

  /// Parses [input] into a [SmartReminderDraft] if it contains reminder intent.
  /// Supply [now] in unit tests for deterministic date/time calculations.
  static SmartReminderDraft? parse(String input, {DateTime? now}) {
    if (!isReminderRequest(input)) return null;

    final refNow = now ?? DateTime.now();
    var working = ' ${input.trim()} ';
    final detectedLang = LanguageService.detectLanguage(input);

    // 1. Check relative duration offsets ("30 min baad", "2 ghante baad", "in 45 minutes")
    final relMatch = RegExp(
      r'(?:\bin\s+)?(\d{1,3})\s*(minutes?|mins?|min|m|hours?|hrs?|hr|ghante|ghanta)\s*(?:baad|mein|me|later)?',
      caseSensitive: false,
    ).firstMatch(working);

    DateTime? explicitDateTime;
    if (relMatch != null &&
        !RegExp(r'\bbaje\b|बजे|\bam\b|\bpm\b', caseSensitive: false).hasMatch(working)) {
      final qty = int.tryParse(relMatch.group(1) ?? '') ?? 15;
      final unit = (relMatch.group(2) ?? 'min').toLowerCase();
      final isHour = unit.startsWith('h') || unit.startsWith('g');
      explicitDateTime = refNow.add(isHour ? Duration(hours: qty) : Duration(minutes: qty));
      working = working.replaceRange(relMatch.start, relMatch.end, ' ');
    }

    // 2. Parse Date component
    DateTime targetDate = DateTime(refNow.year, refNow.month, refNow.day);
    bool hasExplicitDate = false;

    final dayAfterMatch = RegExp(r'\bday\s+after\s+tomorrow\b|\bparso\b|\bparson\b|परसों|परसो', caseSensitive: false)
        .firstMatch(working);
    final tomorrowMatch = RegExp(r'\btomorrow\b|\bkal\b|कल', caseSensitive: false).firstMatch(working);
    final todayMatch = RegExp(r'\btoday\b|\baaj\b|आज', caseSensitive: false).firstMatch(working);

    if (dayAfterMatch != null) {
      targetDate = targetDate.add(const Duration(days: 2));
      hasExplicitDate = true;
      working = working.replaceRange(dayAfterMatch.start, dayAfterMatch.end, ' ');
    } else if (tomorrowMatch != null) {
      targetDate = targetDate.add(const Duration(days: 1));
      hasExplicitDate = true;
      working = working.replaceRange(tomorrowMatch.start, tomorrowMatch.end, ' ');
    } else if (todayMatch != null) {
      hasExplicitDate = true;
      working = working.replaceRange(todayMatch.start, todayMatch.end, ' ');
    } else {
      // Check weekdays ("next Monday", "agla somwar", "अगले सोमवार") without \b on Devanagari tokens
      final asciiDays = _weekdays.keys.where((k) => RegExp(r'^[a-z]+$').hasMatch(k)).join('|');
      final hindiDays = _weekdays.keys.where((k) => !RegExp(r'^[a-z]+$').hasMatch(k)).join('|');
      final weekdayPattern = RegExp(
        r'(?:\bnext\s+|\bagla\s+|\bagle\s+|अगले\s+|अगला\s+)?(?:\b(' +
            asciiDays +
            r')\b|(' +
            hindiDays +
            r'))',
        caseSensitive: false,
      );
      final wdMatch = weekdayPattern.firstMatch(working);
      if (wdMatch != null) {
        final rawDay = (wdMatch.group(1) ?? wdMatch.group(2) ?? '').toLowerCase();
        final desiredWeekday = _weekdays[rawDay];
        if (desiredWeekday != null) {
          var daysAhead = (desiredWeekday - refNow.weekday + 7) % 7;
          final matchedText = wdMatch.group(0)!.toLowerCase();
          if (daysAhead == 0 ||
              matchedText.contains('next') ||
              matchedText.contains('agl') ||
              matchedText.contains('अगल')) {
            if (daysAhead == 0) daysAhead = 7;
          }
          targetDate = targetDate.add(Duration(days: daysAhead));
          hasExplicitDate = true;
          working = working.replaceRange(wdMatch.start, wdMatch.end, ' ');
        }
      }
    }

    // 3. Parse Time component ("shaam 6 baje", "5:30 बजे", "11 AM", "5 baje", "18:30")
    int hour = 9;
    int minute = 0;
    bool hasExplicitTime = false;

    // Extract Hindi/Hinglish time-of-day hints first so we know AM/PM context
    final isMorningHint = RegExp(r'\bsubah\b|\bsavere\b|\bmorning\b|सुबह', caseSensitive: false).hasMatch(working);
    final isEveningHint = RegExp(r'\bshaam\b|\bsham\b|\braat\b|\bevening\b|\bnight\b|शाम|रात', caseSensitive: false).hasMatch(working);
    final isAfternoonHint = RegExp(r'\bdopahar\b|\bafternoon\b|दोपहर', caseSensitive: false).hasMatch(working);

    // Strip period words from working title cleanly
    working = working.replaceAll(
      RegExp(r'\b(?:subah|savere|morning|shaam|sham|raat|evening|night|dopahar|afternoon)\b|सुबह|शाम|रात|दोपहर',
          caseSensitive: false),
      ' ',
    );

    // Match explicit time formats: "5:30 baje", "5 बजे", "10:30 AM", "6 pm", "17:45"
    final timeMatch = RegExp(
      r'\b(\d{1,2})(?:[:.](\d{2}))?\s*(?:(am|pm|baje)\b|(बजे))?',
      caseSensitive: false,
    ).allMatches(working).where((m) {
      final hasColon = m.group(2) != null;
      final hasSuffix = m.group(3) != null || m.group(4) != null;
      return hasColon || hasSuffix;
    }).firstOrNull;

    if (timeMatch != null) {
      final parsedHour = int.tryParse(timeMatch.group(1) ?? '') ?? 9;
      final parsedMin = int.tryParse(timeMatch.group(2) ?? '0') ?? 0;
      final suffix = (timeMatch.group(3) ?? timeMatch.group(4) ?? '').toLowerCase();

      if (parsedHour >= 0 && parsedHour <= 23 && parsedMin >= 0 && parsedMin <= 59) {
        hasExplicitTime = true;
        minute = parsedMin;
        hour = _resolve24Hour(
          parsedHour,
          suffix: suffix,
          isMorning: isMorningHint,
          isAfternoon: isAfternoonHint,
          isEveningOrNight: isEveningHint,
        );
        working = working.replaceRange(timeMatch.start, timeMatch.end, ' ');
      }
    } else if (isMorningHint) {
      hasExplicitTime = true;
      hour = 9;
    } else if (isAfternoonHint) {
      hasExplicitTime = true;
      hour = 14;
    } else if (isEveningHint) {
      hasExplicitTime = true;
      hour = 18;
    }

    DateTime scheduledAt;
    if (explicitDateTime != null) {
      scheduledAt = explicitDateTime;
    } else {
      if (!hasExplicitTime) {
        // Default next rounded hour or 9:00 AM if tomorrow
        if (hasExplicitDate && targetDate.isAfter(DateTime(refNow.year, refNow.month, refNow.day))) {
          hour = 9;
          minute = 0;
        } else {
          final nextHour = refNow.add(const Duration(hours: 1));
          hour = nextHour.hour;
          minute = 0;
          targetDate = DateTime(nextHour.year, nextHour.month, nextHour.day);
        }
      }
      scheduledAt = DateTime(targetDate.year, targetDate.month, targetDate.day, hour, minute);
      // If user said a time today that already passed and didn't specify 'today'/'aaj', roll to tomorrow
      if (!hasExplicitDate && scheduledAt.isBefore(refNow)) {
        scheduledAt = scheduledAt.add(const Duration(days: 1));
      }
    }

    // 4. Clean up remaining text to extract concise Task Title
    var cleanTitle = working
        .replaceAll(_intentTriggerRegex, ' ')
        .replaceAll(
          RegExp(
            r'\b(?:please|pls|plz|mujhe|mujhko|mere\s+ko|humko|aap|to|for|at|on|ko|ke\s+liye|ki|ka|me|mein|se|pe|par|baje|yaad|dila|dilana|dilao|reminder|task|banao|banana|karna|kardo)\b|को|की|का|के\s+लिए|में|से|पर|तक|बजे|याद|दिलाना|दिलाओ|दिला|बनाओ|करना|करो|कृपया',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(RegExp(r'^[\s,:\-]+|[\s,:\-.!?]+$'), '')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();

    if (cleanTitle.isEmpty) {
      cleanTitle = detectedLang == DetectedLanguage.english
          ? 'Executive Reminder'
          : 'Executive Reminder Task';
    } else {
      cleanTitle = _toTitleCaseFirst(cleanTitle);
    }

    return SmartReminderDraft(
      id: 'rem-${refNow.microsecondsSinceEpoch}',
      title: cleanTitle,
      scheduledAt: scheduledAt,
      priority: 'High',
      originalText: input.trim(),
      detectedLanguage: detectedLang,
    );
  }

  static int _resolve24Hour(
    int rawHour, {
    required String suffix,
    required bool isMorning,
    required bool isAfternoon,
    required bool isEveningOrNight,
  }) {
    if (suffix == 'am') {
      return rawHour == 12 ? 0 : rawHour;
    }
    if (suffix == 'pm') {
      return rawHour < 12 ? rawHour + 12 : rawHour;
    }
    if (rawHour > 12) return rawHour; // Already 24h (e.g. 17:30)
    if (isMorning) {
      return rawHour == 12 ? 0 : rawHour;
    }
    if (isEveningOrNight) {
      return rawHour < 12 ? rawHour + 12 : rawHour;
    }
    if (isAfternoon) {
      if (rawHour >= 1 && rawHour <= 6) return rawHour + 12;
      return rawHour;
    }
    // Plain "5 baje" without AM/PM modifier:
    // Hours 1..7 typically mean afternoon/evening (1 PM..7 PM); 8..11 mean morning; 12 means noon.
    if (rawHour >= 1 && rawHour <= 7) {
      return rawHour + 12;
    }
    return rawHour;
  }

  static String _toTitleCaseFirst(String text) {
    if (text.isEmpty) return text;
    return text[0].toUpperCase() + text.substring(1);
  }
}

