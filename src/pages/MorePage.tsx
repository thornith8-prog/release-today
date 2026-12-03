import { Fragment, useCallback, useEffect, useRef, useState } from 'react';
import { FileText, RefreshCw } from 'lucide-react';
import { useApp } from '../context/AppContext';
import { NewsRepository } from '../services/repositories';
import type { ArticleData } from '../types/models';
import { InFeedAdUnit } from '../components/InFeedAdUnit';
import { ResultTile } from '../components/ResultTile';
import { ErrorView, ShimmerResultList } from '../components/StatusViews';

const PAGE_LIMIT = 20;

function getArticleIdentity(article: ArticleData): string | null {
  if (article.id !== undefined) return `id:${article.id}`;
  if (article.url && article.url.trim().length > 0) return `url:${article.url.trim()}`;
  return null;
}

function mergeUniqueArticles(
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

export function MorePage() {
  const { homeArticles, isOnline, onlineRecoveryCount, t } = useApp();
  const [articles, setArticles] = useState<ArticleData[]>(() =>
    homeArticles.length > 0 ? mergeUniqueArticles([], homeArticles).merged : [],
  );
  const [isLoading, setIsLoading] = useState<boolean>(homeArticles.length === 0);
  const [isLoadingMore, setIsLoadingMore] = useState<boolean>(false);
  const [error, setError] = useState<string | null>(null);

  const isOnlineRef = useRef<boolean>(isOnline);
  isOnlineRef.current = isOnline;
  const errorRef = useRef<string | null>(error);
  errorRef.current = error;

  const articlesRef = useRef<ArticleData[]>(articles);
  articlesRef.current = articles;

  const skipRef = useRef<number>(homeArticles.length);
  const lastPageFullRef = useRef<boolean>(true);
  const fetchingRef = useRef<boolean>(false);
  const scrollContainerRef = useRef<HTMLDivElement | null>(null);

  const loadFirst = useCallback(
    async (force = false) => {
      if (!force && articlesRef.current.length > 0) return;
      if (!force && homeArticles.length > 0) {
        const { merged } = mergeUniqueArticles([], homeArticles);
        setArticles(merged);
        skipRef.current = merged.length;
        setError(null);
        setIsLoading(false);
        return;
      }
      if (fetchingRef.current) return;
      if (!isOnlineRef.current) {
        setIsLoading(false);
        if (articlesRef.current.length === 0) {
          setError('No internet connection. Waiting to reconnect…');
        }
        return;
      }
      fetchingRef.current = true;
      setIsLoading(true);
      setError(null);
      skipRef.current = 0;
      lastPageFullRef.current = true;
      try {
        const res = await NewsRepository.latest(0, PAGE_LIMIT);
        const list = res.data ?? [];
        const { merged } = mergeUniqueArticles([], list);
        setArticles(merged);
        if (list.length < PAGE_LIMIT) {
          lastPageFullRef.current = false;
        } else {
          skipRef.current = list.length;
        }
      } catch (err) {
        const msg = err instanceof Error ? err.message.trim() : '';
        setError(msg || 'Failed to load articles.');
      } finally {
        setIsLoading(false);
        fetchingRef.current = false;
      }
    },
    [homeArticles],
  );

  const loadMore = useCallback(async () => {
    if (
      fetchingRef.current ||
      isLoading ||
      isLoadingMore ||
      !lastPageFullRef.current ||
      !isOnlineRef.current
    ) {
      return;
    }
    fetchingRef.current = true;
    setIsLoadingMore(true);
    setError(null);
    try {
      const res = await NewsRepository.latest(skipRef.current, PAGE_LIMIT);
      const list = res.data ?? [];
      const { merged, addedCount } = mergeUniqueArticles(articlesRef.current, list);
      if (addedCount > 0) {
        setArticles(merged);
      }
      if (list.length < PAGE_LIMIT || addedCount === 0) {
        lastPageFullRef.current = false;
      } else {
        skipRef.current += list.length;
      }
    } catch (err) {
      const msg = err instanceof Error ? err.message.trim() : '';
      setError(msg || 'Failed to load articles.');
    } finally {
      setIsLoadingMore(false);
      fetchingRef.current = false;
    }
  }, [isLoading, isLoadingMore]);

  useEffect(() => {
    if (articles.length === 0) {
      loadFirst(false);
    }
  }, [articles.length, loadFirst]);

  // Seed from homeArticles if they finish loading after MorePage mounted empty
  useEffect(() => {
    if (articles.length === 0 && homeArticles.length > 0 && !fetchingRef.current) {
      const { merged } = mergeUniqueArticles([], homeArticles);
      setArticles(merged);
      skipRef.current = merged.length;
      setError(null);
      setIsLoading(false);
    }
  }, [articles.length, homeArticles]);

  // Automatically restore articles or retry failed pagination after internet recovery
  useEffect(() => {
    if (onlineRecoveryCount === 0) return;
    if (articlesRef.current.length === 0) {
      void loadFirst(true);
    } else if (errorRef.current) {
      void loadMore();
    }
  }, [loadFirst, loadMore, onlineRecoveryCount]);

  const handleScroll = () => {
    const el = scrollContainerRef.current;
    if (!el) return;
    const distanceToBottom = el.scrollHeight - el.clientHeight - el.scrollTop;
    if (el.scrollHeight > el.clientHeight && distanceToBottom <= 200) {
      loadMore();
    }
  };

  return (
    <div
      ref={scrollContainerRef}
      onScroll={handleScroll}
      className="h-full overflow-y-auto"
    >
      <div className="mx-auto w-full max-w-[900px] px-3 pt-4 pb-6 sm:px-6">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <h1 className="text-xl sm:text-[24px] font-semibold tracking-tight text-[var(--color-ink)] break-words">
            {t('more_news')}
          </h1>
          {error && articles.length > 0 && (
            <button
              type="button"
              onClick={loadMore}
              className="inline-flex items-center gap-1.5 rounded-lg px-3 py-1.5 text-sm font-medium text-[var(--color-badge)] hover:bg-[var(--color-field)] cursor-pointer"
            >
              <RefreshCw className="h-4 w-4" />
              <span>{t('retry')}</span>
            </button>
          )}
        </div>

        <div className="mt-4">
          {isLoading && articles.length === 0 ? (
            <ShimmerResultList />
          ) : error && articles.length === 0 ? (
            <ErrorView message={error} onRetry={() => loadFirst(true)} />
          ) : articles.length === 0 ? (
            <div className="flex flex-col items-center rounded-2xl border border-[var(--color-line)] bg-[var(--color-surface)] py-10 px-4 text-center">
              <FileText className="h-12 w-12 text-[var(--color-muted)]" />
              <p className="mt-2 text-sm text-[var(--color-ink)]">
                {t('no_articles_available')}
              </p>
              <button
                type="button"
                onClick={() => loadFirst(true)}
                className="mt-4 inline-flex items-center gap-1.5 rounded-lg px-3 py-1.5 text-sm font-medium text-[var(--color-badge)] hover:bg-[var(--color-field)] cursor-pointer"
              >
                <RefreshCw className="h-4 w-4" />
                <span>{t('retry')}</span>
              </button>
            </div>
          ) : (
            <div className="rounded-2xl border border-[var(--color-line)] bg-[var(--color-surface)] px-1 sm:px-2 py-1 divide-y divide-[var(--color-line)]/60 shadow-[0_1px_6px_rgba(0,0,0,0.04)]">
              {articles.map((article, idx) => {
                const itemKey = `${article.id ?? article.url ?? 'more-art'}-${idx}`;
                return (
                  <Fragment key={itemKey}>
                    <div className="py-1">
                      <ResultTile article={article} priority={idx < 4} />
                    </div>
                    {(idx + 1) % 3 === 0 && (
                      <InFeedAdUnit
                        key={`more-ad-${idx + 1}`}
                        occurrenceIndex={Math.floor(idx / 3)}
                      />
                    )}
                  </Fragment>
                );
              })}
            </div>
          )}

          {isLoadingMore && articles.length > 0 && (
            <div className="flex h-20 items-center justify-center">
              <div className="h-7 w-7 animate-spin rounded-full border-2 border-[var(--color-field)] border-t-[var(--color-accent)]" />
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
