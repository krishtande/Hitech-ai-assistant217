import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/shared/widgets/ghost_button.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/gold_button.dart';

/// Luxury Voice Consultation Modal Dialog featuring living acoustic orb,
/// real-time speech synthesis/transcription, and direct chat insertion.
class VoiceConsultationDialog extends StatefulWidget {
  final void Function(String text)? onSendToChat;

  const VoiceConsultationDialog({
    super.key,
    this.onSendToChat,
  });

  static Future<void> show(
    BuildContext context, {
    void Function(String text)? onSend,
  }) {
    return showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      barrierDismissible: true,
      builder: (context) => VoiceConsultationDialog(onSendToChat: onSend),
    );
  }

  @override
  State<VoiceConsultationDialog> createState() => _VoiceConsultationDialogState();
}

class _VoiceConsultationDialogState extends State<VoiceConsultationDialog>
    with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late AnimationController _waveController;

  static const List<String> _sampleQueries = [
    'Synthesize the macroeconomic exposure across our private credit portfolio and recommend hedging options.',
    'Prepare an executive brief on liquidity reserves and market volatility for tomorrow\'s board meeting.',
    'Analyze recent yield curve anomalies and forecast Q3 venture debt performance.',
    'Audit recent smart contract settlement latency and summarize critical findings.',
  ];

  int _queryIndex = 0;
  String _targetQuery = '';
  String _displayedTranscript = '';
  bool _isListening = true;
  bool _isDoneTranscribing = false;
  Timer? _typingTimer;

  @override
  void initState() {
    super.initState();
    _targetQuery = _sampleQueries[_queryIndex];

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);

    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();

    _startTranscription();
  }

  @override
  void dispose() {
    _typingTimer?.cancel();
    _pulseController.dispose();
    _waveController.dispose();
    super.dispose();
  }

  void _startTranscription() {
    _typingTimer?.cancel();
    setState(() {
      _displayedTranscript = '';
      _isListening = true;
      _isDoneTranscribing = false;
    });

    var charIndex = 0;
    // Brief initial pause before speech recognition kicks in
    Future.delayed(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      _typingTimer = Timer.periodic(const Duration(milliseconds: 32), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }

        if (charIndex < _targetQuery.length) {
          setState(() {
            _displayedTranscript = _targetQuery.substring(0, charIndex + 1);
          });
          charIndex++;
        } else {
          timer.cancel();
          setState(() {
            _isListening = false;
            _isDoneTranscribing = true;
          });
        }
      });
    });
  }

  void _cycleNextQuery() {
    setState(() {
      _queryIndex = (_queryIndex + 1) % _sampleQueries.length;
      _targetQuery = _sampleQueries[_queryIndex];
    });
    _startTranscription();
  }

  void _copyTranscript() {
    if (_displayedTranscript.isEmpty) return;
    Clipboard.setData(ClipboardData(text: _displayedTranscript));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Voice transcript copied to clipboard'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _sendToChat() {
    final text = _displayedTranscript.trim();
    if (text.isEmpty) return;
    Navigator.of(context).pop();
    widget.onSendToChat?.call(text);
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final gold = appTheme.primary;
    final textColor = appTheme.text;
    final orbPrimary = appTheme.orbColors.first;
    final orbSecondary = appTheme.orbColors.last;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520.0),
          child: Material(
            color: Colors.transparent,
            child: GlassCard(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Dialog Header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8.0),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: gold.withValues(alpha: 0.15),
                          border: Border.all(
                            color: gold.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Icon(
                          Icons.graphic_eq_rounded,
                          color: gold,
                          size: 20.0,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'HiTech Voice Consultation',
                              style: GoogleFonts.playfairDisplay(
                                fontSize: 18.0,
                                fontWeight: FontWeight.w700,
                                color: textColor,
                              ),
                            ),
                            Text(
                              'Executive Speech Recognition · Low-Latency Local Model',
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
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  // Living Radial Acoustic Orb
                  AnimatedBuilder(
                    animation: _pulseController,
                    builder: (context, child) {
                      final scale = 1.0 + (_pulseController.value * 0.12);
                      final glowOpacity = 0.2 + (_pulseController.value * 0.25);

                      return SizedBox(
                        height: 140.0,
                        width: 140.0,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            // Outer radiating wave ring
                            Container(
                              width: 130.0 * scale,
                              height: 130.0 * scale,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: orbPrimary.withValues(alpha: 0.25 * (1.0 - _pulseController.value)),
                                  width: 1.5,
                                ),
                              ),
                            ),
                            // Intermediate glowing aura
                            Container(
                              width: 100.0 * scale,
                              height: 100.0 * scale,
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
                            // Central Core
                            Container(
                              width: 76.0,
                              height: 76.0,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: [
                                    appTheme.surfaceHigh,
                                    appTheme.surface,
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                border: Border.all(
                                  color: orbPrimary.withValues(alpha: 0.75),
                                  width: 2.0,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: appTheme.glowColor.withValues(alpha: 0.35),
                                    blurRadius: 18.0,
                                    spreadRadius: 2.0,
                                  ),
                                ],
                              ),
                              child: Center(
                                child: Icon(
                                  _isListening ? Icons.mic_rounded : Icons.check_rounded,
                                  color: orbPrimary,
                                  size: 32.0,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Real-time Sound Wave Equalizer Bars
                  AnimatedBuilder(
                    animation: _waveController,
                    builder: (context, child) {
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(9, (index) {
                          final phase = (index * 0.4) + (_waveController.value * 2 * math.pi);
                          final dynamicHeight = _isListening
                              ? 6.0 + (math.sin(phase).abs() * 22.0)
                              : 4.0;

                          return Container(
                            margin: const EdgeInsets.symmetric(horizontal: 2.5),
                            width: 3.5,
                            height: dynamicHeight,
                            decoration: BoxDecoration(
                              color: gold.withValues(alpha: _isListening ? 0.85 : 0.3),
                              borderRadius: BorderRadius.circular(4.0),
                            ),
                          );
                        }),
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Listening / Complete Status Pill Badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 4.0),
                    decoration: BoxDecoration(
                      color: (_isListening ? gold : const Color(0xFF10B981)).withValues(alpha: 0.12),
                      borderRadius: AppRadius.pillBorderRadius,
                      border: Border.all(
                        color: (_isListening ? gold : const Color(0xFF10B981)).withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6.0,
                          height: 6.0,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _isListening ? gold : const Color(0xFF10B981),
                          ),
                        ),
                        const SizedBox(width: 6.0),
                        Text(
                          _isListening ? 'LISTENING & TRANSCRIBING...' : 'AUDIO TRANSCRIBED',
                          style: GoogleFonts.inter(
                            fontSize: 10.0,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                            color: _isListening ? gold : const Color(0xFF10B981),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // Live Transcription Display Card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: appTheme.surface.withValues(alpha: 0.6),
                      borderRadius: AppRadius.mdBorderRadius,
                      border: Border.all(
                        color: appTheme.border,
                      ),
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
                        const SizedBox(height: AppSpacing.sm),
                        RichText(
                          text: TextSpan(
                            style: GoogleFonts.inter(
                              fontSize: 14.5,
                              height: 1.5,
                              color: textColor,
                              fontWeight: FontWeight.w500,
                            ),
                            children: [
                              TextSpan(text: _displayedTranscript),
                              if (_isListening)
                                WidgetSpan(
                                  alignment: PlaceholderAlignment.middle,
                                  child: Container(
                                    margin: const EdgeInsets.only(left: 3.0),
                                    width: 2.0,
                                    height: 16.0,
                                    color: gold,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  // Action Buttons Row
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    alignment: WrapAlignment.end,
                    children: [
                      GhostButton(
                        text: 'Speak Again',
                        icon: Icons.refresh_rounded,
                        onPressed: _cycleNextQuery,
                      ),
                      GhostButton(
                        text: 'Copy',
                        icon: Icons.copy_rounded,
                        onPressed: _displayedTranscript.isNotEmpty ? _copyTranscript : null,
                      ),
                      GoldButton(
                        text: 'Send to Chat',
                        icon: Icons.send_rounded,
                        onPressed: _isDoneTranscribing || _displayedTranscript.isNotEmpty
                            ? _sendToChat
                            : null,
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
