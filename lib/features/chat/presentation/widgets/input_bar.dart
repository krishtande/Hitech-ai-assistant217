import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/shared/widgets/luxury_text_field.dart';

class SlashCommandItem {
  final String command;
  final String label;
  final String description;
  final IconData icon;

  const SlashCommandItem({
    required this.command,
    required this.label,
    required this.description,
    required this.icon,
  });
}

const List<SlashCommandItem> kAvailableSlashCommands = [
  SlashCommandItem(
    command: '/image',
    label: 'Generate AI Image',
    description: 'Create 8K photorealistic & artistic images from prompts',
    icon: Icons.auto_awesome_rounded,
  ),
  SlashCommandItem(
    command: '/enhance',
    label: 'Clear & Enhance Image',
    description: 'Restore blurry or low-res photos with AI Super-Clarity',
    icon: Icons.auto_fix_high_rounded,
  ),
  SlashCommandItem(
    command: '/edit',
    label: 'Creative Photo Editor',
    description: 'Apply filters, color grading, adjustments & drawing pen',
    icon: Icons.tune_rounded,
  ),
  SlashCommandItem(
    command: '/studio',
    label: 'AI Image Studio',
    description: 'Launch full Image Generator, Enhancer & Editor Studio',
    icon: Icons.brush_rounded,
  ),
  SlashCommandItem(
    command: '/summarize',
    label: 'Executive Summary',
    description: 'Synthesize conversation or document into high-impact brief',
    icon: Icons.summarize_rounded,
  ),
  SlashCommandItem(
    command: '/plan',
    label: 'Plan My Day',
    description: 'Synthesize today\'s high-leverage operating agenda',
    icon: Icons.calendar_today_outlined,
  ),
  SlashCommandItem(
    command: '/translate',
    label: 'Translate',
    description: 'Translate input into target language with executive precision',
    icon: Icons.translate_rounded,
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
    command: '/brainstorm',
    label: 'Brainstorm Ideas',
    description: 'Generate high-divergence strategic directions and options',
    icon: Icons.psychology_alt_rounded,
  ),
  SlashCommandItem(
    command: '/prompts',
    label: 'Prompt Library',
    description: 'Open reusable executive prompt templates with variables',
    icon: Icons.auto_stories_rounded,
  ),
  SlashCommandItem(
    command: '/capture',
    label: 'Universal Capture',
    description: 'Inspect clipboard or recent clips and analyze instantly',
    icon: Icons.content_paste_go_rounded,
  ),
  SlashCommandItem(
    command: '/screen',
    label: 'Screen-Aware Help',
    description: 'One-shot desktop screen analysis & redaction studio (Ctrl+Shift+S)',
    icon: Icons.screenshot_monitor_rounded,
  ),
  SlashCommandItem(
    command: '/calc',
    label: 'Calculator & Bps',
    description: 'Instant on-device math & financial basis points (0 quota)',
    icon: Icons.calculate_rounded,
  ),
  SlashCommandItem(
    command: '/timer',
    label: 'Focus Timer',
    description: 'Set countdown focus session or reminder (0 quota)',
    icon: Icons.timer_rounded,
  ),
  SlashCommandItem(
    command: '/remember',
    label: 'Remember to Memory',
    description: 'Store statement directly into on-device Cognitive Memory',
    icon: Icons.psychology_rounded,
  ),
  SlashCommandItem(
    command: '/forget',
    label: 'Memory Safe',
    description: 'Inspect or clear on-device cognitive context repository',
    icon: Icons.cleaning_services_rounded,
  ),
  SlashCommandItem(
    command: '/persona',
    label: 'Cycle Persona',
    description: 'Advisor ↔ Strategist ↔ Operator (Ctrl+P)',
    icon: Icons.badge_rounded,
  ),
  SlashCommandItem(
    command: '/export',
    label: 'Export Session',
    description: 'Export session transcript as styled Markdown or PDF',
    icon: Icons.file_download_outlined,
  ),
  SlashCommandItem(
    command: '/briefing',
    label: 'Daily Briefing',
    description: 'Macro indicators, market sentiment & intelligence digest',
    icon: Icons.wb_sunny_outlined,
  ),
  SlashCommandItem(
    command: '/workflows',
    label: 'Automations',
    description: 'Access autonomous routines & background workflows',
    icon: Icons.bolt_rounded,
  ),
  SlashCommandItem(
    command: '/vault',
    label: 'Private Vault',
    description: 'Access zero-knowledge encrypted safe',
    icon: Icons.shield_outlined,
  ),
  SlashCommandItem(
    command: '/memory',
    label: 'Cognitive Memory',
    description: 'Inspect on-device knowledge graph and persistent facts',
    icon: Icons.all_inclusive_rounded,
  ),
  SlashCommandItem(
    command: '/voice',
    label: 'Voice Consultation',
    description: 'Launch real-time neural acoustic voice orb (Ctrl+M)',
    icon: Icons.mic_none_rounded,
  ),
  SlashCommandItem(
    command: '/quick',
    label: 'Quick Ask Sentinel',
    description: 'Open floating spotlight consultation modal (Ctrl+Space)',
    icon: Icons.flash_on_rounded,
  ),
  SlashCommandItem(
    command: '/clear',
    label: 'New Session',
    description: 'Clear chat and start fresh executive consultation',
    icon: Icons.refresh_rounded,
  ),
  SlashCommandItem(
    command: '/shortcuts',
    label: 'Commands & Shortcuts',
    description: 'View full desktop keyboard commands reference (Ctrl+/)',
    icon: Icons.keyboard_outlined,
  ),
  SlashCommandItem(
    command: '/help',
    label: 'Help & Reference',
    description: 'Comprehensive commands guide & system capabilities',
    icon: Icons.help_outline_rounded,
  ),
];

/// Multi-line input bar with Send, Stop, Attach, Mic buttons,
/// and live Slash Commands (/plan, /briefing, /clear, etc.) overlay.
class InputBar extends StatefulWidget {
  final bool isBusy;
  final bool isStreaming;
  final void Function(String text) onSend;
  final VoidCallback? onStop;
  final VoidCallback? onAttach;
  final VoidCallback? onVoice;
  final VoidCallback? onImageStudio;
  final String? hintText;
  final String? initialDraftText;
  final VoidCallback? onDraftConsumed;

  const InputBar({
    super.key,
    required this.isBusy,
    required this.isStreaming,
    required this.onSend,
    this.onStop,
    this.onAttach,
    this.onVoice,
    this.onImageStudio,
    this.hintText,
    this.initialDraftText,
    this.onDraftConsumed,
  });

  @override
  State<InputBar> createState() => _InputBarState();
}

class _InputBarState extends State<InputBar> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  bool _hasText = false;
  int _highlightedIndex = 0;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
    _applyPendingDraft(widget.initialDraftText);
    _focusNode.onKeyEvent = (node, event) {
      if (event is KeyDownEvent) {
        final isEnter = event.logicalKey == LogicalKeyboardKey.enter ||
            event.logicalKey == LogicalKeyboardKey.numpadEnter;
        final isTab = event.logicalKey == LogicalKeyboardKey.tab;
        final isShift = HardwareKeyboard.instance.isShiftPressed;
        final isDown = event.logicalKey == LogicalKeyboardKey.arrowDown;
        final isUp = event.logicalKey == LogicalKeyboardKey.arrowUp;
        final isEsc = event.logicalKey == LogicalKeyboardKey.escape;

        final filtered = _filteredCommands;
        if (_showSlashMenu && filtered.isNotEmpty) {
          if (isDown) {
            setState(() {
              _highlightedIndex = (_highlightedIndex + 1) % filtered.length;
            });
            return KeyEventResult.handled;
          }
          if (isUp) {
            setState(() {
              _highlightedIndex =
                  (_highlightedIndex - 1 + filtered.length) % filtered.length;
            });
            return KeyEventResult.handled;
          }
          if (isEsc) {
            _controller.clear();
            setState(() {
              _hasText = false;
              _highlightedIndex = 0;
            });
            return KeyEventResult.handled;
          }
          if ((isEnter && !isShift) || isTab) {
            _selectCommand(filtered[_highlightedIndex]);
            return KeyEventResult.handled;
          }
        }

        if (isEnter && !isShift) {
          _send();
          return KeyEventResult.handled;
        }
      }
      return KeyEventResult.ignored;
    };
  }

  @override
  void didUpdateWidget(covariant InputBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialDraftText != oldWidget.initialDraftText) {
      _applyPendingDraft(widget.initialDraftText);
    }
  }

  void _applyPendingDraft(String? draft) {
    if (draft == null || draft.trim().isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _controller.value = TextEditingValue(
        text: draft,
        selection: TextSelection.collapsed(offset: draft.length),
      );
      widget.onDraftConsumed?.call();
    });
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    final hasText = _controller.text.trim().isNotEmpty;
    if (hasText != _hasText) setState(() => _hasText = hasText);
    final count = _filteredCommands.length;
    if (count > 0 && _highlightedIndex >= count) {
      setState(() => _highlightedIndex = 0);
    }
  }

  bool get _showSlashMenu => _controller.text.startsWith('/');

  List<SlashCommandItem> get _filteredCommands {
    final raw = _controller.text.toLowerCase();
    return kAvailableSlashCommands.where((item) {
      if (raw == '/') return true;
      return item.command.toLowerCase().startsWith(raw) ||
          item.label.toLowerCase().contains(raw.replaceFirst('/', ''));
    }).toList();
  }

  void _selectCommand(SlashCommandItem cmd) {
    _controller.clear();
    setState(() {
      _hasText = false;
      _highlightedIndex = 0;
    });
    widget.onSend(cmd.command);
  }

  void _send() {
    final text = _controller.text.trim();
    if (text.isEmpty || widget.isBusy) return;
    _controller.clear();
    setState(() {
      _hasText = false;
      _highlightedIndex = 0;
    });
    widget.onSend(text);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final filtered = _filteredCommands;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Slash Command Suggestions Overlay
        if (_showSlashMenu && filtered.isNotEmpty)
          _buildSlashMenu(isDark, goldColor, filtered),

        // Quick Suggestion Chips (Gemini style)
        if (!_showSlashMenu && !_hasText)
          _buildQuickChips(isDark, goldColor),

        Container(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.md,
          ),
          decoration: BoxDecoration(
            color: isDark
                ? AppColors.onyxBackground.withValues(alpha: 0.95)
                : AppColors.pearlBackground.withValues(alpha: 0.97),
            border: Border(
              top: BorderSide(
                color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
              ),
            ),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // Attach button
                  _BarIcon(
                    icon: Icons.attach_file_rounded,
                    tooltip: 'Attach executive document',
                    color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                    onTap: widget.onAttach,
                  ),
                  const SizedBox(width: AppSpacing.xs),

                  // Image Studio button
                  _BarIcon(
                    icon: Icons.auto_awesome_rounded,
                    tooltip: 'AI Image Studio (Generate, Clear, Edit)',
                    color: goldColor,
                    onTap: widget.onImageStudio,
                  ),
                  const SizedBox(width: AppSpacing.xs),

                  // Text field
                  Expanded(
                    child: LuxuryTextField(
                      controller: _controller,
                      focusNode: _focusNode,
                      hintText: widget.hintText ?? 'Message HiTech or type / for commands…',
                      maxLines: 6,
                      minLines: 1,
                      keyboardType: TextInputType.multiline,
                      textInputAction: TextInputAction.newline,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),

                  // Mic button
                  _BarIcon(
                    icon: Icons.mic_none_rounded,
                    tooltip: 'Voice consultation (Ctrl+M)',
                    color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                    onTap: widget.onVoice,
                  ),
                  const SizedBox(width: AppSpacing.sm),

                  // Send or Stop button (active throughout both thinking & streaming phases)
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: (widget.isBusy || widget.isStreaming)
                        ? _StopButton(
                            key: const Key('chat_stop_generating_button'),
                            onTap: widget.onStop,
                          )
                        : _SendButton(
                            key: const ValueKey('send'),
                            enabled: _hasText && !widget.isBusy,
                            onTap: _send,
                            color: goldColor,
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuickChips(bool isDark, Color goldColor) {
    final chips = [
      (icon: Icons.currency_exchange_rounded, label: 'Gold / USD-INR', prompt: 'Aaj gold aur USD/INR rate kya hai?'),
      (icon: Icons.public_rounded, label: 'Live News', prompt: 'Abhi India mein aaj kya chal raha hai?'),
      (icon: Icons.code_rounded, label: 'Python Fix', prompt: 'Mera Python code fix aur explain karo: '),
      (icon: Icons.lightbulb_outline_rounded, label: 'Simple Explain', prompt: 'Simple Hinglish mein samjhao: '),
      (icon: Icons.translate_rounded, label: 'हिंदी Q&A', prompt: 'भारत के मुख्य मौलिक अधिकार सरल शब्दों में समझाइए'),
      (icon: Icons.auto_awesome_rounded, label: 'AI Image', prompt: '/image '),
    ];

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: Container(
          height: 32,
          margin: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, 6.0),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: chips.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final chip = chips[i];
              return InkWell(
                onTap: () {
                  _controller.text = chip.prompt;
                  _controller.selection = TextSelection.fromPosition(
                    TextPosition(offset: _controller.text.length),
                  );
                  _focusNode.requestFocus();
                  setState(() => _hasText = true);
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF1E1F24)
                        : const Color(0xFFF0F4F9),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark
                          ? const Color(0xFF33353A)
                          : const Color(0xFFE0E3E7),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(chip.icon, size: 13, color: goldColor),
                      const SizedBox(width: 5),
                      Text(
                        chip.label,
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: isDark
                              ? AppColors.ivoryText.withValues(alpha: 0.85)
                              : AppColors.darkCharcoalText.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildSlashMenu(
    bool isDark,
    Color goldColor,
    List<SlashCommandItem> commands,
  ) {
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;
    final subtextColor = isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: Container(
          margin: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.xs),
          decoration: BoxDecoration(
            color: (isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurfaceElevated).withValues(alpha: 0.98),
            borderRadius: AppRadius.mdBorderRadius,
            border: Border.all(
              color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
              width: 0.9,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.09),
                blurRadius: 18.0,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: AppRadius.mdBorderRadius,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 230),
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(vertical: 4.0),
                itemCount: commands.length,
                separatorBuilder: (_, __) => Divider(
                  height: 1.0,
                  thickness: 0.5,
                  color: (isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight).withValues(alpha: 0.35),
                ),
                itemBuilder: (context, i) {
                  final cmd = commands[i];
                  final isSelected = i == _highlightedIndex;
                  return InkWell(
                    onTap: () => _selectCommand(cmd),
                    onHover: (hovering) {
                      if (hovering) setState(() => _highlightedIndex = i);
                    },
                    child: Container(
                      color: isSelected ? goldColor.withValues(alpha: 0.12) : Colors.transparent,
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 8.0),
                      child: Row(
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? goldColor.withValues(alpha: 0.22)
                                  : goldColor.withValues(alpha: 0.12),
                              borderRadius: AppRadius.smBorderRadius,
                            ),
                            child: Icon(cmd.icon, size: 15.0, color: goldColor),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? goldColor.withValues(alpha: 0.2)
                                  : goldColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(4.0),
                            ),
                            child: Text(
                              cmd.command,
                              style: GoogleFonts.inter(
                                fontSize: 12.0,
                                fontWeight: FontWeight.w700,
                                color: goldColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  cmd.label,
                                  style: GoogleFonts.inter(
                                    fontSize: 13.0,
                                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                                    color: isSelected ? goldColor : textColor,
                                  ),
                                ),
                                Text(
                                  cmd.description,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 11.0,
                                    color: subtextColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (isSelected)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
                              decoration: BoxDecoration(
                                color: goldColor.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(4.0),
                                border: Border.all(color: goldColor.withValues(alpha: 0.35), width: 0.6),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Execute',
                                    style: GoogleFonts.inter(fontSize: 10.0, fontWeight: FontWeight.w700, color: goldColor),
                                  ),
                                  const SizedBox(width: 3.0),
                                  Icon(Icons.keyboard_return_rounded, size: 12.0, color: goldColor),
                                ],
                              ),
                            )
                          else
                            Icon(Icons.keyboard_return_rounded, size: 14.0, color: subtextColor.withValues(alpha: 0.4)),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BarIcon extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback? onTap;

  const _BarIcon({
    required this.icon,
    required this.tooltip,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Icon(icon, size: 20.0, color: color),
        ),
      ),
    );
  }
}

class _SendButton extends StatelessWidget {
  final bool enabled;
  final VoidCallback onTap;
  final Color color;

  const _SendButton({
    super.key,
    required this.enabled,
    required this.onTap,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: enabled ? 1.0 : 0.35,
      duration: const Duration(milliseconds: 200),
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            gradient: enabled ? AppColors.goldGradient : null,
            color: enabled ? null : AppColors.mutedGreyText.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(12),
            boxShadow: enabled
                ? [
                    BoxShadow(
                      color: AppColors.champagneGold.withValues(alpha: 0.3),
                      blurRadius: 10,
                    ),
                  ]
                : null,
          ),
          child: const Icon(
            Icons.arrow_upward_rounded,
            size: 20,
            color: Color(0xFF0A0A0C),
          ),
        ),
      ),
    );
  }
}

class _StopButton extends StatelessWidget {
  final VoidCallback? onTap;

  const _StopButton({super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Stop generating',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFE53935).withValues(alpha: 0.15),
              border: Border.all(
                color: const Color(0xFFE53935).withValues(alpha: 0.5),
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.stop_rounded,
              size: 20,
              color: Color(0xFFE53935),
            ),
          ),
        ),
      ),
    );
  }
}
