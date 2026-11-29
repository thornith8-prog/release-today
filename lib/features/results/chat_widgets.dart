import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import '../../data/models/article.dart';
import '../../data/models/chat_turn.dart';
import '../../widgets/result_tile.dart';

/// Which side of the conversation a bubble belongs to.
enum ChatRole { user, assistant }

/// One-shot fade + slide entrance for newly inserted chat content.
///
/// Animates once when first built; rebuilds with the same key/position keep
/// the finished state, so history never re-animates. [stagger] (0..0.85) delays
/// this item within the shared 420ms timeline for a streamed feel without
/// timers or layout shift. Honors the platform reduced-motion setting.
class ChatAppear extends StatelessWidget {
  const ChatAppear({
    super.key,
    required this.child,
    this.stagger = 0,
    this.slideOffset = 14,
  });

  final Widget child;
  final double stagger;
  final double slideOffset;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Interval(stagger.clamp(0.0, 0.85), 1, curve: Curves.easeOutCubic),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, slideOffset * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// A message bubble: user (right, colored) or assistant (left, card).
///
/// The assistant bubble spans the full conversation column (answers read like
/// a document); the user bubble hugs its content up to 85% of the column.
class ChatBubble extends StatelessWidget {
  const ChatBubble({super.key, required this.role, required this.child});

  final ChatRole role;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isUser = role == ChatRole.user;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: LayoutBuilder(
        builder: (context, constraints) => Container(
          width: isUser ? null : double.infinity,
          constraints: BoxConstraints(
            maxWidth: isUser ? constraints.maxWidth * 0.85 : double.infinity,
          ),
          margin: const EdgeInsets.symmetric(vertical: 2),
          decoration: BoxDecoration(
            color: isUser ? context.colors.field : context.colors.surface,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: isUser ? const Radius.circular(16) : Radius.zero,
              bottomRight: isUser ? Radius.zero : const Radius.circular(16),
            ),
            border: isUser ? null : Border.all(color: context.colors.line),
            boxShadow: isUser
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Assistant identity row: avatar, name, result-count chip and a retry action.
class ChatAssistantHeader extends StatelessWidget {
  const ChatAssistantHeader({super.key, required this.count, this.onRetry});

  final int count;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 0),
      child: Row(
        children: [
          CircleAvatar(
            radius: 11,
            backgroundColor: context.colors.accent,
            child: Icon(Icons.auto_awesome,
                color: context.colors.onAccent, size: 12),
          ),
          const SizedBox(width: 8),
          Text(
            'Release Today',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: context.colors.ink,
            ),
          ),
          const SizedBox(width: 8),
          if (count > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: context.colors.field,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: context.colors.line),
              ),
              child: Text(
                'results_count'.trParams({'count': '$count'}),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: context.colors.muted,
                ),
              ),
            ),
          const Spacer(),
          if (onRetry != null)
            IconButton(
              onPressed: onRetry,
              tooltip: 'retry'.tr,
              icon: const Icon(Icons.refresh, size: 18),
              color: context.colors.muted,
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );
  }
}

/// AI-style typing indicator: three pulsing dots while results load.
class ChatTypingIndicator extends StatefulWidget {
  const ChatTypingIndicator({super.key});

  @override
  State<ChatTypingIndicator> createState() => _ChatTypingIndicatorState();
}

class _ChatTypingIndicatorState extends State<ChatTypingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!MediaQuery.of(context).disableAnimations) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        RepaintBoundary(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(3, (i) {
                final t = (_controller.value - i * 0.18) % 1.0;
                final active = t < 0.5
                    ? Curves.easeOut.transform(t / 0.5)
                    : Curves.easeIn.transform(1 - (t - 0.5) / 0.5);
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  child: Transform.translate(
                    offset: Offset(0, -3 * active),
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: context.colors.accent
                            .withValues(alpha: 0.25 + 0.75 * active),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          'searching_news'.tr,
          style: TextStyle(
            color: context.colors.muted,
            fontSize: 13,
            fontStyle: FontStyle.italic,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

/// Error banner shown when the assistant fails to load.
class ChatErrorBanner extends StatelessWidget {
  const ChatErrorBanner({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.colors.danger.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: context.colors.danger.withValues(alpha: 0.35),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.error_outline,
                    color: context.colors.danger, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    message,
                    style: TextStyle(
                      color: context.colors.danger,
                      fontSize: 13,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: onRetry,
                style: TextButton.styleFrom(
                  foregroundColor: context.colors.danger,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text('retry'.tr),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Empty chat state when there are no results.
class ChatEmpty extends StatelessWidget {
  const ChatEmpty({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: context.colors.field,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.colors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.chat_bubble_outline,
                size: 28, color: context.colors.muted),
            const SizedBox(height: 10),
            Text(
              message,
              style: textTheme.bodyMedium?.copyWith(
                color: context.colors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One conversational turn: user prompt bubble (right) followed by the
/// assistant response (left). The response cross-fades between typing,
/// error, empty and results states while the bubble grows smoothly.
class ChatTurnView extends StatelessWidget {
  const ChatTurnView({super.key, required this.turn, required this.onRetry});

  final ChatTurn turn;
  final void Function(ChatTurn) onRetry;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return ChatAppear(
      key: ValueKey(turn.promptKey),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          ChatBubble(
            key: turn.promptKey,
            role: ChatRole.user,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    turn.prompt,
                    style: TextStyle(
                      color: context.colors.ink,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    DateFormat('hh:mm a').format(turn.timestamp.toLocal()),
                    style: TextStyle(
                      color: context.colors.muted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Obx(() {
            final String state;
            final Widget content;
            if (turn.isLoading.value && turn.articles.isEmpty) {
              state = 'typing';
              content = const ChatTypingIndicator();
              // content = const ChatBubble(
              //   role: ChatRole.assistant,
              //   child: Padding(
              //     padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              //     child: ChatTypingIndicator(),
              //   ),
              // );
            } else if (turn.error.value != null && turn.articles.isEmpty) {
              state = 'error';
              content = ChatErrorBanner(
                message: turn.error.value!,
                onRetry: () => onRetry(turn),
              );
            } else if (turn.articles.isEmpty) {
              state = 'empty';
              content = ChatEmpty(message: 'no_results_found'.tr);
            } else {
              state = 'results';
              content = ChatBubble(
                key: turn.responseKey,
                role: ChatRole.assistant,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ChatAssistantHeader(
                      count: turn.articles.length,
                      onRetry: () => onRetry(turn),
                    ),
                    const SizedBox(height: 4),
                    ChatResultItems(items: turn.articles.toList()),
                    const SizedBox(height: 8),
                  ],
                ),
              );
            }
            return AnimatedSize(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              alignment: Alignment.topLeft,
              child: AnimatedSwitcher(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.topLeft,
                  children: [
                    ...previous,
                    if (current != null) current,
                  ],
                ),
                child: KeyedSubtree(
                  key: ValueKey('$state-${turn.promptKey.hashCode}'),
                  child: content,
                ),
              ),
            );
          }),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

/// Result items inside an assistant bubble, revealed with a short stagger so
/// the answer feels streamed in. Each item animates once on insertion; later
/// rebuilds (e.g. follow-up turns) keep already-shown items static.
class ChatResultItems extends StatelessWidget {
  const ChatResultItems({super.key, required this.items});

  final List<ArticleData> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < items.length; i++)
          ChatAppear(
            key: ValueKey(items[i].url ?? items[i].title),
            stagger: (i * 0.07).clamp(0.0, 0.5),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: ResultTile(
                article: items[i],
                streamText: true,
                streamDelay: Duration(milliseconds: 120 * (i > 8 ? 8 : i)),
              ),
            ),
          ),
      ],
    );
  }
}