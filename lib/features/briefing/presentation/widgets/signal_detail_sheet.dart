import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/core/utils/external_link_opener.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';

/// Interactive Detail Bottom Sheet displayed when tapping any Intelligence Signal.
class SignalDetailSheet extends StatelessWidget {
  final IntelligenceSignal signal;
  final bool isPinned;
  final VoidCallback onTogglePin;
  final VoidCallback onConsultAssistant;

  const SignalDetailSheet({
    super.key,
    required this.signal,
    required this.isPinned,
    required this.onTogglePin,
    required this.onConsultAssistant,
  });

  static Future<void> show(
    BuildContext context, {
    required IntelligenceSignal signal,
    required bool isPinned,
    required VoidCallback onTogglePin,
    required VoidCallback onConsultAssistant,
  }) {
    final appTheme = context.appTheme;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: appTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24.0)),
        side: BorderSide(color: appTheme.border),
      ),
      builder: (ctx) => _SignalDetailModalWrapper(
        signal: signal,
        initialPinned: isPinned,
        onTogglePin: onTogglePin,
        onConsultAssistant: onConsultAssistant,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final impactColor = _impactColor(signal.impactLevel, appTheme);
    final btnTextColor = appTheme.primary.computeLuminance() > 0.45
        ? const Color(0xFF0A0A0C)
        : Colors.white;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22.0, 14.0, 22.0, 22.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40.0,
                height: 4.0,
                decoration: BoxDecoration(
                  color: appTheme.mutedText.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(2.0),
                ),
              ),
            ),
            const SizedBox(height: 16.0),

            // Category + Impact Badge + Pin icon
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
                  decoration: BoxDecoration(
                    color: appTheme.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10.0),
                    border: Border.all(color: appTheme.primary.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    signal.category.toUpperCase(),
                    style: GoogleFonts.inter(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: appTheme.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 8.0),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
                  decoration: BoxDecoration(
                    color: impactColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10.0),
                    border: Border.all(color: impactColor.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    '${signal.impactLevel} Impact · ${signal.impactScore.toStringAsFixed(1)}',
                    style: GoogleFonts.inter(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: impactColor,
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: isPinned ? 'Unpin Signal' : 'Pin & Save Signal',
                  onPressed: onTogglePin,
                  icon: Icon(
                    isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                    color: isPinned ? appTheme.primary : appTheme.mutedText,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12.0),

            Text(
              signal.headline,
              style: GoogleFonts.inter(
                fontSize: 19.0,
                fontWeight: FontWeight.w800,
                height: 1.3,
                color: appTheme.text,
              ),
            ),
            const SizedBox(height: 8.0),

            Text(
              '${signal.source} · ${signal.timeAgo} · ${signal.readDuration} · ${signal.confidencePercent}% Confidence',
              style: GoogleFonts.inter(
                fontSize: 12.0,
                fontWeight: FontWeight.w500,
                color: appTheme.mutedText,
              ),
            ),
            const SizedBox(height: 16.0),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16.0),
              decoration: BoxDecoration(
                color: appTheme.surfaceHigh,
                borderRadius: BorderRadius.circular(16.0),
                border: Border.all(color: appTheme.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'INTELLIGENCE BRIEF',
                    style: GoogleFonts.inter(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.9,
                      color: appTheme.primary,
                    ),
                  ),
                  const SizedBox(height: 8.0),
                  Text(
                    signal.summary,
                    style: GoogleFonts.inter(
                      fontSize: 14.0,
                      height: 1.55,
                      color: appTheme.text,
                    ),
                  ),
                  if (isSafeHttpUrl(signal.url)) ...[
                    const SizedBox(height: 12.0),
                    InkWell(
                      onTap: () => openExternalSignalUrl(context, signal.url),
                      child: Row(
                        children: [
                          Icon(Icons.link_rounded, size: 15.0, color: appTheme.primary),
                          const SizedBox(width: 6.0),
                          Expanded(
                            child: Text(
                              signal.url!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                fontSize: 12.0,
                                fontWeight: FontWeight.w600,
                                color: appTheme.primary,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18.0),

            // Bottom Action Bar
            Wrap(
              spacing: 10.0,
              runSpacing: 10.0,
              children: [
                if (isSafeHttpUrl(signal.url))
                  OutlinedButton.icon(
                    key: const Key('signal_detail_open_source_button'),
                    onPressed: () => openExternalSignalUrl(context, signal.url),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: appTheme.primary,
                      side: BorderSide(color: appTheme.primary),
                      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14.0),
                      ),
                    ),
                    icon: const Icon(Icons.open_in_new_rounded, size: 16.0),
                    label: Text(
                      'Open Original (${formatSignalUrlDomain(signal.url)})',
                    ),
                  ),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    onConsultAssistant();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: appTheme.primary,
                    foregroundColor: btnTextColor,
                    padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 12.0),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14.0),
                    ),
                  ),
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 17.0),
                  label: Text(
                    'Ask Assistant',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w700),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: onTogglePin,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: isPinned ? appTheme.primary : appTheme.text,
                    side: BorderSide(color: isPinned ? appTheme.primary : appTheme.border),
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14.0),
                    ),
                  ),
                  icon: Icon(
                    isPinned ? Icons.bookmark_added_rounded : Icons.bookmark_border_rounded,
                    size: 17.0,
                  ),
                  label: Text(isPinned ? 'Pinned' : 'Pin Signal'),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    Clipboard.setData(
                      ClipboardData(text: '${signal.headline}\n\n${signal.summary}'),
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Signal brief copied to clipboard'),
                        behavior: SnackBarBehavior.floating,
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: appTheme.text,
                    side: BorderSide(color: appTheme.border),
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14.0),
                    ),
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 16.0),
                  label: const Text('Copy'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color _impactColor(String level, AppThemeExtension appTheme) {
    switch (level.toLowerCase()) {
      case 'high':
        return appTheme.error;
      case 'medium':
        return appTheme.warning;
      default:
        return appTheme.success;
    }
  }
}

class _SignalDetailModalWrapper extends StatefulWidget {
  final IntelligenceSignal signal;
  final bool initialPinned;
  final VoidCallback onTogglePin;
  final VoidCallback onConsultAssistant;

  const _SignalDetailModalWrapper({
    required this.signal,
    required this.initialPinned,
    required this.onTogglePin,
    required this.onConsultAssistant,
  });

  @override
  State<_SignalDetailModalWrapper> createState() => _SignalDetailModalWrapperState();
}

class _SignalDetailModalWrapperState extends State<_SignalDetailModalWrapper> {
  late bool _pinned;

  @override
  void initState() {
    super.initState();
    _pinned = widget.initialPinned;
  }

  @override
  Widget build(BuildContext context) {
    return SignalDetailSheet(
      signal: widget.signal,
      isPinned: _pinned,
      onTogglePin: () {
        setState(() => _pinned = !_pinned);
        widget.onTogglePin();
      },
      onConsultAssistant: widget.onConsultAssistant,
    );
  }
}

