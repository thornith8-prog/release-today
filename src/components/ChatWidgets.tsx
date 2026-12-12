import React, { Fragment, useEffect, useState } from 'react';
import {
  AlertCircle,
  MessageSquare,
  RefreshCw,
} from 'lucide-react';
import { useApp } from '../context/AppContext';
import type { ArticleData, ChatTurn } from '../types/models';
import { AiAssistantIcon } from './AiAssistantIcon';
import { InFeedAdUnit } from './InFeedAdUnit';
import { ResultTile } from './ResultTile';

function formatTurnTime(iso: string): string {
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return '';
  let hours = d.getHours();
  const minutes = String(d.getMinutes()).padStart(2, '0');
  const ampm = hours >= 12 ? 'PM' : 'AM';
  hours = hours % 12;
  if (hours === 0) hours = 12;
  return `${String(hours).padStart(2, '0')}:${minutes} ${ampm}`;
}

export function ChatBubble({
  role,
  children,
}: {
  role: 'user' | 'assistant';
  children: React.ReactNode;
}) {
  const isUser = role === 'user';
  return (
    <div className={`flex w-full ${isUser ? 'justify-end' : 'justify-start'}`}>
      <div
        className={
          isUser
            ? 'max-w-[90%] sm:max-w-[78%] my-0.5 rounded-2xl rounded-br-sm bg-[var(--color-accent-soft)]/70 border border-[var(--color-accent)]/20'
            : 'w-full my-0.5 rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] shadow-[0_2px_10px_rgba(15,23,42,0.04)] dark:shadow-[0_4px_16px_rgba(0,0,0,0.3)]'
        }
      >
        {children}
      </div>
    </div>
  );
}

function ChatAssistantHeader({
  count,
  onRetry,
}: {
  count: number;
  onRetry?: () => void;
}) {
  const { t } = useApp();
  return (
    <div className="flex items-center gap-2.5 border-b border-[var(--color-line)]/70 px-3.5 py-2.5 sm:px-4">
      <div className="flex h-6 w-6 shrink-0 items-center justify-center rounded-lg bg-[var(--color-accent-soft)] text-[var(--color-accent)]">
        <AiAssistantIcon className="h-4 w-4" />
      </div>
      <div className="flex min-w-0 flex-1 flex-wrap items-center gap-x-2 gap-y-0.5">
        <span className="text-[13px] font-bold text-[var(--color-ink)]">
          Release Today
        </span>
        {count > 0 && (
          <>
            <span aria-hidden="true" className="text-xs text-[var(--color-muted)]">
              ·
            </span>
            <span className="text-xs font-medium text-[var(--color-muted)] tabular-nums">
              {t('results_count', { count })}
            </span>
          </>
        )}
      </div>
      {onRetry && (
        <button
          type="button"
          onClick={onRetry}
          title={t('retry')}
          aria-label={t('retry')}
          className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full text-[var(--color-muted)] transition-colors hover:bg-[var(--color-field)] hover:text-[var(--color-ink)] cursor-pointer focus-visible:outline-2 focus-visible:outline-[var(--color-accent)]"
        >
          <RefreshCw className="h-4 w-4" />
        </button>
      )}
    </div>
  );
}

const SEARCH_STATUS_KEYS = [
  'searching_news',
  'searching_web',
  'searching_headlines',
  'searching_sources',
  'searching_gathering',
  'searching_preparing',
] as const;

export function ChatTypingIndicator() {
  const { t } = useApp();
  const [stepIndex, setStepIndex] = useState(0);

  useEffect(() => {
    const timer = window.setInterval(() => {
      setStepIndex((prev) => (prev + 1) % SEARCH_STATUS_KEYS.length);
    }, 1800);
    return () => window.clearInterval(timer);
  }, []);

  const phrase = t(SEARCH_STATUS_KEYS[stepIndex]);

  return (
    <div
      role="status"
      aria-live="polite"
      className="inline-flex items-center gap-2.5 py-1.5"
    >
      <div className="flex items-center gap-1" aria-hidden="true">
        <span className="typing-dot-1 h-[7px] w-[7px] rounded-full bg-[var(--color-accent)]" />
        <span className="typing-dot-2 h-[7px] w-[7px] rounded-full bg-[var(--color-accent)]" />
        <span className="typing-dot-3 h-[7px] w-[7px] rounded-full bg-[var(--color-accent)]" />
      </div>
      <span key={stepIndex} className="ai-phrase-enter inline-block">
        <span className="ai-text-shimmer text-[14px] font-medium tracking-tight">
          {phrase}
        </span>
      </span>
    </div>
  );
}

export function ChatErrorBanner({
  message,
  onRetry,
}: {
  message: string;
  onRetry: () => void;
}) {
  const { t } = useApp();
  return (
    <div
      className="my-1 rounded-xl border p-3.5"
      style={{
        backgroundColor: 'color-mix(in srgb, var(--color-danger) 8%, transparent)',
        borderColor: 'color-mix(in srgb, var(--color-danger) 35%, transparent)',
      }}
    >
      <div className="flex items-start gap-2">
        <AlertCircle className="mt-0.5 h-[18px] w-[18px] shrink-0 text-[var(--color-danger)]" />
        <p className="flex-1 text-[13px] leading-[1.4] text-[var(--color-danger)] break-words">
          {message}
        </p>
      </div>
      <div className="mt-2 flex justify-end">
        <button
          type="button"
          onClick={onRetry}
          className="rounded-lg px-3 py-1.5 text-sm font-medium text-[var(--color-danger)] hover:bg-[var(--color-danger)]/10 cursor-pointer"
        >
          {t('retry')}
        </button>
      </div>
    </div>
  );
}

export function ChatEmpty({ message }: { message: string }) {
  return (
    <div className="my-2 inline-flex max-w-full flex-col items-start rounded-2xl border border-[var(--color-line)] bg-[var(--color-field)] p-[18px]">
      <MessageSquare className="h-7 w-7 text-[var(--color-muted)]" />
      <p className="mt-2.5 text-sm text-[var(--color-muted)] break-words">{message}</p>
    </div>
  );
}

function ChatResultItems({
  items,
  searchQuery,
}: {
  items: ArticleData[];
  searchQuery?: string;
}) {
  return (
    <div className="flex flex-col divide-y divide-[var(--color-line)]/60 px-1 sm:px-2">
      {items.map((item, idx) => {
        const itemKey =
          item.url && item.url.length > 0
            ? `${item.url}-${idx}`
            : `${item.title ?? ''}-${idx}`;
        return (
          <Fragment key={itemKey}>
            <div
              className="animate-chat-appear py-1"
              style={{ animationDelay: `${Math.min(idx * 30, 210)}ms` }}
            >
              <ResultTile
                article={item}
                streamText
                streamDelayMs={120 * Math.min(idx, 8)}
                priority={idx < 4}
                searchQuery={searchQuery}
              />
            </div>
            {(idx + 1) % 3 === 0 && (
              <InFeedAdUnit
                key={`result-ad-${idx + 1}`}
                occurrenceIndex={Math.floor(idx / 3)}
              />
            )}
          </Fragment>
        );
      })}
      {items.length > 0 && items.length < 3 && (
        <InFeedAdUnit key="result-ad-short" occurrenceIndex={0} />
      )}
    </div>
  );
}

export function ChatTurnView({
  turn,
  onRetry,
  promptRef,
}: {
  turn: ChatTurn;
  onRetry: (turn: ChatTurn) => void;
  promptRef?: (el: HTMLDivElement | null) => void;
}) {
  const { t } = useApp();
  const timeText = formatTurnTime(turn.timestamp);

  return (
    <div className="animate-chat-appear flex flex-col">
      <div ref={promptRef}>
        <ChatBubble role="user">
          <div className="px-4 py-3 text-right">
            <p className="text-left text-[15px] font-medium leading-[1.45] text-[var(--color-ink)] break-words [overflow-wrap:anywhere] whitespace-pre-wrap">
              {turn.prompt}
            </p>
            {timeText && (
              <p className="mt-1 text-[11px] text-[var(--color-muted)] tabular-nums">
                {timeText}
              </p>
            )}
          </div>
        </ChatBubble>
      </div>

      <div className="mt-3.5">
        {turn.isLoading && turn.articles.length === 0 ? (
          <div className="px-1 py-1">
            <ChatTypingIndicator />
          </div>
        ) : turn.error && turn.articles.length === 0 ? (
          <ChatErrorBanner message={turn.error} onRetry={() => onRetry(turn)} />
        ) : turn.articles.length === 0 ? (
          <ChatEmpty message={t('no_results_found')} />
        ) : (
          <ChatBubble role="assistant">
            <ChatAssistantHeader
              count={turn.articles.length}
              onRetry={() => onRetry(turn)}
            />
            <div className="py-1">
              <ChatResultItems items={turn.articles} searchQuery={turn.prompt} />
            </div>
          </ChatBubble>
        )}
      </div>

      <div className="h-6" />
    </div>
  );
}
