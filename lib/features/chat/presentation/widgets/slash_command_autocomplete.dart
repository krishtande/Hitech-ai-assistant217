import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';

class SlashCommandItem {
  final String command;
  final String label;
  final String description;
  final IconData icon;
  final bool isLocal; // Instant on-device tool requiring 0 quota

  const SlashCommandItem({
    required this.command,
    required this.label,
    required this.description,
    required this.icon,
    this.isLocal = false,
  });
}

/// Floating glassmorphic autocomplete popup for slash commands
class SlashCommandAutocomplete extends StatelessWidget {
  final String filter;
  final ValueChanged<SlashCommandItem> onSelect;
  final VoidCallback onDismiss;

  const SlashCommandAutocomplete({
    super.key,
    required this.filter,
    required this.onSelect,
    required this.onDismiss,
  });

  static const List<SlashCommandItem> allCommands = [
    SlashCommandItem(
      command: '/summarize',
      label: 'Summarize',
      description: 'Synthesize conversation or document into an executive brief',
      icon: Icons.summarize_rounded,
    ),
    SlashCommandItem(
      command: '/forex',
      label: 'Forex Market Calendar',
      description: 'Investing.com live economic releases, FOMC, CPI & central bank schedule',
      icon: Icons.candlestick_chart_rounded,
    ),
    SlashCommandItem(
      command: '/calendar',
      label: 'Economic Calendar',
      description: 'Dual US / Indian Standard Time macroeconomic release schedule',
      icon: Icons.event_available_rounded,
    ),
    SlashCommandItem(
      command: '/plan',
      label: 'Plan My Day',
      description: 'Generate structured executive daily schedule and tasks',
      icon: Icons.calendar_today_rounded,
    ),
    SlashCommandItem(
      command: '/calc',
      label: 'Calculator',
      description: 'Instant on-device math & basis points conversion (0 quota)',
      icon: Icons.calculate_rounded,
      isLocal: true,
    ),
    SlashCommandItem(
      command: '/timer',
      label: 'Focus Timer',
      description: 'Set countdown focus session or reminder (0 quota)',
      icon: Icons.timer_rounded,
      isLocal: true,
    ),
    SlashCommandItem(
      command: '/prompts',
      label: 'Prompt Library',
      description: 'Open reusable executive prompt templates with variables',
      icon: Icons.auto_stories_rounded,
      isLocal: true,
    ),
    SlashCommandItem(
      command: '/capture',
      label: 'Universal Capture',
      description: 'Inspect clipboard or recent clips and analyze instantly',
      icon: Icons.content_paste_go_rounded,
      isLocal: true,
    ),
    SlashCommandItem(
      command: '/screen',
      label: 'Screen-Aware Help',
      description: 'One-shot desktop screen analysis & redaction studio',
      icon: Icons.screenshot_monitor_rounded,
      isLocal: true,
    ),
    SlashCommandItem(
      command: '/remember',
      label: 'Remember to Memory',
      description: 'Store statement directly into on-device Cognitive Memory',
      icon: Icons.psychology_rounded,
      isLocal: true,
    ),
    SlashCommandItem(
      command: '/forget',
      label: 'Forget / Memory Safe',
      description: 'Open cognitive memory repository to inspect or wipe context',
      icon: Icons.cleaning_services_rounded,
      isLocal: true,
    ),
    SlashCommandItem(
      command: '/persona',
      label: 'Switch Persona',
      description: 'Cycle between Executive Advisor, Chief Strategist, and Operations',
      icon: Icons.badge_rounded,
      isLocal: true,
    ),
    SlashCommandItem(
      command: '/rewrite',
      label: 'Executive Rewrite',
      description: 'Polish drafted prose into authoritative, concise phrasing',
      icon: Icons.edit_note_rounded,
    ),
    SlashCommandItem(
      command: '/explain',
      label: 'Explain Simply',
      description: 'Deconstruct complex technical or financial concepts',
      icon: Icons.lightbulb_outline_rounded,
    ),
    SlashCommandItem(
      command: '/translate',
      label: 'Translate',
      description: 'Translate input into target language with executive precision',
      icon: Icons.translate_rounded,
    ),
    SlashCommandItem(
      command: '/brainstorm',
      label: 'Brainstorm Ideas',
      description: 'Generate high-divergence strategic directions and options',
      icon: Icons.psychology_alt_rounded,
    ),
    SlashCommandItem(
      command: '/export',
      label: 'Export Session',
      description: 'Export session transcript as styled Markdown or PDF',
      icon: Icons.file_download_outlined,
      isLocal: true,
    ),
    SlashCommandItem(
      command: '/vault',
      label: 'Private Vault',
      description: 'Access AES-256-GCM zero-knowledge encrypted safe',
      icon: Icons.lock_outline_rounded,
      isLocal: true,
    ),
    SlashCommandItem(
      command: '/briefing',
      label: 'Executive Briefing',
      description: 'Open macro intelligence and real-time market tracker',
      icon: Icons.wb_sunny_outlined,
      isLocal: true,
    ),
    SlashCommandItem(
      command: '/clear',
      label: 'Clear / New Session',
      description: 'Reset active chat context for fresh consultation',
      icon: Icons.refresh_rounded,
      isLocal: true,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final goldColor = appTheme.primary;
    final textColor = appTheme.text;
    final subtextColor = appTheme.mutedText;
    final bgColor = appTheme.surfaceHigh;
    final borderColor = appTheme.border;
    final isDark = appTheme.isDark;

    final query = filter.startsWith('/') ? filter.substring(1).toLowerCase() : filter.toLowerCase();
    final matching = allCommands.where((cmd) {
      final name = cmd.command.substring(1).toLowerCase();
      return name.contains(query) || cmd.label.toLowerCase().contains(query);
    }).toList();

    if (matching.isEmpty) return const SizedBox.shrink();

    return Container(
      constraints: const BoxConstraints(maxHeight: 280, maxWidth: 440),
      margin: const EdgeInsets.only(bottom: AppSpacing.xs, left: AppSpacing.md, right: AppSpacing.md),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: AppRadius.mdBorderRadius,
        border: Border.all(color: borderColor, width: 1.0),
        boxShadow: isDark
            ? AppShadows.goldAura(opacity: 0.14, blur: 22)
            : AppShadows.cardShadow(opacity: 0.1),
      ),
      child: ClipRRect(
        borderRadius: AppRadius.mdBorderRadius,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 8.0),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: borderColor, width: 0.6)),
              ),
              child: Row(
                children: [
                  Icon(Icons.terminal_rounded, size: 14.0, color: goldColor),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    'EXECUTIVE COMMAND SENTINEL',
                    style: GoogleFonts.firaCode(
                      fontSize: 10.0,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                      color: goldColor,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${matching.length} commands',
                    style: GoogleFonts.inter(fontSize: 10.0, color: subtextColor),
                  ),
                ],
              ),
            ),

            // Command items list
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(vertical: 4.0),
                itemCount: matching.length,
                separatorBuilder: (_, __) => Divider(color: borderColor.withValues(alpha: 0.25), height: 1.0),
                itemBuilder: (context, index) {
                  final cmd = matching[index];

                  return InkWell(
                    onTap: () => onSelect(cmd),
                    hoverColor: goldColor.withValues(alpha: 0.08),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 8.0),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6.0),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: goldColor.withValues(alpha: 0.12),
                            ),
                            child: Icon(cmd.icon, size: 15.0, color: goldColor),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      cmd.command,
                                      style: GoogleFonts.firaCode(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: goldColor,
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    Text(
                                      '• ${cmd.label}',
                                      style: GoogleFonts.inter(
                                        fontSize: 12.0,
                                        fontWeight: FontWeight.w600,
                                        color: textColor,
                                      ),
                                    ),
                                    if (cmd.isLocal) ...[
                                      const SizedBox(width: AppSpacing.xs),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 5.0, vertical: 1.0),
                                        decoration: BoxDecoration(
                                          color: goldColor.withValues(alpha: 0.1),
                                          borderRadius: AppRadius.pillBorderRadius,
                                        ),
                                        child: Text(
                                          'LOCAL',
                                          style: GoogleFonts.inter(
                                            fontSize: 8.5,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 0.5,
                                            color: goldColor,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 1.0),
                                Text(
                                  cmd.description,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(fontSize: 11.0, color: subtextColor),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
