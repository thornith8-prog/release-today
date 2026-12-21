import type { ArticleData } from '../types/models';

export type ReaderFontSize = 'sm' | 'md' | 'lg';

export interface SavedArticleEntry {
  article: ArticleData;
  savedAt: number;
}

export interface ReadingHistoryEntry {
  article: ArticleData;
  readAt: number;
}

export const MAX_SAVED_ARTICLES = 100;
export const MAX_READING_HISTORY = 60;

export function getArticleStorageKey(article: ArticleData): string {
  if (article.id !== undefined && article.id !== null && String(article.id).trim().length > 0) {
    return `id:${String(article.id).trim()}`;
  }
  const url = article.url?.trim().toLowerCase() ?? '';
  if (url.length > 0) {
    return `url:${url}`;
  }
  const title = article.title?.trim().toLowerCase() ?? '';
  const source = article.source?.trim().toLowerCase() ?? '';
  return `meta:${title}|${source}`;
}

export function isArticleInSavedList(
  list: readonly SavedArticleEntry[],
  article: ArticleData,
): boolean {
  const key = getArticleStorageKey(article);
  return list.some((entry) => getArticleStorageKey(entry.article) === key);
}

export function toggleSavedArticleEntry(
  list: readonly SavedArticleEntry[],
  article: ArticleData,
  now: number = Date.now(),
): { items: SavedArticleEntry[]; saved: boolean } {
  const key = getArticleStorageKey(article);
  const exists = list.some((entry) => getArticleStorageKey(entry.article) === key);
  if (exists) {
    return {
      items: list.filter((entry) => getArticleStorageKey(entry.article) !== key),
      saved: false,
    };
  }
  const next: SavedArticleEntry[] = [{ article, savedAt: now }, ...list].slice(
    0,
    MAX_SAVED_ARTICLES,
  );
  return { items: next, saved: true };
}

export function recordReadingHistoryEntry(
  list: readonly ReadingHistoryEntry[],
  article: ArticleData,
  now: number = Date.now(),
): ReadingHistoryEntry[] {
  const key = getArticleStorageKey(article);
  const filtered = list.filter((entry) => getArticleStorageKey(entry.article) !== key);
  return [{ article, readAt: now }, ...filtered].slice(0, MAX_READING_HISTORY);
}

export function removeReadingHistoryEntry(
  list: readonly ReadingHistoryEntry[],
  article: ArticleData,
): ReadingHistoryEntry[] {
  const key = getArticleStorageKey(article);
  return list.filter((entry) => getArticleStorageKey(entry.article) !== key);
}

export function estimateReadingMinutes(article: ArticleData): number {
  const combined = [article.title, article.summary, article.bodyText]
    .filter((part): part is string => typeof part === 'string' && part.trim().length > 0)
    .join(' ')
    .trim();
  if (!combined) return 1;

  // Handle both space-delimited Latin words and non-space-delimited Khmer characters
  const khmerChars = (combined.match(/[\u1780-\u17FF]/g) ?? []).length;
  const latinWords = combined
    .replace(/[\u1780-\u17FF]+/g, ' ')
    .split(/\s+/)
    .filter(Boolean).length;

  const estimatedWords = latinWords + Math.round(khmerChars / 4.5);
  return Math.max(1, Math.round(estimatedWords / 200));
}

export function formatRelativeTime(
  timestampMs: number,
  language: 'en' | 'km',
  now: number = Date.now(),
): string {
  const diffSec = Math.max(0, Math.floor((now - timestampMs) / 1000));
  if (diffSec < 60) {
    return language === 'km' ? 'ថ្មីៗនេះ' : 'Just now';
  }
  const diffMin = Math.floor(diffSec / 60);
  if (diffMin < 60) {
    return language === 'km' ? `${diffMin} នាទីមុន` : `${diffMin}m ago`;
  }
  const diffHours = Math.floor(diffMin / 60);
  if (diffHours < 24) {
    return language === 'km' ? `${diffHours} ម៉ោងមុន` : `${diffHours}h ago`;
  }
  const diffDays = Math.floor(diffHours / 24);
  if (diffDays < 30) {
    return language === 'km' ? `${diffDays} ថ្ងៃមុន` : `${diffDays}d ago`;
  }
  const parsed = new Date(timestampMs);
  const day = String(parsed.getDate()).padStart(2, '0');
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return `${day}/${months[parsed.getMonth()]}/${parsed.getFullYear()}`;
}
