import { useEffect, useState } from 'react';
import { useLocation, useNavigate, useParams } from 'react-router-dom';
import { ArrowLeft, ExternalLink, FileText } from 'lucide-react';
import { useApp } from '../context/AppContext';
import { Env } from '../core/env';
import type { ArticleData } from '../types/models';
import { ArticleShareButton } from '../components/ArticleShareButton';

function formatDetailDate(dateStr?: string): string {
  if (!dateStr) return '';
  const parsed = new Date(dateStr);
  if (Number.isNaN(parsed.getTime())) return dateStr;
  const day = String(parsed.getDate()).padStart(2, '0');
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return `${day}/${months[parsed.getMonth()]}/${parsed.getFullYear()}`;
}

function updateMetaTag(selector: string, attrName: 'property' | 'name', attrVal: string, content: string) {
  let el = document.querySelector<HTMLMetaElement>(selector);
  if (!el) {
    el = document.createElement('meta');
    el.setAttribute(attrName, attrVal);
    document.head.appendChild(el);
  }
  el.setAttribute('content', content);
}

export function ArticleDetailPage() {
  const { id } = useParams<{ id: string }>();
  const location = useLocation();
  const navigate = useNavigate();
  const { t } = useApp();

  const state = location.state as { article?: ArticleData } | null;
  const article = state?.article;

  const [imgLoaded, setImgLoaded] = useState(false);
  const [imgError, setImgError] = useState(false);

  useEffect(() => {
    setImgLoaded(false);
    setImgError(false);
  }, [article?.imageUrl]);

  useEffect(() => {
    if (article) {
      const title = article.title ?? t('app_name');
      const desc =
        article.summary && article.summary.trim().length > 0
          ? article.summary
          : title;
      document.title = title;
      updateMetaTag('meta[property="og:title"]', 'property', 'og:title', title);
      updateMetaTag('meta[property="og:description"]', 'property', 'og:description', desc);
      updateMetaTag('meta[name="twitter:title"]', 'name', 'twitter:title', title);
      updateMetaTag('meta[name="twitter:description"]', 'name', 'twitter:description', desc);
      if (article.imageUrl) {
        updateMetaTag('meta[property="og:image"]', 'property', 'og:image', article.imageUrl);
      }
    }
    return () => {
      document.title = 'Release Today';
    };
  }, [article, t]);

  const openOriginalUrl = (rawUrl?: string) => {
    if (!rawUrl) return;
    try {
      const uri = new URL(rawUrl);
      if (uri.protocol === 'http:' || uri.protocol === 'https:') {
        window.open(uri.toString(), '_blank', 'noopener,noreferrer');
      }
    } catch {
      // Ignore invalid URL
    }
  };

  const dateText = article ? formatDetailDate(article.publishedAt) : '';
  const shareFallbackUrl = `${Env.shareBaseUrl}/s/${encodeURIComponent(id ?? '')}`;

  return (
    <div className="h-full overflow-y-auto">
      <div className="mx-auto w-full max-w-[900px] px-4 py-4 sm:px-6">
        <div className="mb-4 flex items-center gap-3 border-b border-[var(--color-line)] pb-3">
          <button
            type="button"
            onClick={() => navigate(-1)}
            aria-label={t('back')}
            className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer"
          >
            <ArrowLeft className="h-5 w-5" />
          </button>
          <h1 className="min-w-0 flex-1 truncate text-base font-semibold text-[var(--color-ink)]">
            {article?.title || t('article')}
          </h1>
        </div>

        {article ? (
          <div>
            {article.imageUrl && (
              <div className="relative mb-4 h-[200px] sm:h-[260px] md:h-[300px] w-full overflow-hidden rounded-xl bg-[var(--color-field)]">
                {!imgLoaded && !imgError && (
                  <div className="shimmer-bg absolute inset-0" />
                )}
                {!imgError ? (
                  <img
                    src={article.imageUrl}
                    alt={article.title ?? 'Article'}
                    referrerPolicy="no-referrer"
                    onLoad={() => setImgLoaded(true)}
                    onError={() => setImgError(true)}
                    className={`h-full w-full object-cover ${
                      imgLoaded ? 'opacity-100' : 'opacity-0'
                    }`}
                  />
                ) : (
                  <img
                    src="/assets/icons/ic_news.png"
                    alt="Article"
                    className="h-full w-full object-contain"
                  />
                )}
              </div>
            )}

            <h2 className="text-xl sm:text-2xl font-bold leading-[1.35] text-[var(--color-ink)] break-words [overflow-wrap:anywhere]">
              {article.title ?? ''}
            </h2>

            {(dateText || (article.source && article.source.length > 0)) && (
              <div className="mt-2.5 flex flex-wrap items-center gap-x-2 gap-y-1 text-xs text-[var(--color-muted)]">
                {article.source && article.source.length > 0 && (
                  <span className="font-semibold text-[var(--color-badge)] break-words">
                    {article.source}
                  </span>
                )}
                {article.source && dateText && <span aria-hidden="true">·</span>}
                {dateText && <span className="tabular-nums">{dateText}</span>}
              </div>
            )}

            {article.summary && article.summary.length > 0 && (
              <p className="mt-3 text-sm sm:text-[15px] leading-[1.65] text-[var(--color-ink)]/90 break-words [overflow-wrap:anywhere]">
                {article.summary}
              </p>
            )}

            <div className="mt-5 flex justify-end">
              <ArticleShareButton article={article} align="right" />
            </div>

            {article.url && article.url.length > 0 && (
              <div className="mt-4 pb-8">
                <button
                  type="button"
                  onClick={() => openOriginalUrl(article.url)}
                  className="inline-flex items-center gap-2 rounded-full bg-[var(--color-accent)] px-5 py-2.5 text-sm font-semibold text-[var(--color-on-accent)] transition-opacity hover:opacity-90 cursor-pointer"
                >
                  <ExternalLink className="h-[18px] w-[18px]" />
                  <span>{t('read_original_article')}</span>
                </button>
              </div>
            )}
          </div>
        ) : (
          <div className="flex flex-col items-center justify-center py-20 text-center">
            <FileText className="h-12 w-12 text-[var(--color-muted)]" />
            <h2 className="mt-4 text-xl font-semibold text-[var(--color-ink)]">
              {t('article_number', { id: id ?? '' })}
            </h2>
            <p className="mt-2 text-sm text-[var(--color-ink)]">
              {t('opening_shared_article')}
            </p>
            <button
              type="button"
              onClick={() => openOriginalUrl(shareFallbackUrl)}
              className="mt-4 inline-flex items-center gap-2 rounded-full bg-[var(--color-accent)] px-5 py-2.5 text-sm font-semibold text-[var(--color-on-accent)] transition-opacity hover:opacity-90 cursor-pointer"
            >
              <ExternalLink className="h-[18px] w-[18px]" />
              <span>{t('open_article_on_web')}</span>
            </button>
          </div>
        )}
      </div>
    </div>
  );
}
