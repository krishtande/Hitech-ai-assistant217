import 'dart:async';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/ai/ai_provider_provider.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/localization/app_localizations.dart';
import 'package:hitech/core/localization/language_service.dart';
import 'package:hitech/core/theme/app_theme.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/briefing/state/briefing_controller.dart';
import 'package:hitech/features/briefing/state/briefing_state.dart';
import 'package:hitech/features/briefing/state/calendar_meetings_controller.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';
import 'package:hitech/features/voice/services/voice_command_router.dart';
import 'package:hitech/features/voice/services/voice_service.dart';
import 'package:hitech/models/chat_message.dart';
import 'package:hitech/shared/widgets/ghost_button.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/gold_button.dart';

/// Interactive Voice Consultation modal with real speech-to-text (`speech_to_text`),
/// text-to-speech (`flutter_tts`), Hindi (`hi-IN`) / Hinglish / English locales,
/// animated waveform, mid-speech Stop button, command routing, and clear unsupported notice.
class VoiceConsultationDialog extends StatefulWidget {
  final void Function(String text)? onSendToChat;
  final void Function(VoiceCommandResult result, String rawQuery)? onCommandResult;
  final void Function(String userText, String assistantMarkdown)? onVoiceExchange;

  const VoiceConsultationDialog({
    super.key,
    this.onSendToChat,
    this.onCommandResult,
    this.onVoiceExchange,
  });

  static Future<void> show(
    BuildContext context, {
    void Function(String text)? onSend,
    void Function(VoiceCommandResult result, String rawQuery)? onCommandResult,
    void Function(String userText, String assistantMarkdown)? onVoiceExchange,
  }) {
    return showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      barrierDismissible: true,
      builder: (context) => VoiceConsultationDialog(
        onSendToChat: onSend,
        onCommandResult: onCommandResult,
        onVoiceExchange: onVoiceExchange,
      ),
    );
  }

  @override
  State<VoiceConsultationDialog> createState() => _VoiceConsultationDialogState();
}

class _VoiceConsultationDialogState extends State<VoiceConsultationDialog>
    with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late AnimationController _waveController;
  late TextEditingController _transcriptController;

  VoiceService? _ownedVoiceService;
  VoidCallback? _removeVoiceListener;
  VoiceState _voiceState = const VoiceState();

  String _selectedLocale = 'en-IN';
  String _languageSettingCode = 'auto';
  double _speechRate = 1.0;
  String? _assistantReplyPreview;
  bool _isGeneratingReply = false;
  StreamSubscription<String>? _aiReplySub;
  final bool _autoReadCommandReplies = true;
  bool _engineStarted = false;

  static const List<({String label, String command})> _quickCommands = [
    (label: '🎙️ Aaj ka briefing sunao', command: 'aaj ka briefing sunao'),
    (label: '📋 Pending tasks batao', command: 'pending tasks batao'),
    (label: '⏰ Kal 5 baje meeting yaad dilana', command: 'kal 5 baje meeting yaad dilana'),
    (label: '🆕 Naya task banao', command: 'naya task banao aaj shaam 6 baje report review'),
  ];

  @override
  void initState() {
    super.initState();
    _transcriptController = TextEditingController();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);

    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_engineStarted) {
      _engineStarted = true;
      _initVoiceEngine();
    }
  }

  ProviderContainer? _tryContainer() {
    try {
      return ProviderScope.containerOf(context, listen: false);
    } catch (_) {
      return null;
    }
  }

  Future<void> _initVoiceEngine() async {
    final container = _tryContainer();
    if (container != null) {
      try {
        final settings = container.read(settingsControllerProvider);
        _languageSettingCode = settings.language;
        _speechRate = settings.speechRate;
        _selectedLocale = LanguageService.resolveSpeechLocale(
          settingCode: settings.language,
        );
      } catch (_) {}
    }

    final service = VoiceService(
      languageSettingCode: _languageSettingCode,
      speechRate: _speechRate,
    );
    _ownedVoiceService = service;
    _voiceState = VoiceState(
      activeLocale: LanguageService.resolveSpeechLocale(
        settingCode: _languageSettingCode,
      ),
    );
    _removeVoiceListener = service.addListener((s) {
      if (!mounted) return;
      setState(() {
        _voiceState = s;
        if (s.activeTranscript.isNotEmpty &&
            s.activeTranscript != _transcriptController.text) {
          _transcriptController.text = s.activeTranscript;
          _transcriptController.selection = TextSelection.fromPosition(
            TextPosition(offset: _transcriptController.text.length),
          );
        }
      });
    }, fireImmediately: false);

    Future.microtask(() {
      if (mounted) _startListening();
    });
  }

  Future<void> _startListening() async {
    final service = _ownedVoiceService;
    if (service == null) return;
    await service.startListening(
      localeOverride: _selectedLocale,
      onTranscript: (text) {
        if (!mounted) return;
        setState(() {
          _transcriptController.text = text;
        });
      },
      onFinalResult: (finalText) {
        if (!mounted) return;
        _runCommandText(finalText);
      },
    );
  }

  Future<void> _stopListeningOrSpeaking() async {
    await _aiReplySub?.cancel();
    _aiReplySub = null;
    if (mounted && _isGeneratingReply) {
      setState(() => _isGeneratingReply = false);
    }
    await _ownedVoiceService?.stopAll();
  }

  Future<void> _switchLocale(String locale) async {
    setState(() => _selectedLocale = locale);
    await _ownedVoiceService?.stopListening();
    if (_voiceState.isSpeechSupported) {
      await _startListening();
    }
  }

  Future<void> _runCommandText(String rawText) async {
    final clean = rawText.trim();
    if (clean.isEmpty) return;

    await _ownedVoiceService?.stopListening();
    await _aiReplySub?.cancel();

    BriefingState briefingState = const BriefingState();
    String? meetingsSummary;
    final container = _tryContainer();
    if (container != null) {
      try {
        briefingState = container.read(briefingControllerProvider);
        meetingsSummary = container.read(calendarMeetingsProvider).buildSpeechSummary();
      } catch (_) {}
    }

    final routed = VoiceCommandRouter.route(
      transcript: clean,
      briefingState: briefingState,
      languageSettingCode: _languageSettingCode,
      todayMeetingsSummary: meetingsSummary,
    );

    if (routed.type != VoiceCommandType.generalChat) {
      setState(() {
        _isGeneratingReply = false;
        _assistantReplyPreview = routed.displayMarkdown;
      });
      if (_autoReadCommandReplies && routed.speechText.isNotEmpty) {
        await _ownedVoiceService?.speak(
          routed.speechText,
          localeOverride: LanguageService.resolveSpeechLocale(
            settingCode: _languageSettingCode,
            sampleText: routed.speechText,
          ),
          rateOverride: _speechRate,
        );
      }
      widget.onCommandResult?.call(routed, clean);
      return;
    }

    // Answer & speak general voice questions directly via AI provider + TTS
    if (container != null) {
      try {
        final ai = container.read(aiProviderProvider);
        final langInstruction = LanguageService.buildLanguageInstruction(
          settingCode: _languageSettingCode,
          latestUserInput: clean,
        );
        setState(() {
          _isGeneratingReply = true;
          _assistantReplyPreview = '...';
        });
        final buffer = StringBuffer();
        final completer = Completer<void>();
        _aiReplySub = ai.streamReply(
          [
            ChatMessage(
              id: 'voice-q-${DateTime.now().microsecondsSinceEpoch}',
              role: MessageRole.user,
              text: clean,
              createdAt: DateTime.now(),
              status: MessageStatus.done,
            ),
          ],
          persona: 'Executive Voice Assistant\n$langInstruction',
        ).listen(
          (chunk) {
            buffer.write(chunk);
            if (mounted) {
              setState(() => _assistantReplyPreview = buffer.toString());
            }
          },
          onDone: () {
            if (!completer.isCompleted) completer.complete();
          },
          onError: (_) {
            if (!completer.isCompleted) completer.complete();
          },
          cancelOnError: true,
        );
        await completer.future;
        final fullReply = buffer.toString().trim();
        if (!mounted) return;
        setState(() => _isGeneratingReply = false);
        if (fullReply.isNotEmpty) {
          widget.onVoiceExchange?.call(clean, fullReply);
          if (_autoReadCommandReplies) {
            await _ownedVoiceService?.speak(
              fullReply,
              localeOverride: LanguageService.resolveSpeechLocale(
                settingCode: _languageSettingCode,
                sampleText: fullReply,
              ),
              rateOverride: _speechRate,
            );
          }
          return;
        }
      } catch (_) {
        if (mounted) setState(() => _isGeneratingReply = false);
      }
    }

    if (mounted) {
      Navigator.of(context).pop();
      widget.onSendToChat?.call(clean);
    }
  }

  void _copyTranscript() {
    final txt = _transcriptController.text.trim();
    if (txt.isEmpty) return;
    Clipboard.setData(ClipboardData(text: txt));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Voice transcript copied to clipboard'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _sendToChat() {
    final text = _transcriptController.text.trim();
    if (text.isEmpty) return;
    _ownedVoiceService?.stopAll();
    if (widget.onCommandResult != null) {
      // Let command router check for briefing / tasks / reminders too
      BriefingState briefingState = const BriefingState();
      String? meetingsSummary;
      final container = _tryContainer();
      if (container != null) {
        try {
          briefingState = container.read(briefingControllerProvider);
          meetingsSummary = container.read(calendarMeetingsProvider).buildSpeechSummary();
        } catch (_) {}
      }
      final routed = VoiceCommandRouter.route(
        transcript: text,
        briefingState: briefingState,
        languageSettingCode: _languageSettingCode,
        todayMeetingsSummary: meetingsSummary,
      );
      if (routed.type != VoiceCommandType.generalChat) {
        Navigator.of(context).pop();
        if (routed.speechText.isNotEmpty && _autoReadCommandReplies) {
          container?.read(voiceServiceProvider.notifier).speak(
                routed.speechText,
                localeOverride: LanguageService.resolveSpeechLocale(
                  settingCode: _languageSettingCode,
                  sampleText: routed.speechText,
                ),
              );
        }
        widget.onCommandResult!(routed, text);
        return;
      }
    }
    Navigator.of(context).pop();
    widget.onSendToChat?.call(text);
  }

  @override
  void dispose() {
    _aiReplySub?.cancel();
    _removeVoiceListener?.call();
    _ownedVoiceService?.dispose();
    _transcriptController.dispose();
    _pulseController.dispose();
    _waveController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final gold = appTheme.primary;
    final textColor = appTheme.text;
    final orbPrimary = appTheme.orbColors.first;
    final orbSecondary = appTheme.orbColors.last;
    final loc = AppLocalizations(
      Locale(LanguageService.resolveAppLocaleCode(_languageSettingCode)),
      settingCode: _languageSettingCode,
    );

    final isListening = _voiceState.isListening;
    final isSpeaking = _voiceState.isSpeaking;
    final isActiveAudio = isListening || isSpeaking || _isGeneratingReply;
    final hasText = _transcriptController.text.trim().isNotEmpty;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560.0),
          child: Material(
            color: Colors.transparent,
            child: GlassCard(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8.0),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: gold.withValues(alpha: 0.15),
                          border: Border.all(color: gold.withValues(alpha: 0.4)),
                        ),
                        child: Icon(Icons.graphic_eq_rounded, color: gold, size: 20.0),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              loc.tr('voice_title'),
                              style: AppTheme.withDevanagariFallback(
                                GoogleFonts.playfairDisplay(
                                  fontSize: 18.0,
                                  fontWeight: FontWeight.w700,
                                  color: textColor,
                                ),
                              ),
                            ),
                            Text(
                              'Speech-to-Text & Voice Reply · English / हिन्दी (hi-IN) / Hinglish',
                              style: GoogleFonts.inter(
                                fontSize: 11.5,
                                color: appTheme.mutedText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 20.0),
                        color: appTheme.mutedText,
                        onPressed: () {
                          _stopListeningOrSpeaking();
                          Navigator.of(context).pop();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Voice Recognition Locale Switcher (en-US, en-IN, hi-IN)
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      _LocaleChip(
                        label: 'Auto / Hinglish (en-IN)',
                        selected: _selectedLocale == 'en-IN',
                        gold: gold,
                        textColor: textColor,
                        onTap: () => _switchLocale('en-IN'),
                      ),
                      _LocaleChip(
                        label: 'हिन्दी (hi-IN)',
                        selected: _selectedLocale == 'hi-IN',
                        gold: gold,
                        textColor: textColor,
                        onTap: () => _switchLocale('hi-IN'),
                      ),
                      _LocaleChip(
                        label: 'English (en-US)',
                        selected: _selectedLocale == 'en-US',
                        gold: gold,
                        textColor: textColor,
                        onTap: () => _switchLocale('en-US'),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Living Radial Acoustic Orb (tappable mic button)
                  GestureDetector(
                    onTap: isActiveAudio ? _stopListeningOrSpeaking : _startListening,
                    child: AnimatedBuilder(
                      animation: _pulseController,
                      builder: (context, child) {
                        final boost = isActiveAudio ? _voiceState.currentAmplitude * 0.14 : 0.0;
                        final scale = 1.0 + (_pulseController.value * 0.10) + boost;
                        final glowOpacity = isActiveAudio
                            ? (0.25 + (_pulseController.value * 0.28))
                            : 0.14;

                        return SizedBox(
                          height: 96.0,
                          width: 96.0,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Container(
                                width: 92.0 * scale,
                                height: 92.0 * scale,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: orbPrimary.withValues(
                                      alpha: isActiveAudio
                                          ? 0.35 * (1.0 - _pulseController.value * 0.6)
                                          : 0.15,
                                    ),
                                    width: 1.5,
                                  ),
                                ),
                              ),
                              Container(
                                width: 74.0 * scale,
                                height: 74.0 * scale,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      orbPrimary.withValues(alpha: glowOpacity),
                                      orbSecondary.withValues(alpha: 0.0),
                                    ],
                                  ),
                                ),
                              ),
                              Container(
                                width: 58.0,
                                height: 58.0,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    colors: [appTheme.surfaceHigh, appTheme.surface],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  border: Border.all(
                                    color: (isSpeaking
                                            ? const Color(0xFF10B981)
                                            : orbPrimary)
                                        .withValues(alpha: 0.8),
                                    width: 2.0,
                                  ),
                                ),
                                child: Center(
                                  child: Icon(
                                    isSpeaking
                                        ? Icons.volume_up_rounded
                                        : isListening
                                            ? Icons.mic_rounded
                                            : Icons.mic_none_rounded,
                                    color: isSpeaking
                                        ? const Color(0xFF10B981)
                                        : orbPrimary,
                                    size: 26.0,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),

                  // Real-time Animated Equalizer Waveform
                  AnimatedBuilder(
                    animation: _waveController,
                    builder: (context, child) {
                      return SizedBox(
                        height: 28,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(11, (index) {
                            final phase = (index * 0.45) + (_waveController.value * 2 * math.pi);
                            final amp = math.max(0.35, _voiceState.currentAmplitude);
                            final dynamicHeight = isActiveAudio
                                ? 6.0 + (math.sin(phase).abs() * 20.0 * amp)
                                : 4.0;
                            final barColor = isSpeaking
                                ? const Color(0xFF10B981)
                                : gold;

                            return Container(
                              margin: const EdgeInsets.symmetric(horizontal: 2.5),
                              width: 3.5,
                              height: dynamicHeight,
                              decoration: BoxDecoration(
                                color: barColor.withValues(alpha: isActiveAudio ? 0.9 : 0.3),
                                borderRadius: BorderRadius.circular(4.0),
                              ),
                            );
                          }),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),

                  // Status Pill + Prominent Mid-speech STOP button
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 5.0),
                        decoration: BoxDecoration(
                          color: (isSpeaking
                                  ? const Color(0xFF10B981)
                                  : isListening
                                      ? gold
                                      : appTheme.mutedText)
                              .withValues(alpha: 0.14),
                          borderRadius: AppRadius.pillBorderRadius,
                          border: Border.all(
                            color: (isSpeaking
                                    ? const Color(0xFF10B981)
                                    : isListening
                                        ? gold
                                        : appTheme.border)
                                .withValues(alpha: 0.45),
                          ),
                        ),
                        child: Text(
                          isSpeaking
                              ? 'SPEAKING RESPONSE...'
                              : _isGeneratingReply
                                  ? 'SYNTHESIZING VOICE REPLY...'
                                  : isListening
                                      ? 'LISTENING ($_selectedLocale)...'
                                      : hasText
                                          ? 'VOICE READY'
                                          : _voiceState.isSpeechSupported
                                              ? 'TAP MIC OR PICK COMMAND'
                                              : 'VOICE RECOGNITION UNSUPPORTED',
                          style: GoogleFonts.inter(
                            fontSize: 10.0,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.9,
                            color: isSpeaking
                                ? const Color(0xFF10B981)
                                : isListening
                                    ? gold
                                    : appTheme.mutedText,
                          ),
                        ),
                      ),
                      if (isActiveAudio)
                        ElevatedButton.icon(
                          key: const Key('voice_stop_button'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: appTheme.error,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            minimumSize: const Size(0, 32),
                          ),
                          onPressed: _stopListeningOrSpeaking,
                          icon: const Icon(Icons.stop_rounded, size: 16),
                          label: Text(
                            (isSpeaking || _isGeneratingReply)
                                ? loc.tr('voice_stop_speaking')
                                : loc.tr('voice_stop_listening'),
                            style: AppTheme.withDevanagariFallback(
                              GoogleFonts.inter(fontSize: 11.5, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Unsupported Platform / Browser Clear Notice
                  if (!_voiceState.isSpeechSupported &&
                      _voiceState.unsupportedMessage != null) ...[
                    Container(
                      key: const Key('voice_unsupported_banner'),
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
                        borderRadius: AppRadius.smBorderRadius,
                        border: Border.all(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.mic_off_rounded,
                            size: 18,
                            color: Color(0xFFF59E0B),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _voiceState.unsupportedMessage!,
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                height: 1.4,
                                color: textColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],

                  // Live / Editable Transcription Card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: appTheme.surface.withValues(alpha: 0.65),
                      borderRadius: AppRadius.mdBorderRadius,
                      border: Border.all(color: appTheme.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'TRANSCRIPT',
                              style: GoogleFonts.inter(
                                fontSize: 10.0,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                                color: gold,
                              ),
                            ),
                            Text(
                              'Voice: Sentinel (Executive)',
                              style: GoogleFonts.inter(
                                fontSize: 10.5,
                                color: appTheme.mutedText,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        TextField(
                          key: const Key('voice_transcript_input'),
                          controller: _transcriptController,
                          maxLines: 2,
                          minLines: 1,
                          style: GoogleFonts.inter(
                            fontSize: 14.0,
                            height: 1.45,
                            color: textColor,
                            fontWeight: FontWeight.w500,
                          ),
                          decoration: InputDecoration(
                            hintText:
                                'Speak or type e.g. "aaj ka briefing sunao", "pending tasks batao", "kal 5 baje meeting yaad dilana"...',
                            hintStyle: GoogleFonts.inter(
                              fontSize: 12.5,
                              color: appTheme.mutedText,
                            ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            contentPadding: EdgeInsets.zero,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ],
                    ),
                  ),

                  // Voice Command Reply Preview (with TTS playback)
                  if (_assistantReplyPreview != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.08),
                        borderRadius: AppRadius.smBorderRadius,
                        border: Border.all(
                          color: const Color(0xFF10B981).withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        _assistantReplyPreview!.replaceAll('### ', '').replaceAll('**', ''),
                        style: AppTheme.withDevanagariFallback(
                          GoogleFonts.inter(
                            fontSize: 12.5,
                            height: 1.45,
                            color: textColor,
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.sm),

                  // Quick Voice Command Example Chips
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: _quickCommands.map((c) {
                        return ActionChip(
                          label: Text(
                            c.label,
                            style: GoogleFonts.inter(fontSize: 11.5, color: textColor),
                          ),
                          backgroundColor: appTheme.surface,
                          side: BorderSide(color: gold.withValues(alpha: 0.3)),
                          onPressed: () {
                            _transcriptController.text = c.command;
                            setState(() {});
                            _runCommandText(c.command);
                          },
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Action Buttons Row
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    alignment: WrapAlignment.end,
                    children: [
                      GhostButton(
                        text: isListening ? 'Stop Mic' : 'Listen Again',
                        icon: isListening ? Icons.stop_rounded : Icons.mic_rounded,
                        onPressed: isListening ? _stopListeningOrSpeaking : _startListening,
                      ),
                      GhostButton(
                        text: 'Copy',
                        icon: Icons.copy_rounded,
                        onPressed: hasText ? _copyTranscript : null,
                      ),
                      GoldButton(
                        text: loc.tr('voice_send_chat'),
                        icon: Icons.send_rounded,
                        onPressed: hasText ? _sendToChat : null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LocaleChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color gold;
  final Color textColor;
  final VoidCallback onTap;

  const _LocaleChip({
    required this.label,
    required this.selected,
    required this.gold,
    required this.textColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: AppRadius.pillBorderRadius,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? gold.withValues(alpha: 0.18) : Colors.transparent,
          borderRadius: AppRadius.pillBorderRadius,
          border: Border.all(
            color: selected ? gold : gold.withValues(alpha: 0.25),
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? gold : textColor,
          ),
        ),
      ),
    );
  }
}
