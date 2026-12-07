import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/gold_button.dart';

class ExecutiveSummaryCard extends StatelessWidget {
  final String summary;
  final List<String> takeaways;
  final bool isDemoData;
  final VoidCallback? onConsultChat;

  const ExecutiveSummaryCard({
    super.key,
    required this.summary,
    required this.takeaways,
    this.isDemoData = true,
    this.onConsultChat,
  });

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final gold = appTheme.primary;
    final textColor = appTheme.text;
    final mutedColor = appTheme.mutedText;
    final badgeFg = gold.computeLuminance() > 0.45 ? const Color(0xFF0A0A0C) : Colors.white;

    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            children: [
              Container(
                width: 38.0,
                height: 38.0,
                decoration: BoxDecoration(
                  gradient: appTheme.brandGradient,
                  borderRadius: AppRadius.smBorderRadius,
                  boxShadow: [
                    BoxShadow(
                      color: gold.withValues(alpha: 0.25),
                      blurRadius: 12.0,
                    ),
                  ],
                ),
                child: Icon(
                  Icons.auto_awesome_rounded,
                  color: badgeFg,
                  size: 20.0,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'HITECH DAILY SUMMARY',
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.2,
                            color: gold,
                          ),
                        ),
                        if (isDemoData) ...[
                          const SizedBox(width: 8.0),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7.0, vertical: 2.0),
                            decoration: BoxDecoration(
                              color: appTheme.warning.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6.0),
                            ),
                            child: Text(
                              'Demo',
                              style: GoogleFonts.inter(
                                fontSize: 10.0,
                                fontWeight: FontWeight.w700,
                                color: appTheme.warning,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      'Overview & Key Points',
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 18.0,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Main Summary Text
          Text(
            summary,
            style: GoogleFonts.inter(
              fontSize: 14.5,
              height: 1.6,
              fontWeight: FontWeight.w400,
              color: textColor.withValues(alpha: 0.92),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // Divider
          Container(
            height: 1.0,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  gold.withValues(alpha: 0.4),
                  gold.withValues(alpha: 0.05),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Takeaways list
          Text(
            'KEY SIGNALS & TAKEAWAYS',
            style: GoogleFonts.inter(
              fontSize: 11.0,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
              color: mutedColor,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),

          ...takeaways.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 7.0, right: 10.0),
                      width: 5.0,
                      height: 5.0,
                      decoration: BoxDecoration(
                        color: gold,
                        shape: BoxShape.circle,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        item,
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          height: 1.45,
                          fontWeight: FontWeight.w500,
                          color: textColor,
                        ),
                      ),
                    ),
                  ],
                ),
              )),

          const SizedBox(height: AppSpacing.lg),

          // Action Buttons
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              GoldButton(
                text: 'Deep Dive in Chat',
                icon: Icons.chat_bubble_outline_rounded,
                onPressed: onConsultChat ?? () => context.go('/chat'),
              ),
              OutlinedButton.icon(
                onPressed: () {
                  final textToCopy = '$summary\n\nTakeaways:\n${takeaways.map((t) => '• $t').join('\n')}';
                  Clipboard.setData(ClipboardData(text: textToCopy));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Row(
                        children: [
                          Icon(Icons.check_circle_outline, color: gold, size: 18),
                          const SizedBox(width: AppSpacing.sm),
                          Text(
                            'Summary copied to clipboard',
                            style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                      behavior: SnackBarBehavior.floating,
                      duration: const Duration(seconds: 2),
                      backgroundColor: appTheme.surfaceHigh,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: gold.withValues(alpha: 0.3)),
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.copy_rounded, size: 16.0),
                label: Text(
                  'Copy Digest',
                  style: GoogleFonts.inter(fontSize: 13.0, fontWeight: FontWeight.w600),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: textColor,
                  side: BorderSide(color: appTheme.border),
                  shape: const RoundedRectangleBorder(
                    borderRadius: AppRadius.pillBorderRadius,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
