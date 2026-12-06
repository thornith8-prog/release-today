import type { ArticleData, ArticlesPagination } from '../types/models';

export function getArticleIdentity(article: ArticleData): string | null {
  if (article.id !== undefined) return `id:${article.id}`;
  if (article.url && article.url.trim().length > 0) return `url:${article.url.trim()}`;
  return null;
}

export function mergeUniqueArticles(
  existing: ArticleData[],
  incoming: ArticleData[],
): { merged: ArticleData[]; addedCount: number } {
  const seen = new Set<string>();
  const merged: ArticleData[] = [];
  for (const item of existing) {
    const key = getArticleIdentity(item);
    if (key) seen.add(key);
    merged.push(item);
  }
  let addedCount = 0;
  for (const item of incoming) {
    const key = getArticleIdentity(item);
    if (key && seen.has(key)) continue;
    if (key) seen.add(key);
    merged.push(item);
    addedCount += 1;
  }
  return { merged, addedCount };
}

export interface PageAdvanceInput {
  requestedPage: number;
  pageLimit: number;
  incomingCount: number;
  addedCount: number;
  pagination?: ArticlesPagination;
}

export interface PageAdvanceResult {
  currentPage: number;
  nextPage: number;
  hasMore: boolean;
}

/**
 * Computes the next 1-based page number and whether additional pages exist
 * for `/recommendations/?page=<N>&limit=<L>&explain=false`.
 */
export function computeNextPageState({
  requestedPage,
  pageLimit,
  incomingCount,
  addedCount,
  pagination,
}: PageAdvanceInput): PageAdvanceResult {
  const safeRequested = Math.max(1, Math.trunc(requestedPage));
  const currentPage =
    pagination?.page !== undefined && pagination.page >= 1
      ? Math.trunc(pagination.page)
      : safeRequested;

  let hasMore: boolean;
  if (incomingCount <= 0) {
    hasMore = false;
  } else if (typeof pagination?.hasNext === 'boolean') {
    hasMore = pagination.hasNext;
  } else if (pagination?.totalPages !== undefined) {
    hasMore = currentPage < pagination.totalPages;
  } else {
    hasMore = incomingCount >= pageLimit && addedCount > 0;
  }

  return {
    currentPage,
    nextPage: currentPage + 1,
    hasMore,
  };
}
