import 'package:get/get.dart';

import '../data/models/topic.dart';
import '../data/repositories/topic_repository.dart';

/// Recent topics controller with race-condition sequence guard, deduplicated pagination,
/// retryable error state, and optimistic removal on topic delete.
class TopicsController extends GetxController {
  TopicsController({required this.topicRepository});

  final TopicRepository topicRepository;

  static const int _pageLimit = 10;

  final RxList<TopicItem> topics = <TopicItem>[].obs;
  final RxBool loadingMore = false.obs;
  final RxnString error = RxnString();
  final RxBool hasMore = true.obs;

  int _offset = 0;
  int? _total;
  int _requestSeq = 0;

  void clear() {
    _requestSeq++;
    topics.clear();
    error.value = null;
    hasMore.value = false;
    loadingMore.value = false;
    _offset = 0;
    _total = null;
  }

  Future<void> loadTopics() async {
    final seq = ++_requestSeq;
    _offset = 0;
    hasMore.value = true;
    error.value = null;

    try {
      final res = await topicRepository.topics(limit: _pageLimit, offset: 0);
      if (seq != _requestSeq) return;
      final page = res.data?.items ?? <TopicItem>[];
      topics.assignAll(page);
      final total = res.data?.total ?? 0;
      _total = total;
      _offset = page.length;
      hasMore.value = page.length < total;
    } catch (err) {
      if (seq != _requestSeq) return;
      final msg = err.toString().replaceFirst('Exception: ', '').trim();
      error.value = msg.isNotEmpty ? msg : 'Failed to load topics.';
    }
  }

  Future<void> loadMoreTopics() async {
    if (loadingMore.value || !hasMore.value) return;
    loadingMore.value = true;
    final seq = _requestSeq;

    try {
      final res =
          await topicRepository.topics(limit: _pageLimit, offset: _offset);
      if (seq != _requestSeq) return;
      final page = res.data?.items ?? <TopicItem>[];
      final seen = topics.map((t) => t.id).whereType<int>().toSet();
      for (final item in page) {
        if (item.id == null || !seen.contains(item.id)) {
          topics.add(item);
        }
      }
      final total = res.data?.total ?? _total ?? 0;
      _total = total;
      _offset += page.length;
      hasMore.value = page.isNotEmpty && _offset < total;
    } catch (err) {
      if (seq != _requestSeq) return;
      final msg = err.toString().replaceFirst('Exception: ', '').trim();
      error.value = msg.isNotEmpty ? msg : 'Failed to load topics.';
    } finally {
      loadingMore.value = false;
    }
  }

  Future<bool> deleteTopic(int topicId) async {
    try {
      final ok = await topicRepository.deleteTopic(topicId);
      if (ok) {
        topics.removeWhere((t) => t.id == topicId);
        if (_total != null && _total! > 0) {
          _total = _total! - 1;
        }
      }
      return ok;
    } catch (_) {
      return false;
    }
  }
}
