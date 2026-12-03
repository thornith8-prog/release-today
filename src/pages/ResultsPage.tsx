import { useCallback, useEffect, useRef, useState } from 'react';
import { useParams, useSearchParams } from 'react-router-dom';
import { useApp } from '../context/AppContext';
import { NewsRepository, TopicRepository } from '../services/repositories';
import type { ChatTurn } from '../types/models';
import { ChatPage } from '../components/ChatPage';
import { ChatErrorBanner } from '../components/ChatWidgets';

let nextTurnSeq = 0;
function createTurnId(): string {
  nextTurnSeq += 1;
  return `turn-${Date.now()}-${nextTurnSeq}`;
}

export function ResultsPage() {
  const { topicId: topicIdParam } = useParams<{ topicId?: string }>();
  const [searchParams] = useSearchParams();
  const {
    user,
    setActiveTopicId,
    registerSearchSubmitHandler,
    loadTopics,
    onlineRecoveryCount,
  } = useApp();

  const isTopicRoute = topicIdParam !== undefined;
  const routeTopicId = isTopicRoute ? parseInt(topicIdParam, 10) || 0 : null;
  const searchQuery = searchParams.get('q') ?? '';
  const searchTopicParam = searchParams.get('topicId');
  const initialSearchTopicId =
    searchTopicParam !== null && searchTopicParam !== ''
      ? parseInt(searchTopicParam, 10) || null
      : null;
  const topicLabelParam = searchParams.get('label') ?? '';

  const [turns, setTurns] = useState<ChatTurn[]>([]);
  const [topicPrompt, setTopicPrompt] = useState<string>('');
  const [isLoading, setIsLoading] = useState<boolean>(true);
  const [isLoadingMore, setIsLoadingMore] = useState<boolean>(false);
  const [topError, setTopError] = useState<string | null>(null);
  const [hasMore, setHasMore] = useState<boolean>(false);

  const currentTopicIdRef = useRef<number | null>(
    isTopicRoute ? routeTopicId : initialSearchTopicId,
  );
  const offsetRef = useRef<number>(0);
  const totalRef = useRef<number | null>(null);
  const scrollRef = useRef<HTMLDivElement | null>(null);
  const turnPromptRefs = useRef<Record<string, HTMLDivElement | null>>({});
  const hasScrolledInitialRef = useRef<boolean>(false);
  const loadRequestIdRef = useRef<number>(0);

  const isSignedIn = user !== null;
  const isSignedInRef = useRef(isSignedIn);
  isSignedInRef.current = isSignedIn;

  const effectiveRequestTopicId = useCallback((): number | undefined => {
    if (!isSignedInRef.current) return 0;
    return currentTopicIdRef.current ?? undefined;
  }, []);

  const registerTurnPromptRef = useCallback(
    (turnId: string, el: HTMLDivElement | null) => {
      if (el) {
        turnPromptRefs.current[turnId] = el;
      } else {
        delete turnPromptRefs.current[turnId];
      }
    },
    [],
  );

  const scrollToTurn = useCallback((turnId?: string) => {
    window.requestAnimationFrame(() => {
      if (turnId && turnPromptRefs.current[turnId]) {
        turnPromptRefs.current[turnId]?.scrollIntoView({
          behavior: 'smooth',
          block: 'start',
        });
        return;
      }
      const el = scrollRef.current;
      if (el) {
        el.scrollTo({ top: el.scrollHeight, behavior: 'smooth' });
      }
    });
  }, []);

  const loadInitial = useCallback(async () => {
    const requestId = ++loadRequestIdRef.current;
    hasScrolledInitialRef.current = false;
    setTopError(null);
    setHasMore(false);
    offsetRef.current = 0;
    totalRef.current = null;

    if (isTopicRoute && routeTopicId !== null) {
      currentTopicIdRef.current = routeTopicId;
      setActiveTopicId(routeTopicId);
      setTopicPrompt(topicLabelParam || 'Topic');
      setTurns([]);
      setIsLoading(true);
      try {
        const res = await TopicRepository.entries(routeTopicId, 10, 0);
        if (requestId !== loadRequestIdRef.current) return;
        const data = res.data;
        const remoteName = data?.topicName?.trim();
        if (remoteName) setTopicPrompt(remoteName);

        const rawItems = data?.items ? [...data.items].reverse() : [];
        const rawEntries = data?.entries ? [...data.entries].reverse() : [];

        const newTurns: ChatTurn[] = [];
        if (rawItems.length > 0) {
          for (const item of rawItems) {
            newTurns.push({
              id: createTurnId(),
              prompt:
                item.prompt && item.prompt.length > 0
                  ? item.prompt
                  : remoteName || topicLabelParam || 'Topic',
              timestamp: item.createdAt || new Date().toISOString(),
              articles: item.results ?? [],
              isLoading: false,
              error: null,
            });
          }
        } else if (rawEntries.length > 0) {
          newTurns.push({
            id: createTurnId(),
            prompt: remoteName || topicLabelParam || 'Topic',
            timestamp: new Date().toISOString(),
            articles: rawEntries,
            isLoading: false,
            error: null,
          });
        }

        const fetchedItemsCount =
          rawItems.length > 0 ? rawItems.length : rawEntries.length;
        offsetRef.current = (data?.offset ?? 0) + fetchedItemsCount;
        totalRef.current = data?.total ?? 0;
        setHasMore(fetchedItemsCount > 0 && offsetRef.current < (data?.total ?? 0));
        setTurns(newTurns);
      } catch (err) {
        if (requestId !== loadRequestIdRef.current) return;
        const msg = err instanceof Error ? err.message.trim() : '';
        setTopError(msg || 'Failed to load topic entries.');
      } finally {
        if (requestId === loadRequestIdRef.current) {
          setIsLoading(false);
        }
      }
      return;
    }

    // Search route
    currentTopicIdRef.current = isSignedInRef.current ? initialSearchTopicId : null;
    setActiveTopicId(isSignedInRef.current ? initialSearchTopicId : null);

    if (isSignedInRef.current && initialSearchTopicId !== null && !searchQuery.trim()) {
      setTurns([]);
      setIsLoading(true);
      try {
        const res = await TopicRepository.entries(initialSearchTopicId, 20, 0);
        if (requestId !== loadRequestIdRef.current) return;
        const rawItems = res.data?.items ? [...res.data.items].reverse() : [];
        const mappedTurns: ChatTurn[] = rawItems.map((item) => ({
          id: createTurnId(),
          prompt:
            item.prompt && item.prompt.length > 0 ? item.prompt : searchQuery,
          timestamp: item.createdAt || new Date().toISOString(),
          articles: item.results ?? [],
          isLoading: false,
          error: null,
        }));
        if (mappedTurns.length === 0 && searchQuery.trim()) {
          mappedTurns.push({
            id: createTurnId(),
            prompt: searchQuery,
            timestamp: new Date().toISOString(),
            articles: [],
            isLoading: false,
            error: null,
          });
        }
        setTurns(mappedTurns);
      } catch (err) {
        if (requestId !== loadRequestIdRef.current) return;
        const msg = err instanceof Error ? err.message.trim() : '';
        setTopError(msg || 'Failed to load topic history.');
      } finally {
        if (requestId === loadRequestIdRef.current) {
          setIsLoading(false);
        }
      }
      return;
    }

    // Fresh search
    const trimmed = searchQuery.trim();
    if (!trimmed) {
      setTurns([]);
      setIsLoading(false);
      return;
    }

    const firstTurnId = createTurnId();
    setTurns([
      {
        id: firstTurnId,
        prompt: trimmed,
        timestamp: new Date().toISOString(),
        articles: [],
        isLoading: true,
        error: null,
      },
    ]);
    setIsLoading(true);

    try {
      const res = await NewsRepository.search(
        trimmed,
        20,
        effectiveRequestTopicId(),
      );
      if (requestId !== loadRequestIdRef.current) return;
      if (res.topicId !== undefined && isSignedInRef.current) {
        const wasNull = currentTopicIdRef.current === null;
        currentTopicIdRef.current = res.topicId;
        setActiveTopicId(res.topicId);
        if (wasNull) {
          loadTopics();
        }
      }
      setTurns([
        {
          id: firstTurnId,
          prompt: trimmed,
          timestamp: new Date().toISOString(),
          articles: res.data ?? [],
          isLoading: false,
          error: null,
        },
      ]);
    } catch (err) {
      if (requestId !== loadRequestIdRef.current) return;
      const msg = err instanceof Error ? err.message.trim() : '';
      setTurns([
        {
          id: firstTurnId,
          prompt: trimmed,
          timestamp: new Date().toISOString(),
          articles: [],
          isLoading: false,
          error: msg || 'Failed to search articles.',
        },
      ]);
    } finally {
      if (requestId === loadRequestIdRef.current) {
        setIsLoading(false);
      }
    }
  }, [
    effectiveRequestTopicId,
    initialSearchTopicId,
    isTopicRoute,
    loadTopics,
    routeTopicId,
    searchQuery,
    setActiveTopicId,
    topicLabelParam,
  ]);

  const prevSignedInRef = useRef(isSignedIn);

  useEffect(() => {
    loadInitial();
  }, [loadInitial]);

  useEffect(() => {
    const wasSignedIn = prevSignedInRef.current;
    prevSignedInRef.current = isSignedIn;
    if (!wasSignedIn && isSignedIn && isTopicRoute) {
      loadInitial();
    }
  }, [isSignedIn, isTopicRoute, loadInitial]);

  // Scroll to the latest turn once initial data arrives
  useEffect(() => {
    if (!isLoading && turns.length > 0 && !hasScrolledInitialRef.current) {
      hasScrolledInitialRef.current = true;
      scrollToTurn(turns[turns.length - 1].id);
    }
  }, [isLoading, scrollToTurn, turns]);

  const appendSearch = useCallback(
    async (rawFollowUp: string) => {
      const q = rawFollowUp.trim();
      if (!q) return;

      const newTurnId = createTurnId();
      const pendingTurn: ChatTurn = {
        id: newTurnId,
        prompt: q,
        timestamp: new Date().toISOString(),
        articles: [],
        isLoading: true,
        error: null,
      };
      setTurns((prev) => [...prev, pendingTurn]);
      scrollToTurn(newTurnId);

      try {
        const res = await NewsRepository.search(
          q,
          20,
          effectiveRequestTopicId(),
        );
        if (res.topicId !== undefined && isSignedInRef.current) {
          if (!isTopicRoute) {
            const wasNull = currentTopicIdRef.current === null;
            currentTopicIdRef.current = res.topicId;
            setActiveTopicId(res.topicId);
            if (wasNull) {
              loadTopics();
            }
          } else {
            loadTopics();
          }
        }
        setTurns((prev) =>
          prev.map((turn) =>
            turn.id === newTurnId
              ? { ...turn, isLoading: false, articles: res.data ?? [], error: null }
              : turn,
          ),
        );
      } catch (err) {
        const msg = err instanceof Error ? err.message.trim() : '';
        setTurns((prev) =>
          prev.map((turn) =>
            turn.id === newTurnId
              ? {
                  ...turn,
                  isLoading: false,
                  error: msg || 'Failed to search articles.',
                }
              : turn,
          ),
        );
      }
    },
    [
      effectiveRequestTopicId,
      isTopicRoute,
      loadTopics,
      scrollToTurn,
      setActiveTopicId,
    ],
  );

  useEffect(() => {
    registerSearchSubmitHandler(appendSearch);
    return () => {
      registerSearchSubmitHandler(null);
    };
  }, [appendSearch, registerSearchSubmitHandler]);

  const retryTurn = useCallback(
    async (targetTurn: ChatTurn) => {
      setTurns((prev) =>
        prev.map((turn) =>
          turn.id === targetTurn.id
            ? { ...turn, isLoading: true, error: null }
            : turn,
        ),
      );
      try {
        const res = await NewsRepository.search(
          targetTurn.prompt,
          20,
          effectiveRequestTopicId(),
        );
        if (res.topicId !== undefined && isSignedInRef.current) {
          if (!isTopicRoute) {
            const wasNull = currentTopicIdRef.current === null;
            currentTopicIdRef.current = res.topicId;
            setActiveTopicId(res.topicId);
            if (wasNull) {
              loadTopics();
            }
          } else {
            loadTopics();
          }
        }
        setTurns((prev) =>
          prev.map((turn) =>
            turn.id === targetTurn.id
              ? { ...turn, isLoading: false, articles: res.data ?? [], error: null }
              : turn,
          ),
        );
      } catch (err) {
        const msg = err instanceof Error ? err.message.trim() : '';
        setTurns((prev) =>
          prev.map((turn) =>
            turn.id === targetTurn.id
              ? {
                  ...turn,
                  isLoading: false,
                  error: msg || 'Failed to search articles.',
                }
              : turn,
          ),
        );
      }
    },
    [effectiveRequestTopicId, isTopicRoute, loadTopics, setActiveTopicId],
  );

  const turnsRef = useRef<ChatTurn[]>(turns);
  turnsRef.current = turns;
  const topErrorRef = useRef<string | null>(topError);
  topErrorRef.current = topError;

  // Automatically restore failed search turns or topic entries once internet recovers
  useEffect(() => {
    if (onlineRecoveryCount === 0) return;
    if (topErrorRef.current) {
      void loadInitial();
      return;
    }
    const failedTurns = turnsRef.current.filter(
      (turn) => Boolean(turn.error) && turn.articles.length === 0 && !turn.isLoading,
    );
    for (const turn of failedTurns) {
      void retryTurn(turn);
    }
  }, [loadInitial, onlineRecoveryCount, retryTurn]);

  const loadMoreEntries = useCallback(async () => {
    if (!isTopicRoute || routeTopicId === null || isLoadingMore || !hasMore) {
      return;
    }
    setIsLoadingMore(true);
    try {
      const res = await TopicRepository.entries(
        routeTopicId,
        10,
        offsetRef.current,
      );
      const data = res.data;
      const rawItems = data?.items ? [...data.items].reverse() : [];
      const rawEntries = data?.entries ? [...data.entries].reverse() : [];
      const olderTurns: ChatTurn[] = [];
      if (rawItems.length > 0) {
        for (const item of rawItems) {
          olderTurns.push({
            id: createTurnId(),
            prompt:
              item.prompt && item.prompt.length > 0
                ? item.prompt
                : topicPrompt || 'Topic',
            timestamp: item.createdAt || new Date().toISOString(),
            articles: item.results ?? [],
            isLoading: false,
            error: null,
          });
        }
      } else if (rawEntries.length > 0) {
        olderTurns.push({
          id: createTurnId(),
          prompt: topicPrompt || 'Topic',
          timestamp: new Date().toISOString(),
          articles: rawEntries,
          isLoading: false,
          error: null,
        });
      }

      const fetchedItemsCount =
        rawItems.length > 0 ? rawItems.length : rawEntries.length;
      offsetRef.current = (data?.offset ?? offsetRef.current) + fetchedItemsCount;
      totalRef.current = data?.total ?? totalRef.current;
      setHasMore(
        fetchedItemsCount > 0 && offsetRef.current < (totalRef.current ?? 0),
      );
      if (olderTurns.length > 0) {
        setTurns((prev) => [...olderTurns, ...prev]);
      }
    } catch (err) {
      const msg = err instanceof Error ? err.message.trim() : '';
      setTopError(msg || 'Failed to load older entries.');
    } finally {
      setIsLoadingMore(false);
    }
  }, [hasMore, isLoadingMore, isTopicRoute, routeTopicId, topicPrompt]);

  const headerPrompt = isTopicRoute
    ? topicPrompt || topicLabelParam || 'Topic'
    : searchQuery;
  const anyLoading = isLoading || turns.some((t) => t.isLoading);

  return (
    <ChatPage
      prompt={headerPrompt}
      topErrorView={
        topError && turns.length === 0 ? (
          <ChatErrorBanner message={topError} onRetry={loadInitial} />
        ) : null
      }
      turns={turns}
      loading={anyLoading}
      scrollRef={scrollRef}
      onRetryTurn={retryTurn}
      hasMore={isTopicRoute ? hasMore : false}
      isLoadingMore={isLoadingMore}
      onLoadMore={isTopicRoute ? loadMoreEntries : undefined}
      registerTurnPromptRef={registerTurnPromptRef}
    />
  );
}
