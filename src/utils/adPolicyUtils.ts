import type { LanguageCode } from '../core/translations';
import type { ArticleData } from '../types/models';

const KHMER_SCRIPT_RE = /[\u1780-\u17FF]/g;
const LATIN_LETTER_RE = /[A-Za-z]/g;

/**
 * Google AdSense supports English ('en'), NOT Khmer ('km').
 * Ads must never be requested or rendered when the active UI language is unsupported.
 */
export function isSupportedAdSenseLanguage(language: LanguageCode | string): boolean {
  return language === 'en';
}

/**
 * Only genuine publisher-content routes are eligible for Google-served ads.
 * Utility tools (/for-fun, /meeting, /agent), account/settings (/memory, /settings),
 * search/history (/search, /topics/...), legal/boilerplate, Telegram diagnostics,
 * and 404 screens must never render AdSense units.
 */
export function isAdEligibleRoute(pathname: string): boolean {
  const normalized = pathname.trim().toLowerCase().replace(/\/+$/, '') || '/';
  if (normalized === '/') return true;
  if (normalized === '/more') return true;
  if (/^\/article\/[^/]+$/.test(normalized)) return true;
  return false;
}

/**
 * Checks whether the provided visible text is principally written in English/Latin script
 * rather than Khmer or empty/insufficient text, preventing "Unsupported language" and
 * "Low value content" violations on mixed-language feeds.
 */
export function isContentPrincipallyEnglish(
  texts: Array<string | null | undefined>,
  options: { minLatinLetters?: number; maxKhmerRatio?: number } = {},
): boolean {
  const minLatinLetters = options.minLatinLetters ?? 40;
  const maxKhmerRatio = options.maxKhmerRatio ?? 0.2;

  let khmerCount = 0;
  let latinCount = 0;

  for (const raw of texts) {
    if (!raw) continue;
    const khmerMatches = raw.match(KHMER_SCRIPT_RE);
    if (khmerMatches) khmerCount += khmerMatches.length;
    const latinMatches = raw.match(LATIN_LETTER_RE);
    if (latinMatches) latinCount += latinMatches.length;
  }

  const totalLetters = khmerCount + latinCount;
  if (latinCount < minLatinLetters || totalLetters === 0) {
    return false;
  }
  return khmerCount / totalLetters <= maxKhmerRatio;
}

export function isArticlePrincipallyEnglish(article: Pick<ArticleData, 'title' | 'summary' | 'bodyText'>): boolean {
  const combined = `${article.title ?? ''} ${article.summary ?? ''} ${article.bodyText ?? ''}`.trim();
  if (!combined) return false;
  const khmerMatches = combined.match(KHMER_SCRIPT_RE);
  const latinMatches = combined.match(LATIN_LETTER_RE);
  const khmerCount = khmerMatches ? khmerMatches.length : 0;
  const latinCount = latinMatches ? latinMatches.length : 0;
  if (latinCount < 10) return false;
  return khmerCount <= 3 && khmerCount / (khmerCount + latinCount) <= 0.1;
}

export function filterEnglishArticles(articles: ArticleData[]): ArticleData[] {
  return articles.filter((article) => isArticlePrincipallyEnglish(article));
}

export function filterKhmerArticles(articles: ArticleData[]): ArticleData[] {
  return articles.filter((article) =>
    /[\u1780-\u17FF]/.test(`${article.title ?? ''} ${article.summary ?? ''}`),
  );
}

export function isRichEnglishArticleForAds(article: ArticleData | null | undefined): boolean {
  if (!article) return false;
  const contentText = `${article.summary ?? ''} ${article.bodyText ?? ''}`.trim();
  if (contentText.length < 120) return false;
  return isContentPrincipallyEnglish([article.title, article.summary, article.bodyText], {
    minLatinLetters: 80,
    maxKhmerRatio: 0.15,
  });
}

export function canServeAdsOnScreen(params: {
  pathname: string;
  language: LanguageCode | string;
  isOnline: boolean;
  adsEnabled: boolean;
  hasPublisherContent: boolean;
  contentTexts: Array<string | null | undefined>;
  minLatinLetters?: number;
}): boolean {
  if (!params.adsEnabled) return false;
  if (!params.isOnline) return false;
  if (!isSupportedAdSenseLanguage(params.language)) return false;
  if (!isAdEligibleRoute(params.pathname)) return false;
  if (!params.hasPublisherContent) return false;
  return isContentPrincipallyEnglish(params.contentTexts, {
    minLatinLetters: params.minLatinLetters ?? 60,
    maxKhmerRatio: 0.2,
  });
}
