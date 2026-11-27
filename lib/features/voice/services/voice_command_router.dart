import 'package:hitech/core/localization/language_service.dart';
import 'package:hitech/features/briefing/state/briefing_state.dart';
import 'package:hitech/features/reminders/models/smart_reminder.dart';
import 'package:hitech/features/reminders/services/reminder_parser_service.dart';

enum VoiceCommandType {
  readBriefing,
  listPendingTasks,
  createTaskOrReminder,
  generalChat,
}

class VoiceCommandResult {
  final VoiceCommandType type;
  final String displayMarkdown;
  final String speechText;
  final SmartReminderDraft? reminderDraft;

  const VoiceCommandResult({
    required this.type,
    required this.displayMarkdown,
    required this.speechText,
    this.reminderDraft,
  });
}

/// Routes voice commands ("aaj ka briefing sunao", "pending tasks batao", "naya task banao")
/// directly to live Briefing, Tasks, and Smart Reminder workflows.
class VoiceCommandRouter {
  VoiceCommandRouter._();

  static VoiceCommandResult route({
    required String transcript,
    required BriefingState briefingState,
    String languageSettingCode = 'auto',
    String vaultSummary = 'Private Vault encrypted and ready',
    String? todayMeetingsSummary,
    DateTime? now,
  }) {
    final clean = transcript.trim();
    final lower = clean.toLowerCase();
    final lang = LanguageService.resolveEffectiveLanguage(
      settingCode: languageSettingCode,
      input: clean,
    );

    // 1. Briefing command
    if (RegExp(
      r'(briefing\s+sunao|aaj\s+ka\s+briefing|read\s+(?:my\s+)?briefing|morning\s+briefing|daily\s+briefing|summary\s+sunao|ब्रीफिंग\s*सुनाओ|आज\s*का\s*ब्रीफिंग)',
      caseSensitive: false,
    ).hasMatch(lower)) {
      final digest = briefingState.digest;
      final pending = briefingState.tasks.where((t) => !t.isCompleted).toList();
      final topTask = pending.isNotEmpty ? pending.first.title : null;
      final topSignal = (digest?.signals.isNotEmpty ?? false)
          ? digest!.signals.first.headline
          : 'Sabhi market signals normal hain';
      final meetingsLine = (todayMeetingsSummary != null && todayMeetingsSummary.trim().isNotEmpty)
          ? todayMeetingsSummary.trim()
          : '';

      if (lang == DetectedLanguage.hindi) {
        final speech = 'नमस्ते! आज का ब्रीफिंग तैयार है। '
            'आपके पास ${pending.length} पेंडिंग टास्क हैं'
            '${topTask != null ? ", जिसमें सबसे ऊपर है: $topTask" : ""}। '
            '${meetingsLine.isNotEmpty ? "$meetingsLine " : ""}'
            'मुख्य मार्केट सिग्नल: $topSignal। '
            'वॉल्ट स्टेटस सुरक्षित है।';
        final md = '''### 🎙️ आज का ब्रीफिंग (Daily AI Briefing)

- **पेंडिंग टास्क:** ${pending.length}${topTask != null ? ' — सबसे ज़रूरी: **$topTask**' : ''}
${meetingsLine.isNotEmpty ? '- **आज की मीटिंग्स (Calendar):** $meetingsLine\n' : ''}- **मुख्य सिग्नल:** $topSignal
- **वॉल्ट:** $vaultSummary
${digest != null && digest.executiveSummary.isNotEmpty ? '\n> ${digest.executiveSummary}' : ''}''';
        return VoiceCommandResult(
          type: VoiceCommandType.readBriefing,
          displayMarkdown: md,
          speechText: speech,
        );
      }

      if (lang == DetectedLanguage.hinglish) {
        final speech = 'Haan bilkul, aaj ka briefing yeh hai. '
            'Aapke paas ${pending.length} pending tasks hain'
            '${topTask != null ? ", sabse pehla task hai $topTask" : ""}. '
            '${meetingsLine.isNotEmpty ? "$meetingsLine " : ""}'
            'Top signal: $topSignal. '
            '$vaultSummary.';
        final md = '''### 🎙️ Aaj Ka Daily Briefing

- **Pending Tasks:** ${pending.length}${topTask != null ? ' — Top priority: **$topTask**' : ''}
${meetingsLine.isNotEmpty ? '- **Aaj Ki Meetings:** $meetingsLine\n' : ''}- **Top Signal:** $topSignal
- **Vault Status:** $vaultSummary
${digest != null && digest.executiveSummary.isNotEmpty ? '\n> ${digest.executiveSummary}' : ''}''';
        return VoiceCommandResult(
          type: VoiceCommandType.readBriefing,
          displayMarkdown: md,
          speechText: speech,
        );
      }

      final speech = 'Good day. Here is your executive briefing. '
          'You have ${pending.length} pending tasks'
          '${topTask != null ? ", starting with $topTask" : ""}. '
          '${meetingsLine.isNotEmpty ? "$meetingsLine " : ""}'
          'Top signal: $topSignal. $vaultSummary.';
      final md = '''### 🎙️ Executive Daily Briefing

- **Pending Tasks:** ${pending.length}${topTask != null ? ' — Next: **$topTask**' : ''}
${meetingsLine.isNotEmpty ? '- **Today\'s Meetings:** $meetingsLine\n' : ''}- **Top Signal:** $topSignal
- **Vault Status:** $vaultSummary
${digest != null && digest.executiveSummary.isNotEmpty ? '\n> ${digest.executiveSummary}' : ''}''';
      return VoiceCommandResult(
        type: VoiceCommandType.readBriefing,
        displayMarkdown: md,
        speechText: speech,
      );
    }

    // 2. Pending Tasks command
    if (RegExp(
      r'(pending\s+tasks?|tasks?\s+batao|mere\s+tasks?|show\s+tasks?|what\s+are\s+my\s+tasks?|पेंडिंग\s*टास्क|टास्क\s*बताओ|मेरे\s*काम)',
      caseSensitive: false,
    ).hasMatch(lower) && !ReminderParserService.isReminderRequest(clean)) {
      final pending = briefingState.tasks.where((t) => !t.isCompleted).toList();
      if (pending.isEmpty) {
        final msg = lang == DetectedLanguage.hindi
            ? 'बहुत बढ़िया! अभी कोई भी पेंडिंग टास्क बाकी नहीं है।'
            : lang == DetectedLanguage.hinglish
                ? 'Badhiya! Abhi koi bhi pending task nahi hai.'
                : 'Great news — you have zero pending tasks right now.';
        return VoiceCommandResult(
          type: VoiceCommandType.listPendingTasks,
          displayMarkdown: '### ✅ Pending Tasks\n\n$msg',
          speechText: msg,
        );
      }

      final spokenTop = pending.take(4).map((t) => t.title).join(', ');
      final listMd = pending
          .take(8)
          .map((t) => '- **${t.title}** (${t.dueTime} · ${t.priority})')
          .join('\n');

      if (lang == DetectedLanguage.hindi) {
        return VoiceCommandResult(
          type: VoiceCommandType.listPendingTasks,
          displayMarkdown: '### 📋 पेंडिंग टास्क (${pending.length})\n\n$listMd',
          speechText: 'आपके ${pending.length} पेंडिंग टास्क हैं: $spokenTop।',
        );
      }
      if (lang == DetectedLanguage.hinglish) {
        return VoiceCommandResult(
          type: VoiceCommandType.listPendingTasks,
          displayMarkdown: '### 📋 Pending Tasks (${pending.length})\n\n$listMd',
          speechText: 'Aapke ${pending.length} pending tasks hain: $spokenTop.',
        );
      }
      return VoiceCommandResult(
        type: VoiceCommandType.listPendingTasks,
        displayMarkdown: '### 📋 Pending Tasks (${pending.length})\n\n$listMd',
        speechText: 'You have ${pending.length} pending tasks: $spokenTop.',
      );
    }

    // 3. Smart Reminder / Create Task command
    if (ReminderParserService.isReminderRequest(clean)) {
      final parsed = ReminderParserService.parse(clean, now: now) ??
          SmartReminderDraft(
            id: 'rem-${(now ?? DateTime.now()).microsecondsSinceEpoch}',
            title: 'New Task',
            scheduledAt: (now ?? DateTime.now()).add(const Duration(hours: 1)),
            originalText: clean,
            detectedLanguage: lang,
          );

      final speech = lang == DetectedLanguage.hindi
          ? 'मैंने "${parsed.title}" का टास्क ${parsed.formattedDate(now)} ${parsed.formattedTime} के लिए तैयार किया है। कृपया नीचे कन्फर्म या एडिट करें।'
          : lang == DetectedLanguage.hinglish
              ? 'Maine "${parsed.title}" ka reminder ${parsed.formattedDate(now)} ${parsed.formattedTime} ke liye ready kar diya hai. Neeche confirm ya edit kar sakte hain.'
              : 'Prepared reminder "${parsed.title}" for ${parsed.formattedDate(now)} at ${parsed.formattedTime}. Please confirm or edit below.';

      return VoiceCommandResult(
        type: VoiceCommandType.createTaskOrReminder,
        displayMarkdown: speech,
        speechText: speech,
        reminderDraft: parsed,
      );
    }

    // 4. Fallback to general AI chat
    return VoiceCommandResult(
      type: VoiceCommandType.generalChat,
      displayMarkdown: clean,
      speechText: '',
    );
  }
}

