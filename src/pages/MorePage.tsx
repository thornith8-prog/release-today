import { Fragment, useCallback, useEffect, useRef, useState } from 'react';
import { FileText, RefreshCw } from 'lucide-react';
import { useApp } from '../context/AppContext';
import { FeedCacheStorage } from '../core/storage';
import { NewsRepository } from '../services/repositories';
import type { ArticleData } from '../types/models';
import {
  canServeAdsOnScreen,
  filterEnglishArticles,
  filterKhmerArticles,
} from '../utils/adPolicyUtils';
import {
  computeNextPageState,
  createArticleKeyFactory,
  haveArticlesChanged,
  mergeUniqueArticles,
} from '../utils/articleFeedUtils';
import { AiAssistantIcon } from '../components/AiAssistantIcon';
import { InFeedAdUnit } from '../components/InFeedAdUnit';
import { ResultTile } from '../components/ResultTile';
import { ErrorView, ShimmerResultList } from '../components/StatusViews';

const PAGE_LIMIT = 10;

export function MorePage() {
  const { user, language, adsConfig, isOnline, onlineRecoveryCount, t } = useApp();
  const userId = user?.userId ?? null;

  const [initialCache] = useState(() => FeedCacheStorage.getMoreArticles(userId));
  const initialCachedList =
    language === 'en'
      ? filterEnglishArticles(initialCache?.data.articles ?? [])
      : filterKhmerArticles(initialCache?.data.articles ?? []);

  const initialPaginationState =
    initialCache && initialCachedList.length > 0
      ? computeNextPageState({
          requestedPage: initialCache.data.pagination?.page ?? 1,
          pageLimit: PAGE_LIMIT,
          incomingCount: initialCachedList.length,
          addedCount: initialCachedList.length,
          pagination: initialCache.data.pagination,
        })
      : { currentPage: 1, nextPage: 1, hasMore: true };

  const [articles, setArticles] = useState<ArticleData[]>(() => initialCachedList);
  const [isLoading, setIsLoading] = useState<boolean>(
    () => initialCachedList.length === 0,
  );
  const [isLoadingMore, setIsLoadingMore] = useState<boolean>(false);
  const [hasMore, setHasMore] = useState<boolean>(() => initialPaginationState.hasMore);
  const [error, setError] = useState<string | null>(null);

  const isOnlineRef = useRef<boolean>(isOnline);
  isOnlineRef.current = isOnline;
  const languageRef = useRef(language);
  languageRef.current = language;
  const errorRef = useRef<string | null>(error);
  errorRef.current = error;
  const articlesRef = useRef<ArticleData[]>(articles);
  articlesRef.current = articles;
  const userIdRef = useRef<string | null>(userId);
  userIdRef.current = userId;

  const nextPageRef = useRef<number>(initialPaginationState.nextPage);
  const hasMoreRef = useRef<boolean>(initialPaginationState.hasMore);
  const loadedPagesRef = useRef<number>(initialCachedList.length > 0 ? 1 : 0);
  const fetchingFirstRef = useRef<boolean>(false);
  const fetchingMoreRef = useRef<boolean>(false);
  const firstRequestIdRef = useRef<number>(0);
  const mountedRef = useRef<boolean>(true);
  const scrollContainerRef = useRef<HTMLDivElement | null>(null);
  const loadMoreSentinelRef = useRef<HTMLDivElement | null>(null);

  useEffect(() => {
    mountedRef.current = true;
    return () => {
      mountedRef.current = false;
    };
  }, []);

  const loadFirst = useCallback(async (force = false, silent = false) => {
    const scopeUserId = userIdRef.current;
    const activeLang = languageRef.current;

    if (articlesRef.current.length === 0) {
      const cached = FeedCacheStorage.getMoreArticles(scopeUserId);
      const cachedArticles =
        activeLang === 'en'
          ? filterEnglishArticles(cached?.data.articles ?? [])
          : filterKhmerArticles(cached?.data.articles ?? []);
      if (cached && cachedArticles.length > 0) {
        const cachedState = computeNextPageState({
          requestedPage: cached.data.pagination?.page ?? 1,
          pageLimit: PAGE_LIMIT,
          incomingCount: cachedArticles.length,
          addedCount: cachedArticles.length,
          pagination: cached.data.pagination,
        });
        articlesRef.current = cachedArticles;
        loadedPagesRef.current = 1;
        nextPageRef.current = cachedState.nextPage;
        hasMoreRef.current = cachedState.hasMore;
        setArticles(cachedArticles);
        setHasMore(cachedState.hasMore);
        setIsLoading(false);
        silent = true;
      }
    }

    if (!force && articlesRef.current.length > 0) return;
    if (fetchingFirstRef.current) return;

    if (!isOnlineRef.current) {
      setIsLoading(false);
      if (articlesRef.current.length === 0) {
        setError('No internet connection. Waiting to reconnect…');
      }
      return;
    }

    const reqId = ++firstRequestIdRef.current;
    fetchingFirstRef.current = true;
    const isSilentBackground = silent && articlesRef.current.length > 0;

    if (!isSilentBackground) {
      setIsLoading(true);
      setError(null);
      nextPageRef.current = 1;
      hasMoreRef.current = true;
      setHasMore(true);
    }

    try {
      const res = await NewsRepository.latest(1, PAGE_LIMIT, true);
      if (!mountedRef.current || reqId !== firstRequestIdRef.current) return;

      let list = res.data ?? [];
      if (activeLang === 'en') {
        const englishFromRecs = filterEnglishArticles(list);
        if (englishFromRecs.length < PAGE_LIMIT) {
          try {
            const feedRes = await NewsRepository.latestFeed(50);
            if (!mountedRef.current || reqId !== firstRequestIdRef.current) return;
            const englishFromFeed = filterEnglishArticles(feedRes.data ?? []);
            const { merged: combinedEnglish } = mergeUniqueArticles(
              englishFromRecs,
              englishFromFeed,
            );
            list = combinedEnglish;
          } catch {
            list = englishFromRecs;
          }
        } else {
          list = englishFromRecs;
        }
      }

      const { merged: freshPage1, addedCount } = mergeUniqueArticles([], list);
      const nextState = computeNextPageState({
        requestedPage: 1,
        pageLimit: PAGE_LIMIT,
        incomingCount: list.length,
        addedCount,
        pagination: res.pagination,
      });

      if (freshPage1.length > 0) {
        FeedCacheStorage.saveMoreArticles(
          { articles: freshPage1, pagination: res.pagination },
          scopeUserId,
        );
      }

      if (!isSilentBackground || loadedPagesRef.current <= 1) {
        if (haveArticlesChanged(articlesRef.current, freshPage1)) {
          setArticles(freshPage1);
        }
        loadedPagesRef.current = 1;
        nextPageRef.current = nextState.nextPage;
        hasMoreRef.current = nextState.hasMore;
        setHasMore(nextState.hasMore);
        setError(null);
      } else if (freshPage1.length > 0) {
        const { merged: combined } = mergeUniqueArticles(freshPage1, articlesRef.current);
        if (haveArticlesChanged(articlesRef.current, combined)) {
          setArticles(combined);
        }
      }
    } catch (err) {
      if (!mountedRef.current || reqId !== firstRequestIdRef.current) return;
      if (articlesRef.current.length === 0) {
        const msg = err instanceof Error ? err.message.trim() : '';
        setError(msg || 'Failed to load articles.');
      }
    } finally {
      if (reqId === firstRequestIdRef.current) {
        fetchingFirstRef.current = false;
      }
      if (mountedRef.current) {
        setIsLoading(false);
      }
    }
  }, []);

  const loadMore = useCallback(async () => {
    if (
      fetchingMoreRef.current ||
      isLoading ||
      !hasMoreRef.current ||
      !isOnlineRef.current ||
      articlesRef.current.length === 0
    ) {
      return;
    }

    const activeLang = languageRef.current;
    const targetPage = Math.max(1, nextPageRef.current);
    fetchingMoreRef.current = true;
    setIsLoadingMore(true);
    setError(null);

    try {
      const res = await NewsRepository.latest(targetPage, PAGE_LIMIT, true);
      if (!mountedRef.current) return;
      const rawList = res.data ?? [];
      const list = activeLang === 'en' ? filterEnglishArticles(rawList) : rawList;
      const { merged, addedCount } = mergeUniqueArticles(articlesRef.current, list);
      if (addedCount > 0) {
        setArticles(merged);
      }
      loadedPagesRef.current = Math.max(loadedPagesRef.current, targetPage);
      const nextState = computeNextPageState({
        requestedPage: targetPage,
        pageLimit: PAGE_LIMIT,
        incomingCount: rawList.length,
        addedCount: rawList.length > 0 ? Math.max(addedCount, 1) : 0,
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
      fetchingMoreRef.current = false;
      if (mountedRef.current) {
        setIsLoadingMore(false);
      }
    }
  }, [isLoading]);

  // Render cached recommendations immediately on mount and silently refresh page 1 in background
  useEffect(() => {
    void loadFirst(true, articlesRef.current.length > 0);
  }, [loadFirst]);

  // Refresh if reading language changes between English and Khmer
  const prevLangRef = useRef(language);
  useEffect(() => {
    if (prevLangRef.current === language) return;
    prevLangRef.current = language;
    articlesRef.current = [];
    loadedPagesRef.current = 0;
    setArticles([]);
    void loadFirst(true, false);
  }, [language, loadFirst]);

  // Refresh in background if user signs in/out while viewing MorePage
  const prevUserIdRef = useRef<string | null>(userId);
  useEffect(() => {
    if (prevUserIdRef.current === userId) return;
    prevUserIdRef.current = userId;
    const cached = FeedCacheStorage.getMoreArticles(userId);
    const cachedArticles =
      languageRef.current === 'en'
        ? filterEnglishArticles(cached?.data.articles ?? [])
        : (cached?.data.articles ?? []);
    if (cached && cachedArticles.length > 0) {
      if (haveArticlesChanged(articlesRef.current, cachedArticles)) {
        setArticles(cachedArticles);
      }
      loadedPagesRef.current = 1;
    }
    void loadFirst(true, articlesRef.current.length > 0);
  }, [loadFirst, userId]);

  // Automatically restore articles or retry failed pagination after internet recovery
  useEffect(() => {
    if (onlineRecoveryCount === 0) return;
    if (articlesRef.current.length === 0) {
      void loadFirst(true, false);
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

  const visibleArticles =
    language === 'en' ? filterEnglishArticles(articles) : articles;

  const moreAdEligible =
    !isLoading &&
    canServeAdsOnScreen({
      pathname: '/more',
      language,
      isOnline,
      adsEnabled: Boolean(adsConfig?.adsEnabled),
      hasPublisherContent: visibleArticles.length >= 3,
      contentTexts: visibleArticles
        .slice(0, 8)
        .map((article) => `${article.title ?? ''} ${article.summary ?? ''}`),
    });

  const nextArticleKey = createArticleKeyFactory('more-art');

  return (
    <div
      ref={scrollContainerRef}
      onScroll={handleScroll}
      data-testid="more-scroll-container"
      className="h-full overflow-y-auto"
    >
      <div className="mx-auto w-full max-w-[900px] px-3 pt-4 pb-6 sm:px-6">
        <div className="flex flex-wrap items-start justify-between gap-3 border-b border-[var(--color-line)]/70 pb-3.5">
          <div className="flex items-start gap-3">
            <div className="mt-0.5 flex h-9 w-9 shrink-0 items-center justify-center rounded-xl border border-[var(--color-accent)]/25 bg-[var(--color-accent-soft)] text-[var(--color-accent)]">
              <AiAssistantIcon className="h-5 w-5" />
            </div>
            <div>
              <h1 className="text-xl sm:text-[24px] font-bold tracking-tight text-[var(--color-ink)] break-words">
                {t('more_news')}
              </h1>
              <p className="mt-1 text-xs sm:text-sm text-[var(--color-muted)]">
                {t('more_news_subtitle')}
              </p>
            </div>
          </div>
          {error && visibleArticles.length > 0 && (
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
          {isLoading && visibleArticles.length === 0 ? (
            <ShimmerResultList />
          ) : error && visibleArticles.length === 0 ? (
            <ErrorView message={error} onRetry={() => void loadFirst(true, false)} />
          ) : visibleArticles.length === 0 ? (
            <div className="flex flex-col items-center rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] py-10 px-4 text-center">
              <FileText className="h-12 w-12 text-[var(--color-muted)]" />
              <p className="mt-2 text-sm text-[var(--color-ink)]">
                {t('no_articles_available')}
              </p>
              <button
                type="button"
                onClick={() => void loadFirst(true, false)}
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
              {visibleArticles.map((article, idx) => {
                const itemKey = nextArticleKey(article, idx);
                return (
                  <Fragment key={itemKey}>
                    <div className="py-1" data-testid="more-article-item">
                      <ResultTile article={article} priority={idx < 4} />
                    </div>
                    {moreAdEligible && (idx + 1) % 3 === 0 && (
                      <InFeedAdUnit
                        key={`more-ad-${idx + 1}`}
                        occurrenceIndex={Math.floor(idx / 3)}
                        eligible={moreAdEligible}
                      />
                    )}
                  </Fragment>
                );
              })}
            </div>
          )}

          {visibleArticles.length > 0 && hasMore && (
            <div ref={loadMoreSentinelRef} className="h-4 w-full" aria-hidden="true" />
          )}

          {isLoadingMore && visibleArticles.length > 0 && (
            <div className="flex h-20 items-center justify-center">
              <div className="h-7 w-7 animate-spin rounded-full border-2 border-[var(--color-field)] border-t-[var(--color-accent)]" />
            </div>
          )}

          {error && visibleArticles.length > 0 && !isLoadingMore && (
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
