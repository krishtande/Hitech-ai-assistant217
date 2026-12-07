import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/ai/prompts/system_prompt.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/utils/external_link_opener.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/core/theme/app_theme.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/chat/presentation/widgets/executive_plan_card.dart';
import 'package:hitech/features/chat/presentation/widgets/gemini_sparkle.dart';
import 'package:hitech/features/chat/presentation/widgets/message_markdown.dart';
import 'package:hitech/features/chat/presentation/widgets/streaming_cursor.dart';
import 'package:hitech/features/chat/presentation/widgets/thinking_indicator.dart';
import 'package:hitech/features/chat/state/chat_controller.dart';
import 'package:hitech/features/documents/presentation/widgets/citation_excerpt_sheet.dart';
import 'package:hitech/features/documents/state/document_controller.dart';
import 'package:hitech/features/documents/state/document_library_controller.dart';
import 'package:hitech/features/shell/presentation/widgets/shortcuts_cheat_sheet_dialog.dart';
import 'package:hitech/features/voice/services/voice_service.dart';
import 'package:hitech/models/chat_message.dart';
import 'package:hitech/shared/widgets/glass_card.dart';

/// A single chat message bubble — user (gold-tinted, right) or assistant (glass, left)
class MessageBubble extends ConsumerStatefulWidget {
  final ChatMessage message;
  final bool isThinking; // For the synthetic "thinking" assistant bubble
  final VoidCallback? onCopy;
  final VoidCallback? onRegenerate;
  final VoidCallback? onDelete;
  final VoidCallback? onStop;

  const MessageBubble({
    super.key,
    required this.message,
    this.isThinking = false,
    this.onCopy,
    this.onRegenerate,
    this.onDelete,
    this.onStop,
  });

  @override
  ConsumerState<MessageBubble> createState() => _MessageBubbleState();
}

class _MessageBubbleState extends ConsumerState<MessageBubble>
    with SingleTickerProviderStateMixin {
  late AnimationController _entryCtrl;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;
  bool _actionsVisible = false;
  bool _copied = false;
  bool _isExpanded = false;
  Timer? _copiedResetTimer;

  @override
  void initState() {
    super.initState();
    _entryCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    )..forward();

    _fadeAnim = CurvedAnimation(parent: _entryCtrl, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _entryCtrl, curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _copiedResetTimer?.cancel();
    _entryCtrl.dispose();
    super.dispose();
  }

  void _triggerCopy() {
    if (widget.onCopy != null) {
      widget.onCopy!();
    } else {
      Clipboard.setData(ClipboardData(text: widget.message.text));
    }
    if (!mounted) return;
    _copiedResetTimer?.cancel();
    setState(() => _copied = true);
    _copiedResetTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  bool _isVeryLongAnswer(String body) {
    if (_isStreaming || widget.isThinking) return false;
    if (body.length > 1600) return true;
    return '\n'.allMatches(body).length >= 24;
  }

  bool get _isUser => widget.message.role == MessageRole.user;
  bool get _isStreaming => widget.message.status == MessageStatus.streaming;

  void _showContextMenu(BuildContext context, Offset position) {
    final appTheme = context.appTheme;

    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        position.dx,
        position.dy,
        position.dx + 1,
        position.dy + 1,
      ),
      color: appTheme.surfaceHigh,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.mdBorderRadius,
        side: BorderSide(color: appTheme.border),
      ),
      items: [
        PopupMenuItem(
          value: 'copy',
          child: Row(
            children: [
              Icon(Icons.copy_rounded, size: 16.0, color: appTheme.primary),
              const SizedBox(width: AppSpacing.sm),
              const Text('Copy Message'),
            ],
          ),
        ),
        if (!_isUser && widget.onRegenerate != null)
          PopupMenuItem(
            value: 'regenerate',
            child: Row(
              children: [
                Icon(Icons.refresh_rounded, size: 16.0, color: appTheme.primary),
                const SizedBox(width: AppSpacing.sm),
                const Text('Regenerate Response'),
              ],
            ),
          ),
        if (widget.onDelete != null)
          const PopupMenuItem(
            value: 'delete',
            child: Row(
              children: [
                Icon(Icons.delete_outline_rounded, size: 16.0, color: Color(0xFFC62828)),
                SizedBox(width: AppSpacing.sm),
                Text('Delete Message', style: TextStyle(color: Color(0xFFC62828))),
              ],
            ),
          ),
      ],
    ).then((choice) {
      if (choice == 'copy') widget.onCopy?.call();
      if (choice == 'regenerate') widget.onRegenerate?.call();
      if (choice == 'delete') widget.onDelete?.call();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return FadeTransition(
      opacity: _fadeAnim,
      child: SlideTransition(
        position: _slideAnim,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs + 2),
          child: _isUser ? _buildUserBubble(isDark) : _buildAssistantBubble(isDark),
        ),
      ),
    );
  }

  Widget _buildUserBubble(bool isDark) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // Actions (always reachable copy icon; delete appears on hover / long press)
        AnimatedOpacity(
          duration: const Duration(milliseconds: 160),
          opacity: _actionsVisible ? 1.0 : 0.45,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ActionIcon(
                key: Key('user_message_copy_button_${widget.message.id}'),
                icon: _copied ? Icons.check_rounded : Icons.copy_rounded,
                tooltip: _copied ? 'Copied!' : 'Copy',
                color: _copied
                    ? context.appTheme.primary
                    : (isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText),
                onTap: _triggerCopy,
              ),
              if (_actionsVisible && widget.onDelete != null)
                _ActionIcon(
                  icon: Icons.delete_outline_rounded,
                  tooltip: 'Delete',
                  color: Colors.redAccent.withValues(alpha: 0.7),
                  onTap: widget.onDelete,
                ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Flexible(
          child: GestureDetector(
            onLongPress: () => setState(() => _actionsVisible = !_actionsVisible),
            onSecondaryTapDown: (details) => _showContextMenu(context, details.globalPosition),
            child: MouseRegion(
              onEnter: (_) => setState(() => _actionsVisible = true),
              onExit: (_) => setState(() => _actionsVisible = false),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm + 4,
                  ),
                  decoration: BoxDecoration(
                    gradient: context.appTheme.subtleSurfaceGradient,
                    borderRadius: const BorderRadius.only(
                      topLeft: AppRadius.lgRadius,
                      topRight: AppRadius.lgRadius,
                      bottomLeft: AppRadius.lgRadius,
                      bottomRight: Radius.circular(4),
                    ),
                    border: Border.all(
                      color: context.appTheme.primary.withValues(alpha: 0.35),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: context.appTheme.glowColor.withValues(alpha: 0.10),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Builder(
                    builder: (context) {
                      final rawText = widget.message.text;
                      final docName =
                          DocumentLibraryController.extractDocumentNameFromPrompt(rawText);
                      final displayQuery =
                          DocumentLibraryController.extractUserQueryFromPrompt(rawText);
                      final textStyle = AppTheme.withDevanagariFallback(
                        GoogleFonts.inter(
                          fontSize: 15.0,
                          height: 1.6,
                          color: context.appTheme.text,
                        ),
                      );
                      if (docName == null) {
                        return Text(rawText, style: textStyle);
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: context.appTheme.primary.withValues(alpha: 0.14),
                              borderRadius: AppRadius.pillBorderRadius,
                              border: Border.all(
                                color: context.appTheme.primary.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.description_outlined,
                                    size: 13, color: context.appTheme.primary),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    docName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: context.appTheme.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(displayQuery, style: textStyle),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAssistantBubble(bool isDark) {
    final appTheme = context.appTheme;
    final goldColor = appTheme.primary;
    return Row(
      mainAxisAlignment: MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Mini "H" monogram avatar
        _HAvatar(isDark: isDark),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: GestureDetector(
            onLongPress: () => setState(() => _actionsVisible = !_actionsVisible),
            onSecondaryTapDown: (details) => _showContextMenu(context, details.globalPosition),
            child: MouseRegion(
              onEnter: (_) => setState(() => _actionsVisible = true),
              onExit: (_) => setState(() => _actionsVisible = false),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GlassCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm + 4,
                    ),
                    child: widget.isThinking
                        ? Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4.0),
                            child: Wrap(
                              spacing: 10.0,
                              runSpacing: 6.0,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                const ThinkingIndicator(),
                                if (widget.onStop != null)
                                  _InlineStopButton(onTap: widget.onStop!),
                              ],
                            ),
                          )
                        : Builder(
                            builder: (context) {
                              final extracted = AiSystemPrompt.extractOfflineBadge(
                                widget.message.text,
                              );
                              final isLong = _isVeryLongAnswer(extracted.body);
                              final markdownWidget = MessageMarkdown(
                                data: extracted.body,
                                isStreaming: _isStreaming,
                                onTapLink: (text, href, title) {
                                  final pageMatch = RegExp(
                                    r'\b(?:page|p\.)\s*(\d+)\b',
                                    caseSensitive: false,
                                  ).firstMatch(text);
                                  final citeHrefMatch = RegExp(r'#cite-(\d+)').firstMatch(href ?? '');
                                  final pageNum = int.tryParse(
                                        citeHrefMatch?.group(1) ?? pageMatch?.group(1) ?? '1',
                                      ) ??
                                      1;

                                  final activeDoc = ref.read(activeAttachedDocumentProvider) ??
                                      ref.read(documentLibraryProvider).documents.firstOrNull;
                                  final matchedChunk = activeDoc?.chunks
                                      .where((c) => c.pageNumber == pageNum)
                                      .firstOrNull;
                                  final excerpt = title.isNotEmpty
                                      ? title
                                      : matchedChunk?.text ??
                                          'Excerpt citation from source document (Page $pageNum): "$text"';

                                  CitationExcerptSheet.show(
                                    context,
                                    documentName: activeDoc?.name ?? 'Source Citation',
                                    pageNumber: pageNum,
                                    excerptText: excerpt,
                                  );
                                },
                              );

                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (extracted.hasOfflineBadge) ...[
                                    Container(
                                      key: const Key('offline_limited_answers_badge'),
                                      margin: const EdgeInsets.only(bottom: 8.0),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8.0,
                                        vertical: 3.0,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                                        borderRadius: AppRadius.pillBorderRadius,
                                        border: Border.all(
                                          color: const Color(0xFFF59E0B).withValues(alpha: 0.55),
                                          width: 0.9,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.cloud_off_rounded,
                                            size: 12.0,
                                            color: Color(0xFFD97706),
                                          ),
                                          const SizedBox(width: 5.0),
                                          Text(
                                            AiSystemPrompt.offlineModeBadge,
                                            style: GoogleFonts.inter(
                                              fontSize: 11.0,
                                              fontWeight: FontWeight.w600,
                                              color: isDark
                                                  ? const Color(0xFFFCD34D)
                                                  : const Color(0xFFB45309),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                  if (extracted.body.isNotEmpty)
                                    if (isLong && !_isExpanded)
                                      ShaderMask(
                                        shaderCallback: (bounds) => const LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            Colors.white,
                                            Colors.white,
                                            Color(0x28FFFFFF),
                                          ],
                                          stops: [0.0, 0.78, 1.0],
                                        ).createShader(bounds),
                                        blendMode: BlendMode.dstIn,
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(maxHeight: 360),
                                          child: ClipRect(
                                            child: SingleChildScrollView(
                                              physics: const NeverScrollableScrollPhysics(),
                                              child: markdownWidget,
                                            ),
                                          ),
                                        ),
                                      )
                                    else
                                      markdownWidget,
                                  if (isLong) ...[
                                    const SizedBox(height: 6.0),
                                    InkWell(
                                      key: const Key('toggle_long_answer_button'),
                                      onTap: () => setState(() => _isExpanded = !_isExpanded),
                                      borderRadius: AppRadius.pillBorderRadius,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10.0,
                                          vertical: 4.0,
                                        ),
                                        decoration: BoxDecoration(
                                          color: goldColor.withValues(alpha: 0.12),
                                          borderRadius: AppRadius.pillBorderRadius,
                                          border: Border.all(
                                            color: goldColor.withValues(alpha: 0.4),
                                            width: 0.8,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              _isExpanded
                                                  ? Icons.expand_less_rounded
                                                  : Icons.expand_more_rounded,
                                              size: 15.0,
                                              color: goldColor,
                                            ),
                                            const SizedBox(width: 4.0),
                                            Text(
                                              _isExpanded ? 'Show less' : 'Show full answer',
                                              style: GoogleFonts.inter(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                                color: goldColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                  if (widget.message.status == MessageStatus.error) ...[
                                    const SizedBox(height: 8.0),
                                    Container(
                                      key: const Key('message_interrupted_badge'),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8.0,
                                        vertical: 3.0,
                                      ),
                                      decoration: BoxDecoration(
                                        color: appTheme.error.withValues(alpha: 0.12),
                                        borderRadius: AppRadius.pillBorderRadius,
                                        border: Border.all(
                                          color: appTheme.error.withValues(alpha: 0.45),
                                          width: 0.8,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.warning_amber_rounded,
                                            size: 12.5,
                                            color: appTheme.error,
                                          ),
                                          const SizedBox(width: 4.0),
                                          Text(
                                            'Response interrupted — tap Retry or Regenerate',
                                            style: GoogleFonts.inter(
                                              fontSize: 11.0,
                                              fontWeight: FontWeight.w600,
                                              color: appTheme.error,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                  if (_isStreaming) ...[
                                    const SizedBox(height: 6.0),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const StreamingCursor(),
                                        if (widget.onStop != null) ...[
                                          const SizedBox(width: 10.0),
                                          _InlineStopButton(onTap: widget.onStop!),
                                        ],
                                      ],
                                    ),
                                  ],
                                ],
                              );
                            },
                          ),
                  ),
                  if (!widget.isThinking && widget.message.sources.isNotEmpty) ...[
                    const SizedBox(height: 6.0),
                    _buildSourcesChips(context, isDark, goldColor),
                  ],
                  if (!widget.isThinking && !widget.message.isUser)
                    Builder(
                      builder: (ctx) {
                        final activeDoc = ref.watch(activeAttachedDocumentProvider);
                        final libraryDocs = ref.watch(documentLibraryProvider).documents;
                        final text = widget.message.text;
                        final hasDocContext = activeDoc != null ||
                            text.contains('#cite-') ||
                            RegExp(r'\[(?:Source:\s*)?Page\s+\d+', caseSensitive: false).hasMatch(text);
                        if (!hasDocContext) return const SizedBox.shrink();
                        final citedPages = _extractCitedPages(text);
                        if (citedPages.isEmpty) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 6.0),
                          child: _buildDocumentPageChips(
                            ctx,
                            citedPages: citedPages,
                            activeDoc: activeDoc,
                            libraryDocs: libraryDocs,
                            isDark: isDark,
                            goldColor: goldColor,
                          ),
                        );
                      },
                    ),
                  if (widget.message.memoryUsed != null && !widget.isThinking) ...[
                    const SizedBox(height: 4.0),
                    if (widget.message.memoryUsed == 'instant_local_tool') ...[
                      InkWell(
                        onTap: () => _showInstantToolDialog(context, isDark),
                        borderRadius: AppRadius.pillBorderRadius,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                          decoration: BoxDecoration(
                            color: goldColor.withValues(alpha: 0.15),
                            borderRadius: AppRadius.pillBorderRadius,
                            border: Border.all(
                              color: goldColor.withValues(alpha: 0.45),
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.bolt_rounded,
                                size: 12.0,
                                color: goldColor,
                              ),
                              const SizedBox(width: 4.0),
                              Text(
                                'Instant (On-Device · 0 Quota)',
                                style: GoogleFonts.inter(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: goldColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ] else ...[
                      InkWell(
                        onTap: () => _showMemoryUsedDialog(context, widget.message.memoryUsed!, isDark),
                        borderRadius: AppRadius.pillBorderRadius,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                          decoration: BoxDecoration(
                            color: goldColor.withValues(alpha: 0.12),
                            borderRadius: AppRadius.pillBorderRadius,
                            border: Border.all(
                              color: goldColor.withValues(alpha: 0.35),
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.memory_rounded,
                                size: 12.0,
                                color: goldColor,
                              ),
                              const SizedBox(width: 4.0),
                              Text(
                                'Memory used',
                                style: GoogleFonts.inter(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: goldColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                  _buildInteractiveActionButtons(isDark, goldColor),
                  if (!widget.isThinking && !_isStreaming)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xs + 2),
                      child: _buildAssistantFooterBar(context, isDark, goldColor),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAssistantFooterBar(
    BuildContext context,
    bool isDark,
    Color goldColor,
  ) {
    final appTheme = context.appTheme;
    final extracted = AiSystemPrompt.extractOfflineBadge(widget.message.text);
    final isOfflineMode = widget.message.isOffline || extracted.hasOfflineBadge;
    final isLiveSearch =
        widget.message.isLiveSearch || widget.message.sources.isNotEmpty;
    final rawModel = widget.message.modelName?.trim() ?? '';

    String? badgeLabel;
    IconData badgeIcon = Icons.auto_awesome_rounded;
    Color badgeColor = appTheme.mutedText;
    if (isOfflineMode) {
      badgeLabel = rawModel.isNotEmpty ? 'Offline · $rawModel' : 'Offline';
      badgeIcon = Icons.cloud_off_rounded;
      badgeColor = isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309);
    } else if (isLiveSearch) {
      badgeLabel = rawModel.isNotEmpty ? '$rawModel · Live search' : 'Live search';
      badgeIcon = Icons.public_rounded;
      badgeColor = goldColor;
    } else if (rawModel.isNotEmpty) {
      badgeLabel = rawModel;
      badgeIcon = Icons.auto_awesome_rounded;
      badgeColor = appTheme.mutedText;
    }

    final isSpeaking = ref.watch(
      voiceServiceProvider.select((s) => s.isSpeaking),
    );
    final iconColor = appTheme.mutedText;

    return Wrap(
      spacing: 8.0,
      runSpacing: 6.0,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (badgeLabel != null)
          Container(
            key: const Key('assistant_model_badge'),
            padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
            decoration: BoxDecoration(
              color: appTheme.surfaceHigh.withValues(alpha: 0.75),
              borderRadius: AppRadius.pillBorderRadius,
              border: Border.all(
                color: appTheme.border,
                width: 0.8,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(badgeIcon, size: 11.5, color: badgeColor),
                const SizedBox(width: 4.0),
                Text(
                  badgeLabel,
                  style: GoogleFonts.inter(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: badgeColor,
                  ),
                ),
              ],
            ),
          ),
        _FooterActionButton(
          key: const Key('message_copy_button'),
          icon: _copied ? Icons.check_rounded : Icons.copy_rounded,
          label: _copied ? 'Copied!' : 'Copy',
          tooltip: 'Copy',
          color: _copied ? goldColor : iconColor,
          onTap: _triggerCopy,
        ),
        if (widget.onRegenerate != null)
          _FooterActionButton(
            key: const Key('message_regenerate_button'),
            icon: Icons.refresh_rounded,
            label: 'Regenerate',
            tooltip: 'Regenerate',
            color: iconColor,
            onTap: widget.onRegenerate!,
          ),
        _ActionIcon(
          icon: isSpeaking ? Icons.stop_circle_rounded : Icons.volume_up_outlined,
          tooltip: isSpeaking ? 'Stop Speaking' : 'Read Aloud',
          color: isSpeaking ? appTheme.error : iconColor,
          onTap: () {
            final voiceCtrl = ref.read(voiceServiceProvider.notifier);
            if (ref.read(voiceServiceProvider).isSpeaking) {
              voiceCtrl.stopSpeaking();
            } else {
              voiceCtrl.speak(widget.message.text);
            }
          },
        ),
        if (widget.onDelete != null)
          _ActionIcon(
            icon: Icons.delete_outline_rounded,
            tooltip: 'Delete',
            color: appTheme.error.withValues(alpha: 0.75),
            onTap: widget.onDelete,
          ),
      ],
    );
  }

  List<int> _extractCitedPages(String text) {
    final matches = RegExp(
      r'(?:#cite-(\d+)|(?:\bPage|\bpage|\bp\.)\s*(\d+)\b)',
    ).allMatches(text);
    final pages = <int>[];
    for (final m in matches) {
      final raw = m.group(1) ?? m.group(2);
      final parsed = int.tryParse(raw ?? '');
      if (parsed != null && parsed > 0 && parsed <= 10000 && !pages.contains(parsed)) {
        pages.add(parsed);
      }
    }
    return pages;
  }

  Widget _buildDocumentPageChips(
    BuildContext context, {
    required List<int> citedPages,
    required dynamic activeDoc,
    required List<dynamic> libraryDocs,
    required bool isDark,
    required Color goldColor,
  }) {
    final doc = activeDoc ?? (libraryDocs.isNotEmpty ? libraryDocs.first : null);
    return Column(
      key: const Key('message_document_pages_section'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 4.0),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.menu_book_rounded, size: 12.0, color: goldColor),
              const SizedBox(width: 4.0),
              Text(
                'Source Pages',
                style: GoogleFonts.inter(
                  fontSize: 11.0,
                  fontWeight: FontWeight.w700,
                  color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                ),
              ),
            ],
          ),
        ),
        Wrap(
          spacing: 6.0,
          runSpacing: 6.0,
          children: citedPages.map((pageNum) {
            return InkWell(
              key: Key('doc_page_chip_$pageNum'),
              onTap: () {
                String excerpt = 'Referenced Page $pageNum from document.';
                String docName = doc?.name as String? ?? 'Attached Document';
                if (doc != null) {
                  final chunks = (doc.chunks as List)
                      .where((c) => c.pageNumber == pageNum)
                      .toList();
                  if (chunks.isNotEmpty) {
                    excerpt = chunks
                        .take(3)
                        .map((c) => c.text.toString().trim())
                        .join('\n\n---\n\n');
                  }
                }
                CitationExcerptSheet.show(
                  context,
                  documentName: docName,
                  pageNumber: pageNum,
                  excerptText: excerpt,
                );
              },
              borderRadius: AppRadius.pillBorderRadius,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                decoration: BoxDecoration(
                  color: goldColor.withValues(alpha: 0.10),
                  borderRadius: AppRadius.pillBorderRadius,
                  border: Border.all(
                    color: goldColor.withValues(alpha: 0.35),
                    width: 0.8,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.article_outlined, size: 12.0, color: goldColor),
                    const SizedBox(width: 4.0),
                    Text(
                      'Page $pageNum',
                      style: GoogleFonts.inter(
                        fontSize: 11.0,
                        fontWeight: FontWeight.w600,
                        color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildSourcesChips(BuildContext context, bool isDark, Color goldColor) {
    final sources = widget.message.sources;
    return Column(
      key: const Key('message_sources_section'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 4.0),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.public_rounded, size: 12.0, color: goldColor),
              const SizedBox(width: 4.0),
              Text(
                'Sources',
                style: GoogleFonts.inter(
                  fontSize: 11.0,
                  fontWeight: FontWeight.w700,
                  color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                ),
              ),
            ],
          ),
        ),
        Wrap(
          spacing: 6.0,
          runSpacing: 6.0,
          children: List.generate(sources.length, (index) {
            final src = sources[index];
            final domain = formatSignalUrlDomain(src.url);
            final label = src.title.trim().isNotEmpty
                ? src.title.trim()
                : (domain.isNotEmpty ? domain : src.url);
            return InkWell(
              key: Key('source_chip_$index'),
              onTap: () => openExternalSignalUrl(context, src.url),
              borderRadius: AppRadius.pillBorderRadius,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                decoration: BoxDecoration(
                  color: goldColor.withValues(alpha: 0.10),
                  borderRadius: AppRadius.pillBorderRadius,
                  border: Border.all(
                    color: goldColor.withValues(alpha: 0.35),
                    width: 0.8,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.link_rounded, size: 12.0, color: goldColor),
                    const SizedBox(width: 4.0),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 210),
                      child: Text(
                        domain.isNotEmpty && label != domain
                            ? '$label · $domain'
                            : label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 11.0,
                          fontWeight: FontWeight.w600,
                          color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  void _showMemoryUsedDialog(BuildContext context, String memoryText, bool isDark) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.lgBorderRadius,
          side: BorderSide(
            color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
          ),
        ),
        title: Row(
          children: [
            Icon(
              Icons.memory_rounded,
              color: isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep,
              size: 20.0,
            ),
            const SizedBox(width: 8.0),
            Text(
              'Memory Recalled',
              style: GoogleFonts.playfairDisplay(
                fontWeight: FontWeight.w700,
                color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                fontSize: 18.0,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This reply was shaped by your on-device persistent memory:',
              style: GoogleFonts.inter(
                fontSize: 12.0,
                color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
              ),
            ),
            const SizedBox(height: 10.0),
            Container(
              padding: const EdgeInsets.all(12.0),
              decoration: BoxDecoration(
                color: isDark ? AppColors.onyxBackground : AppColors.pearlBackground,
                borderRadius: AppRadius.mdBorderRadius,
                border: Border.all(
                  color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
                  width: 0.8,
                ),
              ),
              child: Text(
                memoryText,
                style: GoogleFonts.inter(
                  fontSize: 13.5,
                  height: 1.45,
                  fontWeight: FontWeight.w500,
                  color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Close',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                color: isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showInstantToolDialog(BuildContext context, bool isDark) {
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.lgBorderRadius,
          side: BorderSide(
            color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight,
          ),
        ),
        title: Row(
          children: [
            Icon(
              Icons.bolt_rounded,
              color: goldColor,
              size: 22.0,
            ),
            const SizedBox(width: 8.0),
            Text(
              'Instant On-Device Execution',
              style: GoogleFonts.playfairDisplay(
                fontWeight: FontWeight.w700,
                color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
                fontSize: 18.0,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This calculation / tool result was resolved entirely on-device by HiTech Smart Tools.',
              style: GoogleFonts.inter(
                fontSize: 13.0,
                color: isDark ? AppColors.ivoryText : AppColors.darkCharcoalText,
              ),
            ),
            const SizedBox(height: 12.0),
            Container(
              padding: const EdgeInsets.all(12.0),
              decoration: BoxDecoration(
                color: goldColor.withValues(alpha: 0.1),
                borderRadius: AppRadius.mdBorderRadius,
                border: Border.all(
                  color: goldColor.withValues(alpha: 0.3),
                  width: 0.8,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.check_circle_outline_rounded, size: 14.0, color: goldColor),
                      const SizedBox(width: 6.0),
                      Text(
                        '0 Cloud API tokens consumed',
                        style: GoogleFonts.inter(
                          fontSize: 12.0,
                          fontWeight: FontWeight.w600,
                          color: goldColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6.0),
                  Row(
                    children: [
                      Icon(Icons.lock_outline_rounded, size: 14.0, color: goldColor),
                      const SizedBox(width: 6.0),
                      Text(
                        'Zero data sent over the network',
                        style: GoogleFonts.inter(
                          fontSize: 12.0,
                          fontWeight: FontWeight.w600,
                          color: goldColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6.0),
                  Row(
                    children: [
                      Icon(Icons.flash_on_rounded, size: 14.0, color: goldColor),
                      const SizedBox(width: 6.0),
                      Text(
                        'Sub-millisecond instant execution',
                        style: GoogleFonts.inter(
                          fontSize: 12.0,
                          fontWeight: FontWeight.w600,
                          color: goldColor,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Understood',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                color: goldColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInteractiveActionButtons(bool isDark, Color goldColor) {
    if (widget.isThinking || _isStreaming) return const SizedBox.shrink();
    final text = widget.message.text;

    if (text.contains('AI Image Generator') ||
        text.contains('Image Studio') ||
        text.contains('Image Clarity & Enhancer') ||
        text.contains('Creative Photo Editor') ||
        text.contains('/image') ||
        text.contains('/enhance') ||
        text.contains('/edit')) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: Wrap(
          spacing: 8.0,
          runSpacing: 6.0,
          children: [
            _ExecutiveActionChip(
              icon: Icons.auto_awesome_rounded,
              label: 'Open AI Image Studio',
              goldColor: goldColor,
              isDark: isDark,
              onTap: () => context.go('/image-studio'),
            ),
            _ExecutiveActionChip(
              icon: Icons.auto_fix_high_rounded,
              label: 'Enhance & Clear Photo',
              goldColor: goldColor,
              isDark: isDark,
              onTap: () => context.go('/image-studio'),
            ),
          ],
        ),
      );
    }

    if (text.contains('Daily Schedule') ||
        text.contains('Executive Daily Schedule') ||
        text.contains('Strategic Agenda')) {
      return const ExecutivePlanCard();
    }

    if (text.contains('Morning Briefing Summary') ||
        text.contains('Morning Executive Briefing Summary')) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: _ExecutiveActionChip(
          icon: Icons.wb_sunny_rounded,
          label: 'Launch Full Briefing Dashboard',
          goldColor: goldColor,
          isDark: isDark,
          onTap: () => context.go('/briefing'),
        ),
      );
    }

    if (text.contains('Private Vault Safe')) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: _ExecutiveActionChip(
          icon: Icons.lock_open_rounded,
          label: 'Open Private Vault',
          goldColor: goldColor,
          isDark: isDark,
          onTap: () => context.go('/vault'),
        ),
      );
    }

    if (text.contains('Autonomous Strategic Workflows')) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: _ExecutiveActionChip(
          icon: Icons.bolt_rounded,
          label: 'Manage Automation Engine',
          goldColor: goldColor,
          isDark: isDark,
          onTap: () => context.go('/workflows'),
        ),
      );
    }

    if (text.contains('Cognitive Memory & Persistent Context')) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: _ExecutiveActionChip(
          icon: Icons.all_inclusive_rounded,
          label: 'Open Cognitive Memory',
          goldColor: goldColor,
          isDark: isDark,
          onTap: () => context.go('/memory'),
        ),
      );
    }

    if (text.contains('HiTech Power Commands') ||
        text.contains('HiTech Executive Power Commands')) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: Wrap(
          spacing: 8.0,
          runSpacing: 6.0,
          children: [
            _ExecutiveActionChip(
              icon: Icons.calendar_today_outlined,
              label: 'Plan My Day Now',
              goldColor: goldColor,
              isDark: isDark,
              onTap: () => ref.read(chatControllerProvider.notifier).sendMessage('Plan my day'),
            ),
            _ExecutiveActionChip(
              icon: Icons.keyboard_outlined,
              label: 'Open Desktop Cheat-Sheet',
              goldColor: goldColor,
              isDark: isDark,
              onTap: () => ShortcutsCheatSheetDialog.show(context),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }
}

class _ExecutiveActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color goldColor;
  final bool isDark;
  final VoidCallback onTap;

  const _ExecutiveActionChip({
    required this.icon,
    required this.label,
    required this.goldColor,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.pillBorderRadius,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 5.0),
          decoration: BoxDecoration(
            color: goldColor.withValues(alpha: 0.12),
            borderRadius: AppRadius.pillBorderRadius,
            border: Border.all(
              color: goldColor.withValues(alpha: 0.4),
              width: 0.9,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14.0, color: goldColor),
              const SizedBox(width: 5.0),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: goldColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HAvatar extends StatelessWidget {
  final bool isDark;
  const _HAvatar({required this.isDark});

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    return Container(
      width: 30,
      height: 30,
      margin: const EdgeInsets.only(top: 2.0),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isDark ? const Color(0xFF1E1F24) : const Color(0xFFF0F4F9),
        border: Border.all(
          color: appTheme.primary.withValues(alpha: 0.25),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF4285F4).withValues(alpha: 0.22),
            blurRadius: 8,
          ),
        ],
      ),
      child: const Center(
        child: GeminiSparkle(
          size: 17,
          animate: false,
        ),
      ),
    );
  }
}

class _InlineStopButton extends StatelessWidget {
  final VoidCallback onTap;

  const _InlineStopButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const Key('inline_stop_generating_button'),
        onTap: onTap,
        borderRadius: AppRadius.pillBorderRadius,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
          decoration: BoxDecoration(
            color: appTheme.error.withValues(alpha: 0.12),
            borderRadius: AppRadius.pillBorderRadius,
            border: Border.all(
              color: appTheme.error.withValues(alpha: 0.45),
              width: 0.9,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.stop_rounded, size: 13.5, color: appTheme.error),
              const SizedBox(width: 4.0),
              Text(
                'Stop generating',
                style: GoogleFonts.inter(
                  fontSize: 11.0,
                  fontWeight: FontWeight.w600,
                  color: appTheme.error,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FooterActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String tooltip;
  final Color color;
  final VoidCallback onTap;

  const _FooterActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.pillBorderRadius,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
            decoration: BoxDecoration(
              color: appTheme.surface.withValues(alpha: 0.6),
              borderRadius: AppRadius.pillBorderRadius,
              border: Border.all(
                color: appTheme.border.withValues(alpha: 0.8),
                width: 0.8,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 13.0, color: color),
                const SizedBox(width: 4.0),
                Text(
                  label,
                  style: GoogleFonts.inter(
                    fontSize: 11.0,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionIcon extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback? onTap;

  const _ActionIcon({
    super.key,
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
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.all(5.0),
          child: Icon(icon, size: 15.0, color: color),
        ),
      ),
    );
  }
}
