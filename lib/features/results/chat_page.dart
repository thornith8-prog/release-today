import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme.dart';
import '../../data/models/chat_turn.dart';
import 'chat_widgets.dart';

/// The chat page shell: header + scrolling multi-turn conversation list,
/// centered in a readable column on wide screens, with a jump-to-latest
/// button when the user has scrolled up into history.
class ChatPage extends StatefulWidget {
  const ChatPage({
    super.key,
    required this.pad,
    required this.prompt,
    required this.topErrorView,
    required this.turns,
    required this.loading,
    required this.scrollController,
    required this.onRetryTurn,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.onLoadMore,
  });

  final double pad;
  final String prompt;
  final Widget? topErrorView;
  final List<ChatTurn> turns;
  final bool loading;
  final ScrollController scrollController;
  final void Function(ChatTurn) onRetryTurn;
  final bool hasMore;
  final bool isLoadingMore;
  final VoidCallback? onLoadMore;

  @override
  State<ChatPage> createState() => ChatPageState();
}

class ChatPageState extends State<ChatPage> {
  bool _showJumpToLatest = false;

  @override
  void initState() {
    super.initState();
    widget.scrollController.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(covariant ChatPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController.removeListener(_onScroll);
      widget.scrollController.addListener(_onScroll);
    }
  }

  @override
  void dispose() {
    widget.scrollController.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    if (!widget.scrollController.hasClients) return;
    final pos = widget.scrollController.position;
    final show = pos.maxScrollExtent - pos.pixels > 300;
    if (show != _showJumpToLatest) {
      setState(() => _showJumpToLatest = show);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final pad = widget.pad;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 10),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: pad),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: context.colors.accent,
                    child: Icon(Icons.auto_awesome,
                        color: context.colors.onAccent, size: 18),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Release Today',
                          style: textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: context.colors.ink,
                          ),
                        ),
                        Text(
                          widget.prompt,
                          style: textTheme.bodyMedium?.copyWith(
                            color: context.colors.muted,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (widget.topErrorView != null) widget.topErrorView!,
            Expanded(
              child: Stack(
                children: [
                  ListView(
                    controller: widget.scrollController,
                    padding: EdgeInsets.fromLTRB(pad, 8, pad, 90),
                    children: [
                      if (widget.hasMore && widget.onLoadMore != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Center(
                            child: TextButton.icon(
                              onPressed:
                                  widget.isLoadingMore ? null : widget.onLoadMore,
                              icon: widget.isLoadingMore
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2),
                                    )
                                  : const Icon(Icons.history, size: 16),
                              label: Text(
                                widget.isLoadingMore
                                    ? 'loading_older_entries'.tr
                                    : 'load_older_entries'.tr,
                                style: const TextStyle(fontSize: 13),
                              ),
                              style: TextButton.styleFrom(
                                foregroundColor: context.colors.badge,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 10),
                              ),
                            ),
                          ),
                        ),
                      if (widget.turns.isNotEmpty)
                        for (final turn in widget.turns)
                          ChatTurnView(
                            turn: turn,
                            onRetry: widget.onRetryTurn,
                          )
                      else if (widget.loading) ...[
                        ChatAppear(
                          child: ChatBubble(
                            role: ChatRole.user,
                            child: Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 12, 16, 12),
                              child: Text(
                                widget.prompt,
                                style: TextStyle(
                                  color: context.colors.ink,
                                  fontWeight: FontWeight.w600,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        const ChatBubble(
                          role: ChatRole.assistant,
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                                horizontal: 16, vertical: 14),
                            child: ChatTypingIndicator(),
                          ),
                        ),
                      ] else
                        ChatEmpty(message: 'no_results_found'.tr),
                    ],
                  ),
                  // Jump-to-latest: appears only when scrolled up into history.
                  Positioned(
                    right: pad,
                    bottom: 16,
                    child: AnimatedScale(
                      scale: _showJumpToLatest ? 1 : 0.8,
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                      curve: Curves.easeOut,
                      child: AnimatedOpacity(
                        opacity: _showJumpToLatest ? 1 : 0,
                        duration: reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 180),
                        child: IgnorePointer(
                          ignoring: !_showJumpToLatest,
                          child: Material(
                            color: context.colors.surface,
                            shape: CircleBorder(
                              side: BorderSide(color: context.colors.line),
                            ),
                            elevation: 3,
                            shadowColor: Colors.black.withValues(alpha: 0.2),
                            child: IconButton(
                              tooltip: 'scroll_to_latest'.tr,
                              icon: Icon(Icons.arrow_downward,
                                  size: 18, color: context.colors.ink),
                              onPressed: () {
                                if (!widget.scrollController.hasClients) return;
                                widget.scrollController.animateTo(
                                  widget.scrollController
                                      .position.maxScrollExtent,
                                  duration: const Duration(milliseconds: 300),
                                  curve: Curves.easeOut,
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
