import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controllers/app_controller.dart';
import '../../controllers/results_controller.dart';
import '../../controllers/topics_controller.dart';
import '../../data/models/article.dart';
import '../../data/repositories/news_repository.dart';
import '../../data/repositories/topic_repository.dart';
import 'chat_page.dart';
import 'chat_widgets.dart';

/// Complete ResultsPage wiring `ResultsController` to `ChatPage`
/// for both `/search?q=...` and `/topics/:topicId/entries`.
class ResultsPage extends StatefulWidget {
  const ResultsPage({
    super.key,
    required this.onOpenArticle,
    this.isTopicRoute = false,
    this.routeTopicId,
    this.searchQuery = '',
    this.initialSearchTopicId,
    this.topicLabel = '',
  });

  final ValueChanged<ArticleData> onOpenArticle;
  final bool isTopicRoute;
  final int? routeTopicId;
  final String searchQuery;
  final int? initialSearchTopicId;
  final String topicLabel;

  @override
  State<ResultsPage> createState() => _ResultsPageState();
}

class _ResultsPageState extends State<ResultsPage> {
  late final String _tag;
  late final ResultsController _controller;

  @override
  void initState() {
    super.initState();
    _tag = widget.isTopicRoute
        ? 'topic:${widget.routeTopicId}'
        : 'search:${widget.searchQuery}:${widget.initialSearchTopicId}';
    _controller = Get.put(
      ResultsController(
        newsRepository: Get.find<NewsRepository>(),
        topicRepository: Get.find<TopicRepository>(),
        appController: Get.find<AppController>(),
        topicsController: Get.find<TopicsController>(),
        isTopicRoute: widget.isTopicRoute,
        routeTopicId: widget.routeTopicId,
        initialSearchQuery: widget.searchQuery,
        initialSearchTopicId: widget.initialSearchTopicId,
        topicLabelParam: widget.topicLabel,
      ),
      tag: _tag,
    );
  }

  @override
  void dispose() {
    Get.delete<ResultsController>(tag: _tag);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final turns = _controller.turns.toList();
      final topError = _controller.topError.value;
      final anyLoading =
          _controller.isLoading.value || turns.any((t) => t.isLoading);
      final headerPrompt = widget.isTopicRoute
          ? (_controller.topicPrompt.value.isNotEmpty
              ? _controller.topicPrompt.value
              : widget.topicLabel.isNotEmpty
                  ? widget.topicLabel
                  : 'Topic')
          : widget.searchQuery;

      return ChatPage(
        prompt: headerPrompt,
        turns: turns,
        loading: anyLoading,
        hasMore: widget.isTopicRoute ? _controller.hasMore.value : false,
        isLoadingMore: _controller.isLoadingMore.value,
        onLoadMore: widget.isTopicRoute ? _controller.loadMoreEntries : null,
        onRetryTurn: _controller.retryTurn,
        onOpenArticle: widget.onOpenArticle,
        topErrorView: (topError != null && turns.isEmpty)
            ? ChatErrorBanner(
                message: topError,
                onRetry: _controller.loadInitial,
              )
            : null,
      );
    });
  }
}
