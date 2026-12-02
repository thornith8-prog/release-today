import 'package:get/get.dart';

import '../data/models/article.dart';
import '../data/models/chat_turn.dart';
import '../data/repositories/news_repository.dart';
import '../data/repositories/topic_repository.dart';
import 'app_controller.dart';
import 'topics_controller.dart';

/// Multi-turn conversational search & topic history controller matching all React fixes:
/// - `/search?q=...&topicId=...` always runs live search when `q` is non-empty
/// - `/topics/:id/entries` paginates older entries cleanly
/// - Follow-up searches & turn retries refresh sidebar topics
/// - Auto-reloads protected topic route if user signs in while viewing it
class ResultsController extends GetxController {
  ResultsController({
    required this.newsRepository,
    required this.topicRepository,
    required this.appController,
    required this.topicsController,
    this.isTopicRoute = false,
    this.routeTopicId,
    this.initialSearchQuery = '',
    this.initialSearchTopicId,
    this.topicLabelParam = '',
  });

  final NewsRepository newsRepository;
  final TopicRepository topicRepository;
  final AppController appController;
  final TopicsController topicsController;

  final bool isTopicRoute;
  final int? routeTopicId;
  final String initialSearchQuery;
  final int? initialSearchTopicId;
  final String topicLabelParam;

  final RxList<ChatTurn> turns = <ChatTurn>[].obs;
  final RxString topicPrompt = ''.obs;
  final RxBool isLoading = true.obs;
  final RxBool isLoadingMore = false.obs;
  final RxnString topError = RxnString();
  final RxBool hasMore = false.obs;

  int? _currentTopicId;
  int _offset = 0;
  int? _total;
  int _loadSeq = 0;
  int _turnSeq = 0;
  Worker? _authWorker;

  bool get _isSignedIn => appController.user.value != null;

  int? _effectiveRequestTopicId() {
    if (!_isSignedIn) return 0;
    return _currentTopicId;
  }

  String _nextTurnId() {
    _turnSeq++;
    return 'turn-${DateTime.now().millisecondsSinceEpoch}-$_turnSeq';
  }

  @override
  void onInit() {
    super.onInit();
    _currentTopicId = isTopicRoute ? routeTopicId : initialSearchTopicId;
    appController.registerSearchSubmitHandler(appendSearch);

    bool wasSignedIn = _isSignedIn;
    _authWorker = ever(appController.user, (_) {
      final nowSignedIn = _isSignedIn;
      if (!wasSignedIn && nowSignedIn && isTopicRoute) {
        loadInitial();
      }
      wasSignedIn = nowSignedIn;
    });

    loadInitial();
  }

  @override
  void onClose() {
    appController.registerSearchSubmitHandler(null);
    _authWorker?.dispose();
    super.onClose();
  }

  Future<void> loadInitial() async {
    final seq = ++_loadSeq;
    topError.value = null;
    hasMore.value = false;
    _offset = 0;
    _total = null;

    if (isTopicRoute && routeTopicId != null) {
      _currentTopicId = routeTopicId;
      appController.setActiveTopicId(routeTopicId);
      topicPrompt.value =
          topicLabelParam.isNotEmpty ? topicLabelParam : 'Topic';
      turns.clear();
      isLoading.value = true;

      try {
        final res = await topicRepository.entries(
          routeTopicId!,
          limit: 10,
          offset: 0,
        );
        if (seq != _loadSeq) return;
        final data = res.data;
        final remoteName = data?.topicName?.trim() ?? '';
        if (remoteName.isNotEmpty) topicPrompt.value = remoteName;

        final rawItems = (data?.items ?? []).reversed.toList();
        final rawEntries = (data?.entries ?? []).reversed.toList();
        final built = <ChatTurn>[];

        if (rawItems.isNotEmpty) {
          for (final item in rawItems) {
            built.add(
              ChatTurn(
                id: _nextTurnId(),
                prompt: (item.prompt != null && item.prompt!.isNotEmpty)
                    ? item.prompt!
                    : topicPrompt.value,
                timestamp: item.createdAt ?? DateTime.now().toIso8601String(),
                articles: item.results ?? const <ArticleData>[],
              ),
            );
          }
        } else if (rawEntries.isNotEmpty) {
          built.add(
            ChatTurn(
              id: _nextTurnId(),
              prompt: topicPrompt.value,
              timestamp: DateTime.now().toIso8601String(),
              articles: rawEntries,
            ),
          );
        }

        final fetchedCount =
            rawItems.isNotEmpty ? rawItems.length : rawEntries.length;
        _offset = (data?.offset ?? 0) + fetchedCount;
        _total = data?.total ?? 0;
        hasMore.value = fetchedCount > 0 && _offset < (_total ?? 0);
        turns.assignAll(built);
      } catch (err) {
        if (seq != _loadSeq) return;
        topError.value = err.toString().replaceFirst('Exception: ', '').trim();
      } finally {
        if (seq == _loadSeq) isLoading.value = false;
      }
      return;
    }

    // Search route
    _currentTopicId = _isSignedIn ? initialSearchTopicId : null;
    appController.setActiveTopicId(_currentTopicId);

    final trimmed = initialSearchQuery.trim();

    if (_isSignedIn && initialSearchTopicId != null && trimmed.isEmpty) {
      turns.clear();
      isLoading.value = true;
      try {
        final res = await topicRepository.entries(
          initialSearchTopicId!,
          limit: 20,
          offset: 0,
        );
        if (seq != _loadSeq) return;
        final rawItems = (res.data?.items ?? []).reversed.toList();
        turns.assignAll(
          rawItems.map(
            (item) => ChatTurn(
              id: _nextTurnId(),
              prompt: item.prompt ?? '',
              timestamp: item.createdAt ?? DateTime.now().toIso8601String(),
              articles: item.results ?? const <ArticleData>[],
            ),
          ),
        );
      } catch (err) {
        if (seq != _loadSeq) return;
        topError.value = err.toString().replaceFirst('Exception: ', '').trim();
      } finally {
        if (seq == _loadSeq) isLoading.value = false;
      }
      return;
    }

    if (trimmed.isEmpty) {
      turns.clear();
      isLoading.value = false;
      return;
    }

    final firstId = _nextTurnId();
    turns.assignAll([
      ChatTurn(
        id: firstId,
        prompt: trimmed,
        timestamp: DateTime.now().toIso8601String(),
        articles: const [],
        isLoading: true,
      ),
    ]);
    isLoading.value = true;

    try {
      final res = await newsRepository.search(
        trimmed,
        limit: 20,
        topicId: _effectiveRequestTopicId(),
      );
      if (seq != _loadSeq) return;
      if (res.topicId != null && _isSignedIn) {
        final wasNull = _currentTopicId == null;
        _currentTopicId = res.topicId;
        appController.setActiveTopicId(res.topicId);
        if (wasNull) topicsController.loadTopics();
      }
      turns.assignAll([
        ChatTurn(
          id: firstId,
          prompt: trimmed,
          timestamp: DateTime.now().toIso8601String(),
          articles: res.data,
        ),
      ]);
    } catch (err) {
      if (seq != _loadSeq) return;
      turns.assignAll([
        ChatTurn(
          id: firstId,
          prompt: trimmed,
          timestamp: DateTime.now().toIso8601String(),
          articles: const [],
          error: err.toString().replaceFirst('Exception: ', '').trim(),
        ),
      ]);
    } finally {
      if (seq == _loadSeq) isLoading.value = false;
    }
  }

  Future<void> appendSearch(String rawFollowUp) async {
    final q = rawFollowUp.trim();
    if (q.isEmpty) return;

    final id = _nextTurnId();
    turns.add(
      ChatTurn(
        id: id,
        prompt: q,
        timestamp: DateTime.now().toIso8601String(),
        articles: const [],
        isLoading: true,
      ),
    );

    try {
      final res = await newsRepository.search(
        q,
        limit: 20,
        topicId: _effectiveRequestTopicId(),
      );
      if (res.topicId != null && _isSignedIn) {
        if (!isTopicRoute) {
          final wasNull = _currentTopicId == null;
          _currentTopicId = res.topicId;
          appController.setActiveTopicId(res.topicId);
          if (wasNull) topicsController.loadTopics();
        } else {
          topicsController.loadTopics();
        }
      }
      _replaceTurn(id, articles: res.data, isLoading: false, error: null);
    } catch (err) {
      _replaceTurn(
        id,
        isLoading: false,
        error: err.toString().replaceFirst('Exception: ', '').trim(),
      );
    }
  }

  Future<void> retryTurn(ChatTurn target) async {
    _replaceTurn(target.id, isLoading: true, error: null);
    try {
      final res = await newsRepository.search(
        target.prompt,
        limit: 20,
        topicId: _effectiveRequestTopicId(),
      );
      if (res.topicId != null && _isSignedIn) {
        if (!isTopicRoute) {
          final wasNull = _currentTopicId == null;
          _currentTopicId = res.topicId;
          appController.setActiveTopicId(res.topicId);
          if (wasNull) topicsController.loadTopics();
        } else {
          topicsController.loadTopics();
        }
      }
      _replaceTurn(target.id, articles: res.data, isLoading: false, error: null);
    } catch (err) {
      _replaceTurn(
        target.id,
        isLoading: false,
        error: err.toString().replaceFirst('Exception: ', '').trim(),
      );
    }
  }

  Future<void> loadMoreEntries() async {
    if (!isTopicRoute || routeTopicId == null || isLoadingMore.value || !hasMore.value) {
      return;
    }
    isLoadingMore.value = true;
    try {
      final res = await topicRepository.entries(
        routeTopicId!,
        limit: 10,
        offset: _offset,
      );
      final data = res.data;
      final rawItems = (data?.items ?? []).reversed.toList();
      final older = rawItems
          .map(
            (item) => ChatTurn(
              id: _nextTurnId(),
              prompt: (item.prompt != null && item.prompt!.isNotEmpty)
                  ? item.prompt!
                  : topicPrompt.value,
              timestamp: item.createdAt ?? DateTime.now().toIso8601String(),
              articles: item.results ?? const <ArticleData>[],
            ),
          )
          .toList();
      _offset = (data?.offset ?? _offset) + older.length;
      _total = data?.total ?? _total;
      hasMore.value = older.isNotEmpty && _offset < (_total ?? 0);
      if (older.isNotEmpty) {
        turns.insertAll(0, older);
      }
    } catch (err) {
      topError.value = err.toString().replaceFirst('Exception: ', '').trim();
    } finally {
      isLoadingMore.value = false;
    }
  }

  void _replaceTurn(
    String id, {
    List<ArticleData>? articles,
    bool? isLoading,
    String? error,
  }) {
    final idx = turns.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    final prev = turns[idx];
    turns[idx] = ChatTurn(
      id: prev.id,
      prompt: prev.prompt,
      timestamp: prev.timestamp,
      articles: articles ?? prev.articles,
      isLoading: isLoading ?? prev.isLoading,
      error: error,
    );
  }
}
