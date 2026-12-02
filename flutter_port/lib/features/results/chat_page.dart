import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme.dart';
import '../../data/models/article.dart';
import '../../data/models/chat_turn.dart';
import '../../widgets/brand_logo.dart';
import 'chat_widgets.dart';

/// Full conversational ChatPage matching React `ChatPage.tsx`:
/// - BrandLogo + unclamped multi-line prompt header
/// - Load Older Entries button for paginated topic history
/// - Scroll-to-latest floating action button
class ChatPage extends StatefulWidget {
  const ChatPage({
    super.key,
    required this.prompt,
    required this.turns,
    required this.loading,
    required this.onRetryTurn,
    required this.onOpenArticle,
    this.topErrorView,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.onLoadMore,
  });

  final String prompt;
  final List<ChatTurn> turns;
  final bool loading;
  final ValueChanged<ChatTurn> onRetryTurn;
  final ValueChanged<ArticleData> onOpenArticle;
  final Widget? topErrorView;
  final bool hasMore;
  final bool isLoadingMore;
  final VoidCallback? onLoadMore;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final ScrollController _scrollController = ScrollController();
  bool _showJumpToLatest = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final far = (pos.maxScrollExtent - pos.pixels) > 300;
    if (far != _showJumpToLatest) {
      setState(() => _showJumpToLatest = far);
    }
  }

  void _scrollToBottom() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isWide = MediaQuery.sizeOf(context).width >= 640;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: Column(
          children: [
            // Conversation Header (multi-line unclamped prompt)
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: isWide ? 24 : 16,
                vertical: 12,
              ),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: p.line.withValues(alpha: 0.6)),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: BrandLogo(size: 32),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'app_name'.tr,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: p.ink,
                          ),
                        ),
                        if (widget.prompt.trim().isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            widget.prompt.trim(),
                            softWrap: true,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              height: 1.45,
                              color: p.muted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),

            if (widget.topErrorView != null)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  isWide ? 24 : 16,
                  12,
                  isWide ? 24 : 16,
                  0,
                ),
                child: widget.topErrorView,
              ),

            // Scrollable Chat Turns
            Expanded(
              child: Stack(
                children: [
                  ListView(
                    controller: _scrollController,
                    padding: EdgeInsets.fromLTRB(
                      isWide ? 24 : 12,
                      16,
                      isWide ? 24 : 12,
                      64,
                    ),
                    children: [
                      if (widget.hasMore && widget.onLoadMore != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Center(
                            child: OutlinedButton.icon(
                              onPressed:
                                  widget.isLoadingMore ? null : widget.onLoadMore,
                              icon: widget.isLoadingMore
                                  ? SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: p.badge,
                                      ),
                                    )
                                  : Icon(Icons.history_rounded,
                                      size: 16, color: p.badge),
                              label: Text(
                                widget.isLoadingMore
                                    ? 'loading_older_entries'.tr
                                    : 'load_older_entries'.tr,
                                style: TextStyle(color: p.badge),
                              ),
                            ),
                          ),
                        ),
                      if (widget.turns.isNotEmpty)
                        for (final turn in widget.turns)
                          ChatTurnView(
                            key: ValueKey(turn.id),
                            turn: turn,
                            onRetry: () => widget.onRetryTurn(turn),
                            onOpenArticle: widget.onOpenArticle,
                          )
                      else if (widget.loading) ...[
                        ChatBubble(
                          isUser: true,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            child: Text(
                              widget.prompt,
                              softWrap: true,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                                height: 1.45,
                                color: p.ink,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        const ChatBubble(
                          isUser: false,
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            child: ChatTypingIndicator(),
                          ),
                        ),
                      ] else
                        ChatEmpty(message: 'no_results_found'.tr),
                    ],
                  ),

                  // Jump-to-latest FAB
                  Positioned(
                    right: isWide ? 24 : 16,
                    bottom: 16,
                    child: AnimatedScale(
                      duration: const Duration(milliseconds: 150),
                      scale: _showJumpToLatest ? 1 : 0.75,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 150),
                        opacity: _showJumpToLatest ? 1 : 0,
                        child: IgnorePointer(
                          ignoring: !_showJumpToLatest,
                          child: Material(
                            color: p.surface,
                            elevation: 3,
                            shape: CircleBorder(
                              side: BorderSide(color: p.line),
                            ),
                            child: IconButton(
                              onPressed: _scrollToBottom,
                              tooltip: 'scroll_to_latest'.tr,
                              icon: Icon(
                                Icons.arrow_downward_rounded,
                                size: 18,
                                color: p.ink,
                              ),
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
