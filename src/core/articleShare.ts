import type { ArticleData } from '../types/models';
import { Env } from './env';

export type ShareTarget = 'telegram' | 'facebook' | 'linkedin' | 'x';

function isSafeHttpUrl(raw?: string): string | null {
  if (!raw) return null;
  const trimmed = raw.trim();
  if (!trimmed) return null;
  try {
    const parsed = new URL(trimmed);
    if (parsed.protocol === 'http:' || parsed.protocol === 'https:') {
      return parsed.toString();
    }
    return null;
  } catch {
    return null;
  }
}

export const ArticleShare = {
  /**
   * Builds a shareable URL on the site's own domain (`/s/:id`) so social crawlers
   * (Telegram, Facebook, LinkedIn, X, WhatsApp) read rich OpenGraph/Twitter metadata
   * and human clicks redirect straight to the original publisher article.
   */
  shareUrl(article: ArticleData, baseUrl?: string): string | null {
    if (article.id !== undefined && article.id !== null) {
      const base = (baseUrl ?? Env.shareBaseUrl).trim().replace(/\/+$/, '');
      return `${base}/s/${encodeURIComponent(String(article.id))}`;
    }
    return isSafeHttpUrl(article.url);
  },

  shareText(article: ArticleData): string {
    const title = (article.title ?? '').trim();
    const source = (article.author ?? article.source ?? '').trim();
    if (title && source) {
      return `${title} — ${source}`;
    }
    return title || source;
  },

  targetUrl(target: ShareTarget, article: ArticleData, baseUrl?: string): string | null {
    const link = this.shareUrl(article, baseUrl);
    if (!link) return null;
    const text = this.shareText(article);

    switch (target) {
      case 'telegram': {
        const u = new URL('https://t.me/share/url');
        u.searchParams.set('url', link);
        if (text) u.searchParams.set('text', text);
        return u.toString();
      }
      case 'facebook': {
        const u = new URL('https://www.facebook.com/sharer/sharer.php');
        u.searchParams.set('u', link);
        if (text) u.searchParams.set('quote', text);
        return u.toString();
      }
      case 'linkedin': {
        const u = new URL('https://www.linkedin.com/sharing/share-offsite/');
        u.searchParams.set('url', link);
        return u.toString();
      }
      case 'x': {
        const u = new URL('https://twitter.com/intent/tweet');
        u.searchParams.set('url', link);
        if (text) u.searchParams.set('text', text);
        return u.toString();
      }
    }
  },
};
