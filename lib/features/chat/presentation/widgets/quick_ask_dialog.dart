import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/ai/ai_provider_provider.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/data/repositories/conversation_repository.dart';
import 'package:hitech/features/chat/state/chat_controller.dart';
import 'package:hitech/features/chat/state/conversation_list_controller.dart';
import 'package:hitech/models/chat_message.dart';
import 'package:hitech/shared/widgets/ghost_button.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/gold_button.dart';
import 'package:uuid/uuid.dart';

/// Compact, floating glassmorphism Quick Ask modal dialog (<300ms appearance, autofocused)
class QuickAskDialog extends ConsumerStatefulWidget {
  const QuickAskDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      barrierDismissible: true,
      builder: (context) => const QuickAskDialog(),
    );
  }

  @override
  ConsumerState<QuickAskDialog> createState() => _QuickAskDialogState();
}

class _QuickAskDialogState extends ConsumerState<QuickAskDialog> {
  final TextEditingController _textController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  final _uuid = const Uuid();

  String _currentQuery = '';
  String _streamedReply = '';
  bool _isThinking = false;
  bool _isStreaming = false;
  StreamSubscription<String>? _streamSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _streamSub?.cancel();
    _textController.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _submit(String query) async {
    final clean = query.trim();
    if (clean.isEmpty || _isThinking || _isStreaming) return;

    setState(() {
      _currentQuery = clean;
      _streamedReply = '';
      _isThinking = true;
      _isStreaming = false;
    });

    final ai = ref.read(aiProviderProvider);
    final history = [
      ChatMessage(
        id: _uuid.v4(),
        role: MessageRole.user,
        text: clean,
        createdAt: DateTime.now(),
        status: MessageStatus.done,
      ),
    ];

    try {
      final stream = ai.streamReply(history);
      var accumulated = '';

      _streamSub = stream.listen(
        (chunk) {
          accumulated += chunk;
          setState(() {
            _isThinking = false;
            _isStreaming = true;
            _streamedReply = accumulated;
          });
          _scrollToBottom();
        },
        onDone: () {
          setState(() {
            _isThinking = false;
            _isStreaming = false;
          });
        },
        onError: (err) {
          setState(() {
            _isThinking = false;
            _isStreaming = false;
            _streamedReply = 'Error streaming response. Please try again.';
          });
        },
      );
    } catch (_) {
      setState(() {
        _isThinking = false;
        _isStreaming = false;
        _streamedReply = 'Error communicating with intelligence provider.';
      });
    }
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _continueInFullChat() async {
    if (_currentQuery.isEmpty) return;

    final repo = ref.read(conversationRepositoryProvider);
    final convId = await repo.createConversation(title: _currentQuery);

    final userMsg = ChatMessage(
      id: _uuid.v4(),
      role: MessageRole.user,
      text: _currentQuery,
      createdAt: DateTime.now().subtract(const Duration(seconds: 5)),
      status: MessageStatus.done,
    );
    await repo.saveMessage(convId, userMsg);

    if (_streamedReply.isNotEmpty) {
      final assistantMsg = ChatMessage(
        id: _uuid.v4(),
        role: MessageRole.assistant,
        text: _streamedReply,
        createdAt: DateTime.now(),
        status: MessageStatus.done,
      );
      await repo.saveMessage(convId, assistantMsg);
    }

    ref.read(conversationListControllerProvider.notifier).selectConversation(convId);
    ref.read(chatControllerProvider.notifier).loadConversation(convId);

    if (mounted) {
      Navigator.of(context).pop();
      context.go('/chat');
    }
  }

  void _copyReply() {
    if (_streamedReply.isEmpty) return;
    Clipboard.setData(ClipboardData(text: _streamedReply));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Quick Ask answer copied to clipboard'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final isDark = appTheme.isDark;
    final goldColor = appTheme.primary;
    final textColor = appTheme.text;
    final subtextColor = appTheme.mutedText;

    return Focus(
      autofocus: true,
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape) {
          Navigator.of(context).pop();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620.0, maxHeight: 520.0),
          child: GlassCard(
            blur: 24.0,
            padding: const EdgeInsets.all(AppSpacing.lg),
            borderRadius: AppRadius.lgBorderRadius,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    Container(
                      width: 32.0,
                      height: 32.0,
                      decoration: BoxDecoration(
                        color: goldColor.withValues(alpha: 0.15),
                        borderRadius: AppRadius.smBorderRadius,
                        border: Border.all(color: goldColor.withValues(alpha: 0.3)),
                      ),
                      child: Icon(Icons.bolt_rounded, color: goldColor, size: 20.0),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'QUICK ASK · EXECUTIVE SENTINEL',
                            style: GoogleFonts.inter(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.2,
                              color: goldColor,
                            ),
                          ),
                          Text(
                            'Instant On-Device Intelligence',
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 15.0,
                              fontWeight: FontWeight.w700,
                              color: textColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white10 : Colors.black12,
                        borderRadius: AppRadius.pillBorderRadius,
                      ),
                      child: Text(
                        'ESC TO CLOSE',
                        style: GoogleFonts.firaCode(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: subtextColor,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18.0),
                      color: subtextColor,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // Luxury Input Field
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 2.0),
                  decoration: BoxDecoration(
                    color: appTheme.surfaceHigh,
                    borderRadius: AppRadius.mdBorderRadius,
                    border: Border.all(
                      color: goldColor.withValues(alpha: 0.4),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: goldColor.withValues(alpha: 0.12),
                        blurRadius: 12.0,
                        spreadRadius: 0.0,
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _textController,
                          focusNode: _focusNode,
                          autofocus: true,
                          style: GoogleFonts.inter(
                            fontSize: 14.0,
                            color: textColor,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Ask HiTech anything... press Enter to stream',
                            hintStyle: GoogleFonts.inter(
                              fontSize: 13.5,
                              color: subtextColor,
                            ),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(vertical: 12.0),
                          ),
                          onSubmitted: _submit,
                        ),
                      ),
                      IconButton(
                        icon: Icon(
                          _isThinking || _isStreaming
                              ? Icons.hourglass_top_rounded
                              : Icons.arrow_forward_rounded,
                          size: 18.0,
                          color: goldColor,
                        ),
                        onPressed: () => _submit(_textController.text),
                      ),
                    ],
                  ),
                ),

                // Inline Streamed Output Area
                if (_isThinking || _streamedReply.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: appTheme.surface,
                        borderRadius: AppRadius.mdBorderRadius,
                        border: Border.all(
                          color: appTheme.border,
                        ),
                      ),
                      child: SingleChildScrollView(
                        controller: _scrollController,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_isThinking)
                              Row(
                                children: [
                                  SizedBox(
                                    width: 14.0,
                                    height: 14.0,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.0,
                                      valueColor: AlwaysStoppedAnimation<Color>(goldColor),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Text(
                                    'Synthesizing executive response...',
                                    style: GoogleFonts.inter(
                                      fontSize: 12.5,
                                      fontStyle: FontStyle.italic,
                                      color: subtextColor,
                                    ),
                                  ),
                                ],
                              )
                            else
                              MarkdownBody(
                                data: _streamedReply,
                                styleSheet: MarkdownStyleSheet(
                                  p: GoogleFonts.inter(
                                    fontSize: 13.5,
                                    height: 1.5,
                                    color: textColor,
                                  ),
                                  strong: GoogleFonts.inter(
                                    fontWeight: FontWeight.w700,
                                    color: goldColor,
                                  ),
                                  code: GoogleFonts.firaCode(
                                    fontSize: 12.0,
                                    backgroundColor: appTheme.surfaceHigh,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],

                // Action Buttons Footer
                if (_streamedReply.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      GhostButton(
                        text: 'Copy',
                        icon: Icons.copy_rounded,
                        height: 36.0,
                        onPressed: _copyReply,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      GoldButton(
                        text: 'Continue in Full Chat',
                        icon: Icons.open_in_new_rounded,
                        height: 36.0,
                        onPressed: _continueInFullChat,
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
