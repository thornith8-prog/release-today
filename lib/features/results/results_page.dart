import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controllers/results_controller.dart';
import '../../controllers/search_bar_controller.dart';
import '../../controllers/topic_entry_controller.dart';
import '../../core/breakpoints.dart';
import '../../data/models/chat_turn.dart';
import '../../data/repositories/news_repository.dart';
import '../../data/repositories/topic_entry_repository.dart';
import 'chat_page.dart';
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

          return ChatPage(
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

        return ChatPage(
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

