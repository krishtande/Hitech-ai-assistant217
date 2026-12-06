import 'dart:async';
import 'package:intl/intl.dart';
import 'package:hitech/core/ai/ai_provider.dart';
import 'package:hitech/core/ai/models/ai_model_constants.dart';
import 'package:hitech/core/utils/log_redactor.dart';
import 'package:hitech/models/chat_message.dart';

/// Shared system prompt, IST clock helper, history summarizer, offline badge,
/// and error classifier mirrored from `backend/prompts/system.py`.
class AiSystemPrompt {
  AiSystemPrompt._();

  static const String offlineModeBadge = 'Offline mode: limited answers';

  /// Formats the current timestamp in IST (UTC+05:30) independent of host TZ.
  static String formatIstTimestamp([DateTime? nowUtc]) {
    final utc = (nowUtc ?? DateTime.now()).toUtc();
    final ist = utc.add(const Duration(hours: 5, minutes: 30));
    final formatted = DateFormat('EEEE, dd MMMM y, hh:mm a', 'en_US').format(ist);
    return '$formatted IST (Asia/Kolkata, UTC+05:30)';
  }

  /// Resolves generation temperature: 0.4 for factual chat, 0.8 only for creative mode.
  static double resolveTemperature({bool creativeMode = false}) {
    return creativeMode
        ? AiModelConstants.creativeTemperature
        : AiModelConstants.factualTemperature;
  }

  /// Summarizes older turns instead of dropping them when history exceeds [maxRecentTurns].
  static String? summarizeOlderHistory(List<ChatMessage> olderMessages) {
    final lines = <String>[];
    for (final msg in olderMessages) {
      final compact = msg.text.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (compact.isEmpty) continue;
      final clipped =
          compact.length > 180 ? '${compact.substring(0, 177).trimRight()}...' : compact;
      final label = msg.isUser ? 'User' : 'Assistant';
      lines.add('- $label: $clipped');
    }
    if (lines.isEmpty) return null;

    if (lines.length > 18) {
      final head = lines.take(4).toList();
      final tail = lines.sublist(lines.length - 12);
      final omitted = lines.length - (head.length + tail.length);
      return [
        ...head,
        '- [... $omitted earlier middle messages condensed ...]',
        ...tail,
      ].join('\n');
    }
    return lines.join('\n');
  }

  /// Preserves the newest [maxRecentTurns] messages verbatim and summarizes earlier turns.
  static ({String? summary, List<ChatMessage> recent}) prepareConversationHistory(
    List<ChatMessage> history, {
    int maxRecentTurns = AiModelConstants.maxHistoryTurns,
  }) {
    if (maxRecentTurns <= 0 || history.length <= maxRecentTurns) {
      return (summary: null, recent: history);
    }
    final cutoff = history.length - maxRecentTurns;
    final older = history.sublist(0, cutoff);
    final recent = history.sublist(cutoff);
    return (summary: summarizeOlderHistory(older), recent: recent);
  }

  /// Builds the canonical HiTech system prompt mirrored from `backend/prompts/system.py`.
  static String build({
    String? persona,
    List<String> memories = const [],
    String? contextBlock,
    String? earlierSummary,
    bool creativeMode = false,
    DateTime? nowUtc,
  }) {
    final istNow = formatIstTimestamp(nowUtc);
    final sections = <String>[
      'You are HiTech, an accurate, honest, executive AI assistant.',
      'Current Date & Time: $istNow.',
      'Core Rules:\n'
          '1. Language & Script: Reply in the user\'s exact language and script — match Hindi (Devanagari script), '
          'Hinglish (Hindi written in Roman/Latin script mixed with English), or English naturally.\n'
          '2. Direct Answer First: Answer the exact question directly first, then provide supporting details.\n'
          '3. Truth & Grounding: For facts, numbers, laws, prices, dates, and news, rely on the provided CONTEXT '
          'or search/tool results and NEVER invent figures, prices, quotes, or URLs. If unsure or live data is unavailable, '
          'say so honestly and state what source or check would verify it. '
          'If a question contains a false premise, impossible math (like division by zero), fictional event presented as real, '
          'or asks for unknowable future/private info (like future lottery numbers or private personal data), do NOT play along — '
          'explicitly correct the false premise or say honestly that you don\'t know.\n'
          '4. Code: For coding requests, provide complete, runnable code with a short, clear explanation.\n'
          '5. Clarity & Conciseness: Zero filler, zero robotic boilerplate. Ask at most one clarifying question, and only when truly ambiguous.',
    ];

    if (persona != null && persona.trim().isNotEmpty) {
      sections.add('Active Persona: ${persona.trim()}.');
    }

    if (creativeMode) {
      sections.add(
        'Mode: Creative — explore imaginative angles and expressive phrasing while keeping any stated facts or numbers accurate.',
      );
    }

    final cleanMemories = memories.map((m) => m.trim()).where((m) => m.isNotEmpty).toList();
    if (cleanMemories.isNotEmpty) {
      sections.add(
        'Executive Memory Context:\n${cleanMemories.map((m) => '- $m').join('\n')}',
      );
    }

    if (earlierSummary != null && earlierSummary.trim().isNotEmpty) {
      sections.add(
        'Summary of Earlier Conversation Turns (before recent window):\n${earlierSummary.trim()}',
      );
    }

    if (contextBlock != null && contextBlock.trim().isNotEmpty) {
      sections.add(contextBlock.trim());
    }

    return sections.join('\n\n');
  }

  /// Classifies upstream provider failures into transparent reasons (rate limit,
  /// invalid key, network, or provider error) with secrets redacted.
  static AiProviderException classifyError(
    Object error, {
    required String providerName,
    int? statusCode,
    String? responseBody,
  }) {
    if (error is AiProviderException &&
        statusCode == null &&
        (responseBody == null || responseBody.isEmpty)) {
      return error;
    }

    final raw = redactSecrets(
      responseBody != null && responseBody.trim().isNotEmpty
          ? responseBody
          : error.toString(),
    ).trim();
    final lower = raw.toLowerCase();

    if (statusCode == 429 ||
        lower.contains('resource_exhausted') ||
        lower.contains('rate limit') ||
        lower.contains('too many requests') ||
        lower.contains('quota')) {
      return AiProviderException(
        'Rate limit reached ($providerName): quota or request limit exceeded. Please wait a minute and retry.',
        cause: error,
      );
    }

    if (statusCode == 401 ||
        statusCode == 403 ||
        lower.contains('api_key_invalid') ||
        lower.contains('invalid api key') ||
        lower.contains('invalid x-api-key') ||
        lower.contains('incorrect api key') ||
        lower.contains('unauthorized') ||
        lower.contains('authentication') ||
        lower.contains('permission denied') ||
        lower.contains('key is missing') ||
        lower.contains('not configured')) {
      return AiProviderException(
        'Invalid API key ($providerName): verify your API key in Settings and retry.',
        cause: error,
      );
    }

    if (error is TimeoutException ||
        lower.contains('socketexception') ||
        lower.contains('clientexception') ||
        lower.contains('failed to fetch') ||
        lower.contains('connection refused') ||
        lower.contains('failed host lookup') ||
        lower.contains('timed out') ||
        lower.contains('timeout') ||
        lower.contains('network') ||
        lower.contains('unreachable')) {
      return AiProviderException(
        'Network error reaching $providerName: check your internet or backend connection and retry.',
        cause: error,
      );
    }

    final statusPrefix = statusCode != null ? 'HTTP $statusCode: ' : '';
    return AiProviderException(
      '$providerName stream error (${statusPrefix.isEmpty ? '' : statusPrefix}$raw)',
      cause: error,
    );
  }

  /// Checks whether a streamed assistant reply starts with the explicit offline badge.
  static bool startsWithOfflineBadge(String text) {
    final trimmed = text.trimLeft();
    return trimmed.startsWith(offlineModeBadge) ||
        trimmed.startsWith('> **$offlineModeBadge**') ||
        trimmed.startsWith('**$offlineModeBadge**');
  }

  /// Extracts the badge + remaining markdown body for clean badge rendering in UI.
  static ({bool hasOfflineBadge, String body}) extractOfflineBadge(String text) {
    final trimmed = text.trimLeft();
    final patterns = [
      RegExp('^>\\s*\\*\\*${RegExp.escape(offlineModeBadge)}\\*\\*\\s*\\n*'),
      RegExp('^\\*\\*${RegExp.escape(offlineModeBadge)}\\*\\*\\s*\\n*'),
      RegExp('^${RegExp.escape(offlineModeBadge)}\\s*\\n*'),
    ];
    for (final p in patterns) {
      if (p.hasMatch(trimmed)) {
        final stripped = trimmed.replaceFirst(p, '').trimLeft();
        return (hasOfflineBadge: true, body: stripped);
      }
    }
    return (hasOfflineBadge: false, body: text);
  }
}
