import { useEffect, useRef, useState } from 'react';
import { Link, useLocation, useNavigate, useParams } from 'react-router-dom';
import { ArrowLeft, Clock, ExternalLink, FileText, Newspaper } from 'lucide-react';
import { useApp } from '../context/AppContext';
import { Env } from '../core/env';
import { NewsRepository } from '../services/repositories';
import type { ArticleData } from '../types/models';
import {
  isRichEnglishArticleForAds,
  isSupportedAdSenseLanguage,
} from '../utils/adPolicyUtils';
import {
  type ReaderFontSize,
  estimateReadingMinutes,
  getArticleStorageKey,
} from '../utils/readingUtils';
import { ArticleBookmarkButton } from '../components/ArticleBookmarkButton';
import { ArticleImage } from '../components/ArticleImage';
import { ArticleShareButton } from '../components/ArticleShareButton';
import { AdPlacementArea } from '../components/DisplayAdSlot';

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

function updateMetaTag(
  selector: string,
  attrName: 'property' | 'name' | 'itemprop',
  attrVal: string,
  content: string,
) {
  let el = document.querySelector<HTMLMetaElement>(selector);
  if (!el) {
    el = document.createElement('meta');
    el.setAttribute(attrName, attrVal);
    document.head.appendChild(el);
  }
  el.setAttribute('content', content);
}

function updateLinkTag(rel: string, href: string, extra?: Record<string, string>) {
  const extraSel = extra
    ? Object.entries(extra)
        .map(([k, v]) => `[${k}="${v}"]`)
        .join('')
    : '';
  let el = document.head.querySelector<HTMLLinkElement>(`link[rel="${rel}"]${extraSel}`);
  if (!el) {
    el = document.createElement('link');
    el.setAttribute('rel', rel);
    if (extra) {
      for (const [k, v] of Object.entries(extra)) {
        el.setAttribute(k, v);
      }
    }
    document.head.appendChild(el);
  }
  el.setAttribute('href', href);
}

function splitParagraphs(text?: string): string[] {
  if (!text) return [];
  return text
    .split(/\n+/)
    .map((paragraph) => paragraph.trim())
    .filter((paragraph) => paragraph.length > 0);
}

export function ArticleDetailPage() {
  const { id } = useParams<{ id: string }>();
  const location = useLocation();
  const navigate = useNavigate();
  const {
    t,
    language,
    isOnline,
    readerFontSize,
    setReaderFontSize,
    recordArticleRead,
  } = useApp();

  const state = location.state as { article?: ArticleData } | null;
  const stateArticle = state?.article;

  const [fetchedArticle, setFetchedArticle] = useState<ArticleData | null>(null);
  const [articleLoading, setArticleLoading] = useState<boolean>(
    () => Boolean(id && !stateArticle),
  );
  const [readProgress, setReadProgress] = useState(0);
  const scrollContainerRef = useRef<HTMLDivElement>(null);
  const recordedKeyRef = useRef<string | null>(null);

  useEffect(() => {
    if (!id) {
      setFetchedArticle(null);
      setArticleLoading(false);
      return;
    }

    const stateMatchesId =
      stateArticle && (stateArticle.id === undefined || String(stateArticle.id) === String(id));
    if (stateMatchesId && stateArticle.bodyText && stateArticle.bodyText.trim().length > 0) {
      setFetchedArticle(stateArticle);
      setArticleLoading(false);
      return;
    }

    let cancelled = false;
    if (!stateMatchesId) {
      setArticleLoading(true);
    }

    void NewsRepository.getById(id)
      .then((loaded) => {
        if (cancelled || !loaded) return;
        setFetchedArticle((prev) => ({
          ...(stateMatchesId ? stateArticle : prev),
          ...loaded,
          imageUrl: loaded.imageUrl || stateArticle?.imageUrl || prev?.imageUrl || '',
          summary: loaded.summary || stateArticle?.summary || prev?.summary,
          bodyText: loaded.bodyText || stateArticle?.bodyText || prev?.bodyText,
        }));
      })
      .catch(() => {
        // Keep location state article if available; fallback handles missing articles cleanly
      })
      .finally(() => {
        if (!cancelled) {
          setArticleLoading(false);
        }
      });

    return () => {
      cancelled = true;
    };
  }, [id, stateArticle]);

  const article =
    fetchedArticle && (!id || fetchedArticle.id === undefined || String(fetchedArticle.id) === String(id))
      ? fetchedArticle
      : stateArticle;

  useEffect(() => {
    if (!article) return;
    const key = getArticleStorageKey(article);
    if (recordedKeyRef.current === key) return;
    recordedKeyRef.current = key;
    recordArticleRead(article);
  }, [article, recordArticleRead]);

  useEffect(() => {
    setReadProgress(0);
    if (scrollContainerRef.current) {
      scrollContainerRef.current.scrollTop = 0;
    }
  }, [id]);

  useEffect(() => {
    const origin = 'https://www.releasetoday.online';
    const isKm = language === 'km';
    const canonicalUrl = id ? `${origin}/s/${encodeURIComponent(id)}` : `${origin}/`;
    const fallbackImage = `${origin}/assets/aistudio/Gemini_Generated_Image_9cedc9d94c0e4166_aa687ae6.jpeg`;
    const imageUrl = article?.imageUrl || fallbackImage;

    const headline =
      article?.title?.trim() ||
      (isKm ? `អត្ថបទព័ត៌មាន #${id ?? ''}` : `News Article #${id ?? ''}`);
    const pageTitle = `${headline.length > 44 ? `${headline.slice(0, 41).trimEnd()}…` : headline} | Release Today`;
    const rawDesc =
      article?.summary && article.summary.trim().length > 0
        ? article.summary.trim()
        : headline;
    const desc = rawDesc.length <= 160 ? rawDesc : `${rawDesc.slice(0, 157).trimEnd()}…`;

    document.documentElement.lang = language;
    document.title = pageTitle;

    updateMetaTag('meta[name="description"]', 'name', 'description', desc);
    updateMetaTag(
      'meta[name="robots"]',
      'name',
      'robots',
      'index, follow, max-image-preview:large, max-snippet:-1, max-video-preview:-1',
    );
    updateMetaTag('meta[itemprop="name"]', 'itemprop', 'name', pageTitle);
    updateMetaTag('meta[itemprop="description"]', 'itemprop', 'description', desc);
    updateMetaTag('meta[itemprop="image"]', 'itemprop', 'image', imageUrl);

    updateMetaTag('meta[property="og:type"]', 'property', 'og:type', 'article');
    updateMetaTag('meta[property="og:title"]', 'property', 'og:title', headline);
    updateMetaTag('meta[property="og:description"]', 'property', 'og:description', desc);
    updateMetaTag('meta[property="og:url"]', 'property', 'og:url', canonicalUrl);
    updateMetaTag('meta[property="og:image"]', 'property', 'og:image', imageUrl);
    updateMetaTag('meta[property="og:locale"]', 'property', 'og:locale', isKm ? 'km_KH' : 'en_US');
    updateMetaTag(
      'meta[property="og:locale:alternate"]',
      'property',
      'og:locale:alternate',
      isKm ? 'en_US' : 'km_KH',
    );
    if (article?.publishedAt) {
      updateMetaTag(
        'meta[property="article:published_time"]',
        'property',
        'article:published_time',
        article.publishedAt,
      );
    }

    updateMetaTag('meta[name="twitter:card"]', 'name', 'twitter:card', 'summary_large_image');
    updateMetaTag('meta[name="twitter:title"]', 'name', 'twitter:title', headline);
    updateMetaTag('meta[name="twitter:description"]', 'name', 'twitter:description', desc);
    updateMetaTag('meta[name="twitter:url"]', 'name', 'twitter:url', canonicalUrl);
    updateMetaTag('meta[name="twitter:image"]', 'name', 'twitter:image', imageUrl);

    updateLinkTag('canonical', canonicalUrl);
    updateLinkTag('alternate', canonicalUrl, { hreflang: 'km' });
    updateLinkTag('alternate', canonicalUrl, { hreflang: 'en' });
    updateLinkTag('alternate', canonicalUrl, { hreflang: 'x-default' });

    const newsArticleSchema: Record<string, unknown> = {
      '@type': 'NewsArticle',
      '@id': `${canonicalUrl}#article`,
      headline,
      description: desc,
      image: [imageUrl],
      inLanguage: language,
      mainEntityOfPage: {
        '@type': 'WebPage',
        '@id': canonicalUrl,
      },
      publisher: {
        '@type': 'Organization',
        name: article?.source?.trim() || 'Release Today',
        logo: {
          '@type': 'ImageObject',
          url: `${origin}/favicons/android-chrome-512x512.png`,
        },
      },
      speakable: {
        '@type': 'SpeakableSpecification',
        cssSelector: ['h1', 'h2', 'p'],
      },
    };
    if (article?.publishedAt) {
      newsArticleSchema.datePublished = article.publishedAt;
    }
    if (article?.url) {
      newsArticleSchema.url = article.url;
    }

    const payload = {
      '@context': 'https://schema.org',
      '@graph': [
        newsArticleSchema,
        {
          '@type': 'BreadcrumbList',
          itemListElement: [
            {
              '@type': 'ListItem',
              position: 1,
              name: 'Release Today',
              item: `${origin}/`,
            },
            {
              '@type': 'ListItem',
              position: 2,
              name: isKm ? 'ព័ត៌មានបន្ថែម' : 'More News',
              item: `${origin}/more`,
            },
            {
              '@type': 'ListItem',
              position: 3,
              name: headline,
              item: canonicalUrl,
            },
          ],
        },
      ],
    };

    let script = document.getElementById('release-today-route-jsonld') as HTMLScriptElement | null;
    if (!script) {
      script = document.createElement('script');
      script.id = 'release-today-route-jsonld';
      script.type = 'application/ld+json';
      document.head.appendChild(script);
    }
    script.textContent = JSON.stringify(payload);
  }, [article, id, language, t]);

  const openOriginalUrl = (rawUrl?: string) => {
    if (!rawUrl) return;
    try {
      const uri = new URL(rawUrl);
      if (uri.protocol === 'http:' || uri.protocol === 'https:') {
        void NewsRepository.trackClick(article?.id ?? id);
        window.open(uri.toString(), '_blank', 'noopener,noreferrer');
      }
    } catch {
      // Ignore invalid URL
    }
  };

  const dateText = article ? formatDetailDate(article.publishedAt) : '';
  const readingMinutes = article ? estimateReadingMinutes(article) : 1;
  const shareFallbackUrl = `${Env.shareBaseUrl}/s/${encodeURIComponent(id ?? '')}`;
  const bodyParagraphs = splitParagraphs(article?.bodyText);
  const inArticleAdEligible =
    !articleLoading &&
    isOnline &&
    isSupportedAdSenseLanguage(language) &&
    isRichEnglishArticleForAds(article);

  const fontClasses: Record<ReaderFontSize, { summary: string; body: string }> = {
    sm: {
      summary: 'text-[13.5px] sm:text-sm leading-[1.68]',
      body: 'text-[13.5px] sm:text-sm leading-[1.72]',
    },
    md: {
      summary: 'text-sm sm:text-[15.5px] leading-[1.75]',
      body: 'text-sm sm:text-[15.5px] leading-[1.8]',
    },
    lg: {
      summary: 'text-[16px] sm:text-[17.5px] leading-[1.8]',
      body: 'text-[16px] sm:text-[17.5px] leading-[1.85]',
    },
  };

  const handleScroll = () => {
    const el = scrollContainerRef.current;
    if (!el) return;
    const maxScroll = el.scrollHeight - el.clientHeight;
    if (maxScroll <= 0) {
      setReadProgress(0);
      return;
    }
    setReadProgress(Math.min(100, Math.max(0, Math.round((el.scrollTop / maxScroll) * 100))));
  };

  return (
    <div
      ref={scrollContainerRef}
      onScroll={handleScroll}
      className="relative h-full overflow-y-auto"
    >
      {/* Reading progress bar */}
      <div
        aria-hidden="true"
        className="sticky top-0 z-20 h-[2.5px] w-full bg-transparent"
      >
        <div
          className="h-full bg-[var(--color-accent)] transition-[width] duration-150 ease-out"
          style={{ width: `${readProgress}%` }}
        />
      </div>

      <div className="mx-auto w-full max-w-[900px] px-4 py-4 sm:px-6">
        <div className="mb-4 flex flex-wrap items-center justify-between gap-3 border-b border-[var(--color-line)] pb-3">
          <div className="flex min-w-0 flex-1 items-center gap-3">
            <button
              type="button"
              onClick={() => (window.history.length > 1 ? navigate(-1) : navigate('/'))}
              aria-label={t('back')}
              className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer"
            >
              <ArrowLeft className="h-5 w-5" />
            </button>
            <h1 className="min-w-0 flex-1 truncate text-base font-semibold text-[var(--color-ink)]">
              {article?.title || t('article')}
            </h1>
          </div>

          {/* Reader typography size switcher */}
          {article && (
            <div
              role="group"
              aria-label={t('reader_font_size')}
              className="inline-flex shrink-0 items-center rounded-lg border border-[var(--color-line)] bg-[var(--color-field)] p-0.5"
            >
              {(
                [
                  { id: 'sm', label: 'A-', title: t('reader_font_sm') },
                  { id: 'md', label: 'A', title: t('reader_font_md') },
                  { id: 'lg', label: 'A+', title: t('reader_font_lg') },
                ] as const
              ).map((opt) => {
                const active = readerFontSize === opt.id;
                return (
                  <button
                    key={opt.id}
                    type="button"
                    title={opt.title}
                    aria-label={opt.title}
                    aria-pressed={active}
                    onClick={() => setReaderFontSize(opt.id)}
                    className={`rounded-md px-2.5 py-1 text-xs font-semibold transition-colors cursor-pointer ${
                      active
                        ? 'bg-[var(--color-card)] text-[var(--color-accent)] shadow-xs'
                        : 'text-[var(--color-muted)] hover:text-[var(--color-ink)]'
                    }`}
                  >
                    {opt.label}
                  </button>
                );
              })}
            </div>
          )}
        </div>

        {articleLoading && !article ? (
          <div className="rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] p-6 space-y-4">
            <div className="h-[220px] w-full animate-pulse rounded-xl bg-[var(--color-field)]" />
            <div className="h-6 w-3/4 animate-pulse rounded bg-[var(--color-field)]" />
            <div className="h-4 w-full animate-pulse rounded bg-[var(--color-field)]" />
            <div className="h-4 w-5/6 animate-pulse rounded bg-[var(--color-field)]" />
          </div>
        ) : article ? (
          <article className="rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] p-4 sm:p-6 shadow-[0_2px_10px_rgba(15,23,42,0.04)]">
            {article.imageUrl && (
              <div className="relative mb-5 h-[200px] sm:h-[260px] md:h-[300px] w-full overflow-hidden rounded-xl bg-[var(--color-field)]">
                <ArticleImage
                  src={article.imageUrl}
                  alt={article.title ?? 'Article'}
                  priority
                  width={900}
                  height={300}
                  className="h-full w-full object-cover"
                />
              </div>
            )}

            <h2 className="text-xl sm:text-2xl font-bold leading-[1.35] text-[var(--color-ink)] break-words [overflow-wrap:anywhere]">
              {article.title ?? ''}
            </h2>

            <div className="mt-2.5 flex flex-wrap items-center justify-between gap-2">
              <div className="flex flex-wrap items-center gap-x-2 gap-y-1 text-xs text-[var(--color-muted)]">
                {article.source && article.source.length > 0 && (
                  <span className="font-semibold text-[var(--color-badge)] break-words">
                    {article.source}
                  </span>
                )}
                {article.source && (dateText || article.category) && (
                  <span aria-hidden="true">·</span>
                )}
                {dateText && <span className="tabular-nums">{dateText}</span>}
                {dateText && article.category && <span aria-hidden="true">·</span>}
                {article.category && <span>{article.category}</span>}
                <span aria-hidden="true">·</span>
                <span className="inline-flex items-center gap-1 tabular-nums">
                  <Clock className="h-3.5 w-3.5" />
                  <span>{t('min_read', { min: readingMinutes })}</span>
                </span>
              </div>

              <div className="flex items-center gap-2">
                <ArticleBookmarkButton article={article} variant="button" />
                <ArticleShareButton article={article} align="right" />
              </div>
            </div>

            {article.summary && article.summary.length > 0 && (
              <div className="mt-4 rounded-xl border border-[var(--color-line)]/80 bg-[var(--color-surface)] p-4">
                <p className="text-xs font-semibold uppercase tracking-wider text-[var(--color-muted)]">
                  {t('article_full_story_heading')}
                </p>
                <p
                  className={`mt-2 text-[var(--color-ink)]/95 break-words [overflow-wrap:anywhere] ${fontClasses[readerFontSize].summary}`}
                >
                  {article.summary}
                </p>
              </div>
            )}

            {bodyParagraphs.length > 0 && (
              <div
                className={`mt-5 space-y-4 text-[var(--color-ink)]/90 break-words [overflow-wrap:anywhere] ${fontClasses[readerFontSize].body}`}
              >
                {bodyParagraphs.map((paragraph, idx) => (
                  <p key={`article-body-${idx}`}>{paragraph}</p>
                ))}
              </div>
            )}

            {article.source && (
              <p className="mt-5 border-t border-[var(--color-line)]/70 pt-3.5 text-xs leading-relaxed text-[var(--color-muted)]">
                {t('article_source_note', { source: article.source })}
              </p>
            )}

            {inArticleAdEligible && (
              <AdPlacementArea
                placement="in_article"
                eligible={inArticleAdEligible}
                className="my-5"
              />
            )}

            {article.url && article.url.length > 0 && (
              <div className="mt-5 pb-2">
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
          </article>
        ) : (
          <div className="rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] px-6 py-16 text-center">
            <FileText className="mx-auto h-12 w-12 text-[var(--color-muted)]" />
            <h2 className="mt-4 text-xl font-semibold text-[var(--color-ink)]">
              {t('article_number', { id: id ?? '' })}
            </h2>
            <p className="mx-auto mt-2 max-w-md text-sm leading-relaxed text-[var(--color-muted)]">
              {t('article_not_found_desc')}
            </p>
            <div className="mt-6 flex flex-wrap items-center justify-center gap-3">
              <button
                type="button"
                onClick={() => openOriginalUrl(shareFallbackUrl)}
                className="inline-flex items-center gap-2 rounded-full bg-[var(--color-accent)] px-5 py-2.5 text-sm font-semibold text-[var(--color-on-accent)] transition-opacity hover:opacity-90 cursor-pointer"
              >
                <ExternalLink className="h-[18px] w-[18px]" />
                <span>{t('open_article_on_web')}</span>
              </button>
              <Link
                to="/more"
                className="inline-flex items-center gap-2 rounded-full border border-[var(--color-line)] bg-[var(--color-surface)] px-5 py-2.5 text-sm font-medium text-[var(--color-ink)] hover:bg-[var(--color-field)]"
              >
                <Newspaper className="h-4 w-4 text-[var(--color-accent)]" />
                <span>{t('browse_latest_news')}</span>
              </Link>
            </div>
          </div>
        )}
      </div>
    </div>
  );
}
