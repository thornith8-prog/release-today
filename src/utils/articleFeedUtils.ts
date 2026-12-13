import type { ArticleData, ArticlesPagination, PartnerItem } from '../types/models';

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
 * for `/recommendations/?page=<N>&limit=<L>&explain=true`.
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

/**
 * Returns true if the ordered list of articles changed in identity, rank order,
 * or displayed metadata (title, summary, source, imageUrl, publishedAt, score).
 */
export function haveArticlesChanged(
  prev: readonly ArticleData[],
  next: readonly ArticleData[],
): boolean {
  if (prev.length !== next.length) return true;
  for (let i = 0; i < prev.length; i += 1) {
    const a = prev[i];
    const b = next[i];
    if (getArticleIdentity(a) !== getArticleIdentity(b)) return true;
    if ((a.title ?? '') !== (b.title ?? '')) return true;
    if ((a.summary ?? '') !== (b.summary ?? '')) return true;
    if ((a.source ?? '') !== (b.source ?? '')) return true;
    if ((a.imageUrl ?? '') !== (b.imageUrl ?? '')) return true;
    if ((a.publishedAt ?? '') !== (b.publishedAt ?? '')) return true;
    if ((a.significanceScore ?? null) !== (b.significanceScore ?? null)) return true;
  }
  return false;
}

/**
 * Produces stable React keys independent of array index when articles carry an id or url,
 * preventing card/image flicker when background refresh inserts items at the top.
 */
export function createArticleKeyFactory(prefix: string) {
  const seen = new Map<string, number>();
  return (article: ArticleData, fallbackIndex: number): string => {
    const base = getArticleIdentity(article) ?? `idx:${fallbackIndex}`;
    const count = (seen.get(base) ?? 0) + 1;
    seen.set(base, count);
    return count === 1 ? `${prefix}:${base}` : `${prefix}:${base}#${count}`;
  };
}

/**
 * Returns true if the partner list changed in order, identity, name, URL, or logo.
 */
export function havePartnersChanged(
  prev: readonly PartnerItem[],
  next: readonly PartnerItem[],
): boolean {
  if (prev.length !== next.length) return true;
  for (let i = 0; i < prev.length; i += 1) {
    const a = prev[i];
    const b = next[i];
    if ((a.id ?? null) !== (b.id ?? null)) return true;
    if ((a.name ?? '') !== (b.name ?? '')) return true;
    if ((a.url ?? '') !== (b.url ?? '')) return true;
    if ((a.logoUrl ?? '') !== (b.logoUrl ?? '')) return true;
    if ((a.displayOrder ?? null) !== (b.displayOrder ?? null)) return true;
  }
  return false;
}


