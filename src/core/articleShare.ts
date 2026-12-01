import type { ArticleData } from '../types/models';
import { Env } from './env';

export type ShareTarget = 'telegram' | 'facebook' | 'linkedin' | 'x';

export const ArticleShare = {
  shareUrl(article: ArticleData, baseUrl?: string): string | null {
    if (article.id === undefined || article.id === null) return null;
    const base = (baseUrl ?? Env.shareBaseUrl).trim().replace(/\/+$/, '');
    return `${base}/s/${article.id}`;
  },

  targetUrl(target: ShareTarget, article: ArticleData, baseUrl?: string): string | null {
    const link = this.shareUrl(article, baseUrl);
    if (!link) return null;
    const text = (article.title ?? '').trim();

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
