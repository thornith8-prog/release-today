import type { ArticleData } from '../types/models';

export type ReaderFontSize = 'sm' | 'md' | 'lg';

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
