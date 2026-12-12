import React, { useEffect, useState } from 'react';
import { ArrowDown, History } from 'lucide-react';
import { useApp } from '../context/AppContext';
import type { ChatTurn } from '../types/models';
import { AiAssistantIcon } from './AiAssistantIcon';
import {
  ChatBubble,
  ChatEmpty,
  ChatTurnView,
  ChatTypingIndicator,
} from './ChatWidgets';

export function ChatPage({
  prompt,
  topErrorView,
  turns,
  loading,
  scrollRef,
  onRetryTurn,
  hasMore = false,
  isLoadingMore = false,
  onLoadMore,
  registerTurnPromptRef,
}: {
  prompt: string;
  topErrorView?: React.ReactNode;
  turns: ChatTurn[];
  loading: boolean;
  scrollRef: React.RefObject<HTMLDivElement | null>;
  onRetryTurn: (turn: ChatTurn) => void;
  hasMore?: boolean;
  isLoadingMore?: boolean;
  onLoadMore?: () => void;
  registerTurnPromptRef?: (turnId: string, el: HTMLDivElement | null) => void;
}) {
  const { t } = useApp();
  const [showJumpToLatest, setShowJumpToLatest] = useState(false);

  useEffect(() => {
    const el = scrollRef.current;
    if (!el) return;
    const handleScroll = () => {
      const distanceFromBottom = el.scrollHeight - el.clientHeight - el.scrollTop;
      setShowJumpToLatest(distanceFromBottom > 300);
    };
    handleScroll();
    el.addEventListener('scroll', handleScroll, { passive: true });
    return () => el.removeEventListener('scroll', handleScroll);
  }, [scrollRef, turns.length]);

  const scrollToBottom = () => {
    const el = scrollRef.current;
    if (!el) return;
    el.scrollTo({ top: el.scrollHeight, behavior: 'smooth' });
  };

  return (
    <div className="mx-auto flex h-full w-full max-w-[900px] flex-col">
      {/* Conversation Header */}
      <div className="flex items-start gap-3 border-b border-[var(--color-line)]/70 px-4 py-3.5 sm:px-6">
        <div className="mt-0.5 flex h-9 w-9 shrink-0 items-center justify-center rounded-xl border border-[var(--color-accent)]/25 bg-[var(--color-accent-soft)] text-[var(--color-accent)]">
          <AiAssistantIcon className="h-5 w-5" />
        </div>
        <div className="min-w-0 flex-1">
          <h1 className="text-[15px] sm:text-base font-bold leading-snug text-[var(--color-ink)]">
            Release Today
          </h1>
          {prompt && (
            <p className="mt-0.5 text-sm font-medium leading-[1.45] text-[var(--color-muted)] break-words [overflow-wrap:anywhere] whitespace-normal">
              {prompt}
            </p>
          )}
        </div>
      </div>

      {topErrorView && <div className="px-4 pt-3 sm:px-6">{topErrorView}</div>}

      {/* Scrollable conversation */}
      <div className="relative min-h-0 flex-1">
        <div
          ref={scrollRef}
          className="h-full overflow-y-auto px-3 pt-4 pb-16 sm:px-6"
        >
          {hasMore && onLoadMore && (
            <div className="mb-4 flex justify-center">
              <button
                type="button"
                disabled={isLoadingMore}
                onClick={onLoadMore}
                className="inline-flex items-center gap-2 rounded-xl border border-[var(--color-line)] bg-[var(--color-card)] px-3.5 py-2 text-[13px] font-medium text-[var(--color-badge)] hover:bg-[var(--color-field)] disabled:opacity-60 cursor-pointer transition-colors"
              >
                {isLoadingMore ? (
                  <span className="h-3.5 w-3.5 animate-spin rounded-full border-2 border-[var(--color-badge)] border-t-transparent" />
                ) : (
                  <History className="h-4 w-4" />
                )}
                <span>
                  {isLoadingMore
                    ? t('loading_older_entries')
                    : t('load_older_entries')}
                </span>
              </button>
            </div>
          )}

          {turns.length > 0 ? (
            turns.map((turn) => (
              <ChatTurnView
                key={turn.id}
                turn={turn}
                onRetry={onRetryTurn}
                promptRef={
                  registerTurnPromptRef
                    ? (el) => registerTurnPromptRef(turn.id, el)
                    : undefined
                }
              />
            ))
          ) : loading ? (
            <div className="flex flex-col">
              <div className="animate-chat-appear">
                <ChatBubble role="user">
                  <div className="px-4 py-3 text-[15px] font-medium leading-[1.45] text-[var(--color-ink)] break-words [overflow-wrap:anywhere] whitespace-pre-wrap">
                    {prompt}
                  </div>
                </ChatBubble>
              </div>
              <div className="mt-3.5 px-1 py-1">
                <ChatTypingIndicator />
              </div>
            </div>
          ) : (
            <ChatEmpty message={t('no_results_found')} query={prompt} />
          )}
        </div>

        {/* Jump-to-latest FAB */}
        <button
          type="button"
          title={t('scroll_to_latest')}
          aria-label={t('scroll_to_latest')}
          onClick={scrollToBottom}
          className={`absolute right-4 sm:right-6 bottom-4 flex h-10 w-10 items-center justify-center rounded-full border border-[var(--color-line)] bg-[var(--color-card)] text-[var(--color-ink)] shadow-md transition-all duration-150 cursor-pointer hover:border-[var(--color-accent)]/50 ${
            showJumpToLatest
              ? 'scale-100 opacity-100 pointer-events-auto'
              : 'scale-75 opacity-0 pointer-events-none'
          }`}
        >
          <ArrowDown className="h-[18px] w-[18px]" />
        </button>
      </div>
    </div>
  );
}
