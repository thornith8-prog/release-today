import { Fragment, useCallback, useEffect, useRef, useState } from 'react';
import { FileText, RefreshCw } from 'lucide-react';
import { useApp } from '../context/AppContext';
import { NewsRepository } from '../services/repositories';
import type { ArticleData } from '../types/models';
import { computeNextPageState, mergeUniqueArticles } from '../utils/articleFeedUtils';
import { AiAssistantIcon } from '../components/AiAssistantIcon';
import { InFeedAdUnit } from '../components/InFeedAdUnit';
import { ResultTile } from '../components/ResultTile';
import { ErrorView, ShimmerResultList } from '../components/StatusViews';

const PAGE_LIMIT = 10;

export function MorePage() {
  const { isOnline, onlineRecoveryCount, t } = useApp();
  const [articles, setArticles] = useState<ArticleData[]>([]);
  const [isLoading, setIsLoading] = useState<boolean>(true);
  const [isLoadingMore, setIsLoadingMore] = useState<boolean>(false);
  const [hasMore, setHasMore] = useState<boolean>(true);
  const [error, setError] = useState<string | null>(null);

  const isOnlineRef = useRef<boolean>(isOnline);
  isOnlineRef.current = isOnline;
  const errorRef = useRef<string | null>(error);
  errorRef.current = error;
  const articlesRef = useRef<ArticleData[]>(articles);
  articlesRef.current = articles;

  const nextPageRef = useRef<number>(1);
  const hasMoreRef = useRef<boolean>(true);
  const fetchingRef = useRef<boolean>(false);
  const mountedRef = useRef<boolean>(true);
  const scrollContainerRef = useRef<HTMLDivElement | null>(null);
  const loadMoreSentinelRef = useRef<HTMLDivElement | null>(null);

  useEffect(() => {
    mountedRef.current = true;
    return () => {
      mountedRef.current = false;
    };
  }, []);

  const loadFirst = useCallback(async (force = false) => {
    if (!force && articlesRef.current.length > 0) return;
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
    nextPageRef.current = 1;
    hasMoreRef.current = true;
    setHasMore(true);

    try {
      const res = await NewsRepository.latest(1, PAGE_LIMIT, true);
      if (!mountedRef.current) return;
      const list = res.data ?? [];
      const { merged, addedCount } = mergeUniqueArticles([], list);
      const nextState = computeNextPageState({
        requestedPage: 1,
        pageLimit: PAGE_LIMIT,
        incomingCount: list.length,
        addedCount,
        pagination: res.pagination,
      });
      setArticles(merged);
      nextPageRef.current = nextState.nextPage;
      hasMoreRef.current = nextState.hasMore;
      setHasMore(nextState.hasMore);
    } catch (err) {
      if (!mountedRef.current) return;
      const msg = err instanceof Error ? err.message.trim() : '';
      setError(msg || 'Failed to load articles.');
    } finally {
      fetchingRef.current = false;
      if (mountedRef.current) {
        setIsLoading(false);
      }
    }
  }, []);

  const loadMore = useCallback(async () => {
    if (
      fetchingRef.current ||
      !hasMoreRef.current ||
      !isOnlineRef.current ||
      articlesRef.current.length === 0
    ) {
      return;
    }

    const targetPage = Math.max(1, nextPageRef.current);
    fetchingRef.current = true;
    setIsLoadingMore(true);
    setError(null);

    try {
      const res = await NewsRepository.latest(targetPage, PAGE_LIMIT, true);
      if (!mountedRef.current) return;
      const list = res.data ?? [];
      const { merged, addedCount } = mergeUniqueArticles(articlesRef.current, list);
      if (addedCount > 0) {
        setArticles(merged);
      }
      const nextState = computeNextPageState({
        requestedPage: targetPage,
        pageLimit: PAGE_LIMIT,
        incomingCount: list.length,
        addedCount,
        pagination: res.pagination,
      });
      nextPageRef.current = nextState.nextPage;
      hasMoreRef.current = nextState.hasMore;
      setHasMore(nextState.hasMore);
    } catch (err) {
      if (!mountedRef.current) return;
      const msg = err instanceof Error ? err.message.trim() : '';
      setError(msg || 'Failed to load articles.');
    } finally {
      fetchingRef.current = false;
      if (mountedRef.current) {
        setIsLoadingMore(false);
      }
    }
  }, []);

  // Always load page 1 (?page=1&limit=10&explain=true) when opening the More page
  useEffect(() => {
    void loadFirst(true);
  }, [loadFirst]);

  // Automatically restore articles or retry failed pagination after internet recovery
  useEffect(() => {
    if (onlineRecoveryCount === 0) return;
    if (articlesRef.current.length === 0) {
      void loadFirst(true);
    } else if (errorRef.current) {
      void loadMore();
    }
  }, [loadFirst, loadMore, onlineRecoveryCount]);

  // Observe bottom sentinel inside the scroll container for reliable page-by-page loading
  useEffect(() => {
    const sentinel = loadMoreSentinelRef.current;
    const root = scrollContainerRef.current;
    if (!sentinel || !root || !hasMore || isLoading || isLoadingMore || error) {
      return;
    }
    if (typeof IntersectionObserver === 'undefined') return;

    const observer = new IntersectionObserver(
      (entries) => {
        if (entries.some((entry) => entry.isIntersecting)) {
          void loadMore();
        }
      },
      {
        root,
        rootMargin: '220px 0px',
      },
    );
    observer.observe(sentinel);
    return () => observer.disconnect();
  }, [articles.length, error, hasMore, isLoading, isLoadingMore, loadMore]);

  const handleScroll = () => {
    const el = scrollContainerRef.current;
    if (!el || error) return;
    const distanceToBottom = el.scrollHeight - el.clientHeight - el.scrollTop;
    if (el.scrollHeight > el.clientHeight && distanceToBottom <= 240) {
      void loadMore();
    }
  };

  return (
    <div
      ref={scrollContainerRef}
      onScroll={handleScroll}
      data-testid="more-scroll-container"
      className="h-full overflow-y-auto"
    >
      <div className="mx-auto w-full max-w-[900px] px-3 pt-4 pb-6 sm:px-6">
        <div className="flex flex-wrap items-center justify-between gap-3 border-b border-[var(--color-line)]/70 pb-3.5">
          <div className="flex items-center gap-3">
            <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-xl border border-[var(--color-accent)]/25 bg-[var(--color-accent-soft)] text-[var(--color-accent)]">
              <AiAssistantIcon className="h-5 w-5" />
            </div>
            <h1 className="text-xl sm:text-[24px] font-bold tracking-tight text-[var(--color-ink)] break-words">
              {t('more_news')}
            </h1>
          </div>
          {error && articles.length > 0 && (
            <button
              type="button"
              onClick={() => void loadMore()}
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
            <ErrorView message={error} onRetry={() => void loadFirst(true)} />
          ) : articles.length === 0 ? (
            <div className="flex flex-col items-center rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] py-10 px-4 text-center">
              <FileText className="h-12 w-12 text-[var(--color-muted)]" />
              <p className="mt-2 text-sm text-[var(--color-ink)]">
                {t('no_articles_available')}
              </p>
              <button
                type="button"
                onClick={() => void loadFirst(true)}
                className="mt-4 inline-flex items-center gap-1.5 rounded-lg px-3 py-1.5 text-sm font-medium text-[var(--color-badge)] hover:bg-[var(--color-field)] cursor-pointer"
              >
                <RefreshCw className="h-4 w-4" />
                <span>{t('retry')}</span>
              </button>
            </div>
          ) : (
            <div
              data-testid="more-articles-list"
              className="rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] px-1 sm:px-2 py-1 divide-y divide-[var(--color-line)]/60 shadow-[0_2px_10px_rgba(15,23,42,0.04)]"
            >
              {articles.map((article, idx) => {
                const itemKey = `${article.id ?? article.url ?? 'more-art'}-${idx}`;
                return (
                  <Fragment key={itemKey}>
                    <div className="py-1" data-testid="more-article-item">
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

          {articles.length > 0 && hasMore && (
            <div ref={loadMoreSentinelRef} className="h-4 w-full" aria-hidden="true" />
          )}

          {isLoadingMore && articles.length > 0 && (
            <div className="flex h-20 items-center justify-center">
              <div className="h-7 w-7 animate-spin rounded-full border-2 border-[var(--color-field)] border-t-[var(--color-accent)]" />
            </div>
          )}

          {error && articles.length > 0 && !isLoadingMore && (
            <div className="mt-4 flex flex-col items-center gap-2 rounded-xl border border-[var(--color-line)] bg-[var(--color-surface)] px-4 py-4 text-center">
              <p className="text-sm text-[var(--color-muted)]">{error}</p>
              <button
                type="button"
                onClick={() => void loadMore()}
                className="inline-flex items-center gap-1.5 rounded-lg px-3.5 py-1.5 text-sm font-medium text-[var(--color-badge)] hover:bg-[var(--color-field)] cursor-pointer"
              >
                <RefreshCw className="h-4 w-4" />
                <span>{t('retry')}</span>
              </button>
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
