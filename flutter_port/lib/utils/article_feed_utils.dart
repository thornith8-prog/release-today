import '../models/models.dart';

/// Computes a stable identity key for deduplicating articles across paginated feeds.
String? getArticleIdentity(ArticleData article) {
  if (article.id != null) return 'id:${article.id}';
  final url = (article.url ?? '').trim();
  if (url.isNotEmpty) return 'url:$url';
  return null;
}

class MergedArticlesResult {
  const MergedArticlesResult({
    required this.merged,
    required this.addedCount,
  });

  final List<ArticleData> merged;
  final int addedCount;
}

/// Merges [incoming] articles into [existing], preserving order and dropping duplicates
/// by article ID or URL (matching React `MorePage.tsx` deduplication).
MergedArticlesResult mergeUniqueArticles(
  List<ArticleData> existing,
  List<ArticleData> incoming,
) {
  final seen = <String>{};
  final merged = <ArticleData>[];

  for (final item in existing) {
    final key = getArticleIdentity(item);
    if (key != null) seen.add(key);
    merged.add(item);
  }

  var addedCount = 0;
  for (final item in incoming) {
    final key = getArticleIdentity(item);
    if (key != null && seen.contains(key)) continue;
    if (key != null) seen.add(key);
    merged.add(item);
    addedCount += 1;
  }

  return MergedArticlesResult(merged: merged, addedCount: addedCount);
}

class PageAdvanceResult {
  const PageAdvanceResult({
    required this.currentPage,
    required this.nextPage,
    required this.hasMore,
  });

  final int currentPage;
  final int nextPage;
  final bool hasMore;
}

/// Computes the next 1-based page number and whether additional pages exist
/// for `/recommendations/?page=<N>&limit=<L>&explain=true`.
PageAdvanceResult computeNextPageState({
  required int requestedPage,
  required int pageLimit,
  required int incomingCount,
  required int addedCount,
  ArticlesPagination? pagination,
}) {
  final safeRequested = requestedPage < 1 ? 1 : requestedPage;
  final currentPage =
      (pagination?.page != null && pagination!.page! >= 1)
          ? pagination.page!
          : safeRequested;

  bool hasMore;
  if (incomingCount <= 0) {
    hasMore = false;
  } else if (pagination?.hasNext != null) {
    hasMore = pagination!.hasNext!;
  } else if (pagination?.totalPages != null) {
    hasMore = currentPage < pagination!.totalPages!;
  } else {
    hasMore = incomingCount >= pageLimit && addedCount > 0;
  }

  return PageAdvanceResult(
    currentPage: currentPage,
    nextPage: currentPage + 1,
    hasMore: hasMore,
  );
}

/// Returns true if the ordered list of articles changed in identity, rank order,
/// or displayed metadata so background refreshes avoid unnecessary rebuilds.
bool haveArticlesChanged(
  List<ArticleData> prev,
  List<ArticleData> next,
) {
  if (prev.length != next.length) return true;
  for (var i = 0; i < prev.length; i += 1) {
    final a = prev[i];
    final b = next[i];
    if (getArticleIdentity(a) != getArticleIdentity(b)) return true;
    if ((a.title ?? '') != (b.title ?? '')) return true;
    if ((a.summary ?? '') != (b.summary ?? '')) return true;
    if ((a.source ?? '') != (b.source ?? '')) return true;
    if (a.imageUrl != b.imageUrl) return true;
    if ((a.publishedAt ?? '') != (b.publishedAt ?? '')) return true;
    if (a.significanceScore != b.significanceScore) return true;
  }
  return false;
}

/// Returns true if the partner list changed in order, identity, name, URL, or logo.
bool havePartnersChanged(
  List<PartnerItem> prev,
  List<PartnerItem> next,
) {
  if (prev.length != next.length) return true;
  for (var i = 0; i < prev.length; i += 1) {
    final a = prev[i];
    final b = next[i];
    if (a.id != b.id) return true;
    if ((a.name ?? '') != (b.name ?? '')) return true;
    if ((a.url ?? '') != (b.url ?? '')) return true;
    if ((a.logoUrl ?? '') != (b.logoUrl ?? '')) return true;
    if (a.displayOrder != b.displayOrder) return true;
  }
  return false;
}


