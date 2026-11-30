import 'package:material_ui/material_ui.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/features/chat/presentation/widgets/message_bubble.dart';
import 'package:hitech/features/chat/state/chat_state.dart';
import 'package:hitech/models/chat_message.dart';

/// Scrollable list of chat message bubbles with auto-scroll and scroll tracking
class MessageList extends StatefulWidget {
  final ChatState chatState;
  final VoidCallback? onCopy;
  final void Function(ChatMessage)? onCopyMessage;
  final VoidCallback? onRegenerate;
  final void Function(String)? onDeleteMessage;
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

  @override
  Widget build(BuildContext context) {
    final state = widget.chatState;
    final msgs = state.messages;

    // Build the item list: messages + optional thinking bubble
    final itemCount = msgs.length + (state.isThinking ? 1 : 0);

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
              );
            }

            final msg = msgs[i];
            return MessageBubble(
              key: ValueKey(msg.id),
              message: msg,
              onCopy: () => widget.onCopyMessage?.call(msg),
              onRegenerate: msg.role == MessageRole.assistant
                  ? widget.onRegenerate
                  : null,
              onDelete: () => widget.onDeleteMessage?.call(msg.id),
            );
          },
        ),
      ),
    );
  }
}
