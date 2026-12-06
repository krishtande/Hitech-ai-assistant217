import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/chat/presentation/widgets/message_bubble.dart';
import 'package:hitech/features/chat/state/chat_state.dart';
import 'package:hitech/models/chat_message.dart';

/// Scrollable list of chat message bubbles with auto-scroll, stop support,
/// and 3 contextual follow-up suggestion chips after completed assistant answers.
class MessageList extends StatefulWidget {
  final ChatState chatState;
  final VoidCallback? onCopy;
  final void Function(ChatMessage)? onCopyMessage;
  final void Function(String? targetMessageId)? onRegenerate;
  final void Function(String)? onDeleteMessage;
  final void Function(String suggestion)? onFollowUpTap;
  final VoidCallback? onStop;
  final void Function(bool)? onScrolledUpChanged;
  final ScrollController scrollController;

  const MessageList({
    super.key,
    required this.chatState,
    required this.scrollController,
    this.onCopy,
    this.onCopyMessage,
    this.onRegenerate,
    this.onDeleteMessage,
    this.onFollowUpTap,
    this.onStop,
    this.onScrolledUpChanged,
  });

  @override
  State<MessageList> createState() => _MessageListState();
}

class _MessageListState extends State<MessageList> {
  bool _isScrolledUp = false;

  @override
  void initState() {
    super.initState();
    widget.scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    widget.scrollController.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    final sc = widget.scrollController;
    if (!sc.hasClients) return;
    final distanceFromBottom =
        sc.position.maxScrollExtent - sc.position.pixels;
    final isScrolledUp = distanceFromBottom > 120;
    if (isScrolledUp != _isScrolledUp) {
      _isScrolledUp = isScrolledUp;
    }
    widget.onScrolledUpChanged?.call(isScrolledUp);
  }

  @override
  void didUpdateWidget(covariant MessageList oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Never hijack scroll if user manually scrolled up
    if (_isScrolledUp) return;

    if (widget.chatState.isStreaming) {
      _jumpToBottom();
    } else if (widget.chatState.isThinking ||
        widget.chatState.messages.length > oldWidget.chatState.messages.length) {
      _animateToBottom();
    }
  }

  void _jumpToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.scrollController.hasClients && !_isScrolledUp) {
        widget.scrollController.jumpTo(
          widget.scrollController.position.maxScrollExtent,
        );
      }
    });
  }

  void _animateToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.scrollController.hasClients && !_isScrolledUp) {
        widget.scrollController.animateTo(
          widget.scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  bool get _showFollowUps {
    final s = widget.chatState;
    if (s.isBusy || s.error != null || s.followUpSuggestions.isEmpty) {
      return false;
    }
    if (s.messages.isEmpty) return false;
    final last = s.messages.last;
    return last.role == MessageRole.assistant && last.status == MessageStatus.done;
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.chatState;
    final msgs = state.messages;
    final showFollowUps = _showFollowUps;

    // Build item list: messages + optional thinking bubble OR optional follow-up chips footer
    final itemCount = msgs.length + (state.isThinking ? 1 : 0) + (showFollowUps ? 1 : 0);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: ListView.builder(
          controller: widget.scrollController,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.lg,
          ),
          itemCount: itemCount,
          itemBuilder: (ctx, i) {
            // Thinking bubble at the end
            if (i == msgs.length && state.isThinking) {
              return MessageBubble(
                key: const ValueKey('thinking'),
                message: ChatMessage(
                  id: '__thinking__',
                  role: MessageRole.assistant,
                  text: '',
                  createdAt: DateTime.now(),
                  status: MessageStatus.streaming,
                ),
                isThinking: true,
                onStop: widget.onStop,
              );
            }

            // Follow-up suggestion chips after last completed assistant answer
            if (showFollowUps && i == msgs.length + (state.isThinking ? 1 : 0)) {
              return _FollowUpSuggestionsSection(
                suggestions: state.followUpSuggestions,
                onTapSuggestion: widget.onFollowUpTap,
              );
            }

            final msg = msgs[i];
            final isActiveStreamingBubble =
                msg.role == MessageRole.assistant && msg.status == MessageStatus.streaming;
            return MessageBubble(
              key: ValueKey(msg.id),
              message: msg,
              onCopy: () => widget.onCopyMessage?.call(msg),
              onRegenerate: msg.role == MessageRole.assistant && widget.onRegenerate != null
                  ? () => widget.onRegenerate!(msg.id)
                  : null,
              onDelete: () => widget.onDeleteMessage?.call(msg.id),
              onStop: isActiveStreamingBubble ? widget.onStop : null,
            );
          },
        ),
      ),
    );
  }
}

class _FollowUpSuggestionsSection extends StatelessWidget {
  final List<String> suggestions;
  final void Function(String suggestion)? onTapSuggestion;

  const _FollowUpSuggestionsSection({
    required this.suggestions,
    this.onTapSuggestion,
  });

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    return Padding(
      key: const Key('followup_suggestions_row'),
      padding: const EdgeInsets.only(left: 38.0, top: 8.0, bottom: 6.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.auto_awesome_rounded, size: 12.0, color: appTheme.primary),
              const SizedBox(width: 5.0),
              Text(
                'Suggested follow-ups',
                style: GoogleFonts.inter(
                  fontSize: 11.0,
                  fontWeight: FontWeight.w600,
                  color: appTheme.mutedText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6.0),
          Wrap(
            spacing: 8.0,
            runSpacing: 8.0,
            children: List.generate(suggestions.length, (idx) {
              final text = suggestions[idx];
              return Material(
                color: Colors.transparent,
                child: InkWell(
                  key: Key('followup_chip_$idx'),
                  onTap: onTapSuggestion == null ? null : () => onTapSuggestion!(text),
                  borderRadius: AppRadius.pillBorderRadius,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11.0,
                      vertical: 6.0,
                    ),
                    decoration: BoxDecoration(
                      color: appTheme.surface,
                      borderRadius: AppRadius.pillBorderRadius,
                      border: Border.all(
                        color: appTheme.primary.withValues(alpha: 0.35),
                        width: 0.9,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            text,
                            style: GoogleFonts.inter(
                              fontSize: 12.0,
                              fontWeight: FontWeight.w500,
                              color: appTheme.text,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6.0),
                        Icon(
                          Icons.north_east_rounded,
                          size: 12.5,
                          color: appTheme.primary,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
