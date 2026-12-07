import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/chat/presentation/widgets/quick_ask_dialog.dart';
import 'package:hitech/features/chat/presentation/widgets/voice_consultation_dialog.dart';
import 'package:hitech/features/chat/state/chat_controller.dart';
import 'package:hitech/features/chat/state/conversation_list_controller.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';
import 'package:hitech/features/shell/presentation/widgets/shortcuts_cheat_sheet_dialog.dart';
import 'package:hitech/models/conversation.dart';
import 'package:hitech/features/image_studio/state/image_studio_controller.dart';
import 'package:hitech/shared/widgets/glass_card.dart';

/// Luxury Command Palette (Ctrl+K / Cmd+K) for searching conversations,
/// navigating tabs, and executing executive power commands.
class CommandPaletteDialog extends ConsumerStatefulWidget {
  const CommandPaletteDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (context) => const CommandPaletteDialog(),
    );
  }

  @override
  ConsumerState<CommandPaletteDialog> createState() => _CommandPaletteDialogState();
}

class _CommandPaletteDialogState extends ConsumerState<CommandPaletteDialog> {
  final _searchController = TextEditingController();
  final _focusNode = FocusNode();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() => _query = _searchController.text.trim().toLowerCase());
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _executeCommand(VoidCallback action) {
    Navigator.of(context).pop();
    action();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;
    final subtextColor = isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText;

    final convState = ref.watch(conversationListControllerProvider);
    final allConvs = convState.conversations;

    // Filter conversations
    final matchedConvs = _query.isEmpty
        ? allConvs.take(4).toList()
        : allConvs
            .where((c) => c.title.toLowerCase().contains(_query))
            .take(6)
            .toList();

    // Standard Executive Actions
    final staticActions = [
      _PaletteAction(
        title: 'Documents Library',
        subtitle: 'Upload PDF, TXT or Notes and ask verified Document Q&A',
        icon: Icons.folder_copy_outlined,
        category: 'NAVIGATION',
        onTap: () => context.go('/documents'),
      ),
      _PaletteAction(
        title: 'Aurora AI Suite',
        subtitle: 'Day Planner, Explain Simply, Write & Edit, Brainstorm',
        icon: Icons.auto_awesome_rounded,
        category: 'NAVIGATION',
        onTap: () => context.go('/aurora'),
      ),
      _PaletteAction(
        title: 'Plan My Day',
        subtitle: 'Synthesize today\'s high-leverage operating agenda',
        icon: Icons.calendar_today_outlined,
        category: 'COMMAND',
        onTap: () {
          ref.read(chatControllerProvider.notifier).sendMessage('Plan my day');
          context.go('/chat');
        },
      ),
      _PaletteAction(
        title: 'Daily Briefing',
        subtitle: 'Macro sentiment, market indicators & intelligence signals',
        icon: Icons.wb_sunny_outlined,
        category: 'NAVIGATION',
        onTap: () => context.go('/briefing'),
      ),
      _PaletteAction(
        title: 'Live Markets',
        subtitle: 'Live SSE Crypto, Forex, Commodities, Indices, India & US Stocks',
        icon: Icons.candlestick_chart_rounded,
        category: 'NAVIGATION',
        onTap: () => context.go('/markets'),
      ),
      _PaletteAction(
        title: 'Forex Market Calendar',
        subtitle: 'Investing.com live economic releases, FOMC, CPI, NFP & central banks',
        icon: Icons.show_chart_rounded,
        category: 'NAVIGATION',
        onTap: () => context.go('/forex-calendar'),
      ),
      _PaletteAction(
        title: 'AI Image Studio',
        subtitle: 'Generate 8K visuals, clarify & de-blur photos, creative photo editor',
        icon: Icons.auto_awesome_rounded,
        category: 'NAVIGATION',
        onTap: () => context.go('/image-studio'),
      ),
      _PaletteAction(
        title: 'Generate AI Image',
        subtitle: 'Create 8K photorealistic & cinematic imagery from text prompts',
        icon: Icons.brush_rounded,
        category: 'COMMAND',
        onTap: () {
          ref.read(imageStudioControllerProvider.notifier).setTab(0);
          context.go('/image-studio');
        },
      ),
      _PaletteAction(
        title: 'Clear & Enhance Image',
        subtitle: 'De-blur, sharpen edges, and restore clarity & HDR depth',
        icon: Icons.auto_fix_high_rounded,
        category: 'COMMAND',
        onTap: () {
          ref.read(imageStudioControllerProvider.notifier).setTab(1);
          context.go('/image-studio');
        },
      ),
      _PaletteAction(
        title: 'Creative Photo Editor',
        subtitle: 'Apply filters, brightness/contrast, saturation, warmth & drawing pen',
        icon: Icons.tune_rounded,
        category: 'COMMAND',
        onTap: () {
          ref.read(imageStudioControllerProvider.notifier).setTab(2);
          context.go('/image-studio');
        },
      ),
      _PaletteAction(
        title: 'Voice Consultation',
        subtitle: 'Launch acoustic neural speech orb (Ctrl+M)',
        icon: Icons.mic_none_rounded,
        category: 'COMMAND',
        onTap: () => VoiceConsultationDialog.show(
          context,
          onSend: (text) => ref.read(chatControllerProvider.notifier).sendMessage(text),
        ),
      ),
      _PaletteAction(
        title: 'Quick Ask Sentinel',
        subtitle: 'Spotlight mini consultation (Ctrl+Space)',
        icon: Icons.flash_on_rounded,
        category: 'COMMAND',
        onTap: () => QuickAskDialog.show(context),
      ),
      _PaletteAction(
        title: 'Autonomous Workflows',
        subtitle: 'Review automation routines & background engines',
        icon: Icons.bolt_rounded,
        category: 'NAVIGATION',
        onTap: () => context.go('/workflows'),
      ),
      _PaletteAction(
        title: 'Cognitive Memory',
        subtitle: 'Inspect saved on-device HiTech memory items',
        icon: Icons.all_inclusive_rounded,
        category: 'NAVIGATION',
        onTap: () => context.go('/memory'),
      ),
      _PaletteAction(
        title: 'Private Vault',
        subtitle: 'Encrypted zero-knowledge credential & document safe (Ctrl+L)',
        icon: Icons.shield_outlined,
        category: 'NAVIGATION',
        onTap: () => context.go('/vault'),
      ),
      _PaletteAction(
        title: 'Cycle Persona',
        subtitle: 'Switch between Friendly Advisor, Tech Strategist, Concise Helper (Ctrl+P)',
        icon: Icons.psychology_outlined,
        category: 'COMMAND',
        onTap: () {
          final settings = ref.read(settingsControllerProvider);
          final current = settings.selectedPersona;
          String nextPersona;
          if (current == 'Friendly Advisor' || current == 'Executive Advisor') {
            nextPersona = 'Tech Strategist';
          } else if (current == 'Tech Strategist') {
            nextPersona = 'Concise Helper';
          } else {
            nextPersona = 'Friendly Advisor';
          }
          ref.read(settingsControllerProvider.notifier).setSelectedPersona(nextPersona);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Switched persona to: $nextPersona'),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 2),
            ),
          );
        },
      ),
      _PaletteAction(
        title: 'Settings & Appearance',
        subtitle: 'Theme atmosphere, neural models, desktop behavior (Ctrl+,)',
        icon: Icons.tune_rounded,
        category: 'NAVIGATION',
        onTap: () => context.go('/settings'),
      ),
      _PaletteAction(
        title: 'Keyboard Shortcuts Reference',
        subtitle: 'Open full desktop command cheat sheet (Ctrl+/)',
        icon: Icons.keyboard_outlined,
        category: 'HELP',
        onTap: () => ShortcutsCheatSheetDialog.show(context),
      ),
    ];

    final matchedActions = _query.isEmpty
        ? staticActions
        : staticActions.where((a) {
            return a.title.toLowerCase().contains(_query) ||
                a.subtitle.toLowerCase().contains(_query) ||
                a.category.toLowerCase().contains(_query);
          }).toList();

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xl),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680.0, maxHeight: 620.0),
        child: GlassCard(
          blur: 24.0,
          padding: EdgeInsets.zero,
          borderRadius: AppRadius.lgBorderRadius,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Search Input Box
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                      width: 0.8,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.search_rounded, color: goldColor, size: 22.0),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        focusNode: _focusNode,
                        autofocus: true,
                        style: GoogleFonts.inter(
                          fontSize: 16.0,
                          fontWeight: FontWeight.w500,
                          color: textColor,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Type a command, page, or conversation…',
                          hintStyle: GoogleFonts.inter(
                            fontSize: 15.0,
                            color: subtextColor,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7.0, vertical: 3.0),
                      decoration: BoxDecoration(
                        color: goldColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(4.0),
                        border: Border.all(color: goldColor.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        'ESC',
                        style: GoogleFonts.inter(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: goldColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Results List
              Flexible(
                child: ListView(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  shrinkWrap: true,
                  children: [
                    // Conversations section
                    if (matchedConvs.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xs),
                        child: Text(
                          'RECENT CONVERSATIONS',
                          style: GoogleFonts.inter(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.1,
                            color: goldColor,
                          ),
                        ),
                      ),
                      ...matchedConvs.map((conv) => _buildConversationTile(conv, isDark, textColor, subtextColor, goldColor)),
                      const Divider(height: 16.0, thickness: 0.6),
                    ],

                    // Actions & Navigation section
                    if (matchedActions.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, AppSpacing.xs),
                        child: Text(
                          'HITECH COMMANDS & DESTINATIONS',
                          style: GoogleFonts.inter(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.1,
                            color: goldColor,
                          ),
                        ),
                      ),
                      ...matchedActions.map((action) => _buildActionTile(action, isDark, textColor, subtextColor, goldColor)),
                    ],

                    if (matchedConvs.isEmpty && matchedActions.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.xxl),
                        child: Column(
                          children: [
                            Icon(Icons.search_off_rounded, size: 36.0, color: subtextColor),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'No matching commands or conversations found.',
                              style: GoogleFonts.inter(fontSize: 13.5, color: subtextColor),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildConversationTile(
    Conversation conv,
    bool isDark,
    Color textColor,
    Color subtextColor,
    Color goldColor,
  ) {
    return InkWell(
      onTap: () {
        _executeCommand(() {
          ref.read(conversationListControllerProvider.notifier).selectConversation(conv.id);
          ref.read(chatControllerProvider.notifier).loadConversation(conv.id);
          context.go('/chat');
        });
      },
      hoverColor: goldColor.withValues(alpha: 0.08),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 9.0),
        child: Row(
          children: [
            Container(
              width: 32.0,
              height: 32.0,
              decoration: BoxDecoration(
                color: goldColor.withValues(alpha: 0.1),
                borderRadius: AppRadius.smBorderRadius,
              ),
              child: Icon(Icons.chat_bubble_outline_rounded, size: 16.0, color: goldColor),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    conv.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 14.0,
                      fontWeight: FontWeight.w600,
                      color: textColor,
                    ),
                  ),
                  Text(
                    '${conv.messages.length} messages',
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      color: subtextColor,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, size: 12.0, color: subtextColor),
          ],
        ),
      ),
    );
  }

  Widget _buildActionTile(
    _PaletteAction action,
    bool isDark,
    Color textColor,
    Color subtextColor,
    Color goldColor,
  ) {
    return InkWell(
      onTap: () => _executeCommand(action.onTap),
      hoverColor: goldColor.withValues(alpha: 0.08),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 9.0),
        child: Row(
          children: [
            Container(
              width: 32.0,
              height: 32.0,
              decoration: BoxDecoration(
                color: goldColor.withValues(alpha: 0.12),
                borderRadius: AppRadius.smBorderRadius,
              ),
              child: Icon(action.icon, size: 16.0, color: goldColor),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        action.title,
                        style: GoogleFonts.inter(
                          fontSize: 14.0,
                          fontWeight: FontWeight.w600,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(width: 8.0),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5.0, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: goldColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(4.0),
                        ),
                        child: Text(
                          action.category,
                          style: GoogleFonts.inter(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                            color: goldColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    action.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      color: subtextColor,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 18.0, color: subtextColor),
          ],
        ),
      ),
    );
  }
}

class _PaletteAction {
  final String title;
  final String subtitle;
  final IconData icon;
  final String category;
  final VoidCallback onTap;

  const _PaletteAction({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.category,
    required this.onTap,
  });
}
