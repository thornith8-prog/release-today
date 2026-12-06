import 'package:flutter_test/flutter_test.dart';
import 'package:release_today/models/models.dart';
import 'package:release_today/utils/article_feed_utils.dart';

void main() {
  group('getArticleIdentity', () {
    test('prefers numeric article ID over URL', () {
      const article = ArticleData(
        id: 42,
        url: 'https://example.com/news/42',
        title: 'Headline',
      );
      expect(getArticleIdentity(article), 'id:42');
    });

    test('falls back to trimmed URL when ID is null', () {
      const article = ArticleData(
        url: '  https://example.com/news/abc  ',
        title: 'No ID',
      );
      expect(getArticleIdentity(article), 'url:https://example.com/news/abc');
    });

    test('returns null when neither ID nor non-empty URL exists', () {
      const article = ArticleData(url: '   ', title: 'Untitled');
      expect(getArticleIdentity(article), isNull);
    });
  });

  group('mergeUniqueArticles', () {
    test('deduplicates incoming articles by ID and preserves order', () {
      const existing = [
        ArticleData(id: 1, title: 'First'),
        ArticleData(id: 2, title: 'Second'),
      ];
      const incoming = [
        ArticleData(id: 2, title: 'Second Duplicate'),
        ArticleData(id: 3, title: 'Third'),
        ArticleData(id: 1, title: 'First Duplicate'),
        ArticleData(id: 4, title: 'Fourth'),
      ];

      final result = mergeUniqueArticles(existing, incoming);

      expect(result.addedCount, 2);
      expect(result.merged.map((a) => a.id).toList(), [1, 2, 3, 4]);
      expect(result.merged[1].title, 'Second');
    });

    test('deduplicates articles without IDs using URL and handles duplicates inside incoming batch', () {
      const existing = [
        ArticleData(url: 'https://example.com/a', title: 'A'),
      ];
      const incoming = [
        ArticleData(url: ' https://example.com/a ', title: 'A dup'),
        ArticleData(url: 'https://example.com/b', title: 'B'),
        ArticleData(url: 'https://example.com/b', title: 'B dup in batch'),
      ];

      final result = mergeUniqueArticles(existing, incoming);

      expect(result.addedCount, 1);
      expect(
        result.merged.map((a) => a.url?.trim()).toList(),
        ['https://example.com/a', 'https://example.com/b'],
      );
    });

    test('retains articles with no ID and no URL without throwing', () {
      const existing = [ArticleData(title: 'Anonymous 1')];
      const incoming = [ArticleData(title: 'Anonymous 2')];

      final result = mergeUniqueArticles(existing, incoming);

      expect(result.addedCount, 1);
      expect(result.merged.length, 2);
    });

    test('reports addedCount 0 when all incoming articles already exist', () {
      const existing = [
        ArticleData(id: 10, title: 'Ten'),
        ArticleData(id: 11, title: 'Eleven'),
      ];
      const incoming = [
        ArticleData(id: 10, title: 'Ten'),
        ArticleData(id: 11, title: 'Eleven'),
      ];

      final result = mergeUniqueArticles(existing, incoming);

      expect(result.addedCount, 0);
      expect(result.merged.length, 2);
    });
  });

  group('computeNextPageState', () {
    test('advances page 1 -> 2 -> N using pagination.hasNext', () {
      final afterPage1 = computeNextPageState(
        requestedPage: 1,
        pageLimit: 10,
        incomingCount: 10,
        addedCount: 10,
        pagination: const ArticlesPagination(
          page: 1,
          limit: 10,
          total: 4668,
          totalPages: 467,
          hasNext: true,
          hasPrev: false,
        ),
      );
      expect(afterPage1.currentPage, 1);
      expect(afterPage1.nextPage, 2);
      expect(afterPage1.hasMore, isTrue);

      final afterLastPage = computeNextPageState(
        requestedPage: 467,
        pageLimit: 10,
        incomingCount: 8,
        addedCount: 8,
        pagination: const ArticlesPagination(
          page: 467,
          limit: 10,
          total: 4668,
          totalPages: 467,
          hasNext: false,
          hasPrev: true,
        ),
      );
      expect(afterLastPage.currentPage, 467);
      expect(afterLastPage.nextPage, 468);
      expect(afterLastPage.hasMore, isFalse);
    });

    test('stops on empty incoming page and parses ArticlesResponse.fromJson pagination', () {
      final parsed = ArticlesResponse.fromJson({
        'code': 0,
        'status': 'success',
        'data': [
          {'id': 4767, 'title': 'Headline', 'image_url': ''},
        ],
        'pagination': {
          'page': 1,
          'limit': 10,
          'total': 4668,
          'total_pages': 467,
          'has_next': true,
          'has_prev': false,
        },
      });
      expect(parsed.pagination?.page, 1);
      expect(parsed.pagination?.limit, 10);
      expect(parsed.pagination?.total, 4668);
      expect(parsed.pagination?.totalPages, 467);
      expect(parsed.pagination?.hasNext, isTrue);
      expect(parsed.pagination?.hasPrev, isFalse);

      final empty = computeNextPageState(
        requestedPage: 999,
        pageLimit: 10,
        incomingCount: 0,
        addedCount: 0,
        pagination: const ArticlesPagination(
          page: 999,
          limit: 10,
          hasNext: false,
        ),
      );
      expect(empty.hasMore, isFalse);
    });
  });
}
