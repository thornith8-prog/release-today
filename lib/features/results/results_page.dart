import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controllers/results_controller.dart';
import '../../controllers/search_bar_controller.dart';
import '../../controllers/topic_entry_controller.dart';
import '../../core/breakpoints.dart';
import '../../core/theme.dart';
import '../../data/models/chat_turn.dart';
import '../../data/repositories/news_repository.dart';
import '../../data/repositories/topic_entry_repository.dart';
import 'chat_widgets.dart';

/// Chat-style results page (single column, like ChatGPT).
///
/// - User message bubble (right): the search query / prompt.
/// - Assistant message bubble (left): the results, shown as clean result items.
///
/// Multi-turn continuous chat:
/// - When user submits a follow-up query from the search bar, it appends to
///   the current list rather than destroying the page. The new question is
///   pinned to the top of the viewport immediately while the answer loads.
class ResultsPage extends StatefulWidget {
  const ResultsPage({
    super.key,
    this.query,
    this.searchTopicId,
    this.topicId,
    this.topicName,
  });

  final String? query;
  final int? searchTopicId;
  final int? topicId;
  final String? topicName;

  bool get isTopic => topicId != null;

  String get prompt => isTopic ? (topicName ?? 'Topic') : (query ?? '');

  @override
  State<ResultsPage> createState() => _ResultsPageState();
}

class _ResultsPageState extends State<ResultsPage> {
  late final ScrollController _scroll;
  bool _hasScrolledForInitialData = false;

  @override
  void initState() {
    super.initState();
    _scroll = ScrollController();
    _syncSearchTopicContext();
    _setupSearchSubmission();
  }

  @override
  void didUpdateWidget(covariant ResultsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.topicId != widget.topicId ||
        oldWidget.query != widget.query ||
        oldWidget.isTopic != widget.isTopic) {
      _hasScrolledForInitialData = false;
    }
    _syncSearchTopicContext();
    _setupSearchSubmission();
  }

  void _syncSearchTopicContext() {
    if (!Get.isRegistered<SearchBarController>()) return;
    final activeId = widget.isTopic ? widget.topicId : widget.searchTopicId;
    Get.find<SearchBarController>().setActiveTopic(activeId);
  }

  void _setupSearchSubmission() {
    if (!Get.isRegistered<SearchBarController>()) return;
    Get.find<SearchBarController>().onSearchSubmitted = _handleSearchSubmission;
  }

  void _teardownSearchSubmission() {
    if (!Get.isRegistered<SearchBarController>()) return;
    final sbc = Get.find<SearchBarController>();
    if (sbc.onSearchSubmitted == _handleSearchSubmission) {
      sbc.onSearchSubmitted = null;
    }
  }

  /// Appends the follow-up turn and immediately pins the new question to the
  /// top of the viewport (ChatGPT-style), without waiting for the network.
  /// The answer then streams in below while history stays above.
  void _handleSearchSubmission(String query) {
    if (widget.isTopic) {
      final tag = 'topic-${widget.topicId}';
      if (Get.isRegistered<TopicEntryController>(tag: tag)) {
        final c = Get.find<TopicEntryController>(tag: tag);
        c.appendSearch(query);
        _scrollToLastPrompt(c.turns.toList());
      }
    } else {
      final tag = '${widget.query ?? ""}-${widget.searchTopicId ?? ""}';
      if (Get.isRegistered<ResultsController>(tag: tag)) {
        final c = Get.find<ResultsController>(tag: tag);
        c.appendSearch(query);
        _scrollToLastPrompt(c.turns.toList());
      }
    }
  }

  @override
  void dispose() {
    _teardownSearchSubmission();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToBottom({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final target = _scroll.position.maxScrollExtent;
      if (animate) {
        _scroll.animateTo(
          target,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      } else {
        _scroll.jumpTo(target);
      }
    });
  }

  void _scrollToLastPrompt(List<ChatTurn> turns, {bool animate = true}) {
    if (turns.isEmpty) {
      _scrollToBottom(animate: animate);
      return;
    }
    final lastTurn = turns.last;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = lastTurn.promptKey.currentContext;
      if (context == null || !_scroll.hasClients) {
        _scrollToBottom(animate: animate);
        return;
      }
      Scrollable.ensureVisible(
        context,
        alignment: 0.0,
        duration: animate ? const Duration(milliseconds: 300) : Duration.zero,
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final pad = Breakpoints.pagePadding(context);

    if (widget.isTopic) {
      return GetX<TopicEntryController>(
        tag: 'topic-${widget.topicId}',
        init: TopicEntryController(
          Get.isRegistered<ApiTopicEntryRepository>()
              ? Get.find<ApiTopicEntryRepository>()
              : Get.find<TopicEntryRepository>(),
          topicId: widget.topicId!,
        ),
        builder: (c) {
          Widget? errorView;
          if (c.error.value != null && c.turns.isEmpty && c.entries.isEmpty) {
            errorView = ChatErrorBanner(
              message: c.error.value!,
              onRetry: () {
                _hasScrolledForInitialData = false;
                c.load();
              },
            );
          }

          final effectivePrompt = (widget.topicName != null &&
                  widget.topicName!.trim().isNotEmpty &&
                  widget.topicName != 'Topic')
              ? widget.topicName!
              : (c.topicPrompt.value ?? widget.prompt);

          final isAnyLoading =
              c.isLoading.value || c.turns.any((t) => t.isLoading.value);

          if (!c.isLoading.value && c.turns.isNotEmpty && !_hasScrolledForInitialData) {
            _hasScrolledForInitialData = true;
            _scrollToLastPrompt(c.turns.toList());
          }

          return _ChatPage(
            pad: pad,
            prompt: effectivePrompt,
            topErrorView: errorView,
            turns: c.turns.toList(),
            loading: isAnyLoading,
            scrollController: _scroll,
            onRetryTurn: (turn) => c.retryTurn(turn),
            hasMore: c.hasMore,
            isLoadingMore: c.isLoadingMore.value,
            onLoadMore: c.loadMore,
          );
        },
      );
    }

    return GetX<ResultsController>(
      tag: '${widget.query ?? ""}-${widget.searchTopicId ?? ""}',
      init: ResultsController(
        query: widget.query ?? '',
        topicId: widget.searchTopicId,
        repository: Get.find<ApiNewsRepository>(),
      ),
      builder: (c) {
        Widget? errorView;
        if (c.error.value != null && c.turns.isEmpty && c.articles.isEmpty) {
          errorView = ChatErrorBanner(
            message: c.error.value!,
            onRetry: () {
              _hasScrolledForInitialData = false;
              c.load();
            },
          );
        }

        final isAnyLoading =
            c.isLoading.value || c.turns.any((t) => t.isLoading.value);

        if (!c.isLoading.value &&
            (c.turns.isNotEmpty || c.articles.isNotEmpty) &&
            !_hasScrolledForInitialData) {
          _hasScrolledForInitialData = true;
          _scrollToLastPrompt(c.turns.toList());
        }

        return _ChatPage(
          pad: pad,
          prompt: widget.prompt,
          topErrorView: errorView,
          turns: c.turns.toList(),
          loading: isAnyLoading,
          scrollController: _scroll,
          onRetryTurn: (turn) => c.retryTurn(turn),
          hasMore: false,
          isLoadingMore: false,
          onLoadMore: null,
        );
      },
    );
  }
}

/// The chat page shell: header + scrolling multi-turn conversation list,
/// centered in a readable column on wide screens, with a jump-to-latest
/// button when the user has scrolled up into history.
class _ChatPage extends StatefulWidget {
  const _ChatPage({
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
  State<_ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<_ChatPage> {
  bool _showJumpToLatest = false;

  @override
  void initState() {
    super.initState();
    widget.scrollController.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(covariant _ChatPage oldWidget) {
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
                  const CircleAvatar(
                    radius: 16,
                    backgroundColor: AppColors.badge,
                    child: Icon(Icons.auto_awesome, color: Colors.white, size: 18),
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
                            color: AppColors.ink,
                          ),
                        ),
                        Text(
                          widget.prompt,
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppColors.ink.withValues(alpha: 0.65),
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
                                foregroundColor: AppColors.badge,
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
                                style: const TextStyle(
                                  color: Colors.white,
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
                            color: Colors.white,
                            shape: const CircleBorder(
                              side: BorderSide(color: AppColors.line),
                            ),
                            elevation: 3,
                            shadowColor: const Color(0x33000000),
                            child: IconButton(
                              tooltip: 'scroll_to_latest'.tr,
                              icon: const Icon(Icons.arrow_downward,
                                  size: 18, color: AppColors.ink),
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