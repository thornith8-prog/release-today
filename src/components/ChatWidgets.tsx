import React, { useEffect, useState } from 'react';
import {
  AlertCircle,
  ArrowUpRight,
  Newspaper,
  RefreshCw,
  SearchX,
} from 'lucide-react';
import { useNavigate } from 'react-router-dom';
import { useApp } from '../context/AppContext';
import type { ArticleData, ChatTurn } from '../types/models';
import { AiAssistantIcon } from './AiAssistantIcon';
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
  trailingAction,
}: {
  role: 'user' | 'assistant';
  children: React.ReactNode;
  trailingAction?: React.ReactNode;
}) {
  const isUser = role === 'user';
  return (
    <div
      className={`flex w-full ${
        isUser ? 'items-center justify-end gap-2' : 'justify-start'
      }`}
    >
      <div
        className={
          isUser
            ? `${
                trailingAction
                  ? 'max-w-[calc(90%-44px)] sm:max-w-[calc(78%-44px)]'
                  : 'max-w-[90%] sm:max-w-[78%]'
              } my-0.5 rounded-2xl rounded-br-sm bg-[var(--color-accent-soft)]/70 border border-[var(--color-accent)]/20`
            : 'w-full my-0.5 rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] shadow-[0_2px_10px_rgba(15,23,42,0.04)] dark:shadow-[0_4px_16px_rgba(0,0,0,0.3)]'
        }
      >
        {children}
      </div>
      {isUser && trailingAction}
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

const SUGGESTION_KEYS = [
  'starter_prompt_1',
  'starter_prompt_2',
  'starter_prompt_3',
  'starter_prompt_4',
] as const;

export function ChatEmpty({
  message,
  query,
  onRetry,
}: {
  message?: string;
  query?: string;
  onRetry?: () => void;
}) {
  const navigate = useNavigate();
  const { submitSearch, t } = useApp();
  const cleanQuery = query?.trim() ?? '';
  const heading = cleanQuery
    ? t('no_results_title_query', { query: cleanQuery })
    : t('no_results_title');
  const description = message?.trim() || t('no_results_found');

  return (
    <div className="my-2 w-full rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] p-5 sm:p-6 shadow-[0_2px_12px_rgba(15,23,42,0.05)] dark:shadow-[0_4px_18px_rgba(0,0,0,0.3)]">
      <div className="flex items-start gap-3.5">
        <div className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl border border-[var(--color-accent)]/25 bg-[var(--color-accent-soft)] text-[var(--color-accent)]">
          <SearchX className="h-5 w-5" />
        </div>
        <div className="min-w-0 flex-1">
          <h2 className="text-base sm:text-[17px] font-bold leading-snug text-[var(--color-ink)] break-words">
            {heading}
          </h2>
          <p className="mt-1.5 text-sm leading-relaxed text-[var(--color-muted)] break-words">
            {description}
          </p>
        </div>
      </div>

      <div className="mt-5 border-t border-[var(--color-line)]/70 pt-4">
        <p className="text-xs font-semibold tracking-wide text-[var(--color-ink)]">
          {t('no_results_tips_heading')}
        </p>
        <ul className="mt-2 space-y-1.5 text-[13px] leading-relaxed text-[var(--color-muted)]">
          <li>· {t('no_results_tip_1')}</li>
          <li>· {t('no_results_tip_2')}</li>
          <li>· {t('no_results_tip_3')}</li>
        </ul>
      </div>

      <div className="mt-5 border-t border-[var(--color-line)]/70 pt-4">
        <p className="text-xs font-semibold tracking-wide text-[var(--color-ink)]">
          {t('no_results_try_suggested')}
        </p>
        <div className="mt-2.5 grid grid-cols-1 gap-2 sm:grid-cols-2">
          {SUGGESTION_KEYS.map((key) => {
            const suggestion = t(key);
            return (
              <button
                key={key}
                type="button"
                onClick={() => submitSearch(suggestion)}
                className="group flex min-h-[42px] items-center justify-between gap-2 rounded-xl border border-[var(--color-line)] bg-[var(--color-surface)] px-3.5 py-2.5 text-left text-[13px] font-medium text-[var(--color-ink)] transition-colors hover:border-[var(--color-accent)]/60 hover:bg-[var(--color-accent-soft)]/45 cursor-pointer focus-visible:outline-2 focus-visible:outline-[var(--color-accent)]"
              >
                <span className="min-w-0 flex-1 break-words leading-snug">
                  {suggestion}
                </span>
                <ArrowUpRight className="h-4 w-4 shrink-0 text-[var(--color-muted)] transition-transform group-hover:translate-x-0.5 group-hover:-translate-y-0.5 group-hover:text-[var(--color-accent)]" />
              </button>
            );
          })}
        </div>
      </div>

      <div className="mt-5 flex flex-wrap items-center gap-2.5 border-t border-[var(--color-line)]/70 pt-4">
        {onRetry && (
          <button
            type="button"
            onClick={onRetry}
            className="inline-flex min-h-[40px] items-center gap-2 rounded-xl bg-[var(--color-accent)] px-4 py-2 text-[13px] font-semibold text-white transition-opacity hover:opacity-90 cursor-pointer whitespace-nowrap shrink-0 focus-visible:outline-2 focus-visible:outline-[var(--color-accent)]"
          >
            <RefreshCw className="h-3.5 w-3.5" />
            <span>{t('retry')}</span>
          </button>
        )}
        <button
          type="button"
          onClick={() => navigate('/more')}
          className="inline-flex min-h-[40px] items-center gap-2 rounded-xl border border-[var(--color-line)] bg-[var(--color-surface)] px-4 py-2 text-[13px] font-semibold text-[var(--color-ink)] transition-colors hover:border-[var(--color-accent)]/50 hover:bg-[var(--color-field)] cursor-pointer whitespace-nowrap shrink-0 focus-visible:outline-2 focus-visible:outline-[var(--color-accent)]"
        >
          <Newspaper className="h-3.5 w-3.5 text-[var(--color-accent)]" />
          <span>{t('browse_latest_news')}</span>
        </button>
      </div>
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
          <div
            key={itemKey}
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
        );
      })}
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
  const hasPromptError = Boolean(turn.error) && !turn.isLoading;

  return (
    <div className="animate-chat-appear flex flex-col">
      <div ref={promptRef}>
        <ChatBubble
          role="user"
          trailingAction={
            hasPromptError ? (
              <button
                type="button"
                onClick={() => onRetry(turn)}
                title={t('retry')}
                aria-label={t('retry')}
                data-testid="prompt-retry-button"
                className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full border border-[var(--color-danger)]/35 bg-[var(--color-danger)]/10 text-[var(--color-danger)] transition-colors hover:bg-[var(--color-danger)]/20 cursor-pointer focus-visible:outline-2 focus-visible:outline-[var(--color-accent)]"
              >
                <RefreshCw className="h-4 w-4" />
              </button>
            ) : undefined
          }
        >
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
          <ChatEmpty
            message={t('no_results_found')}
            query={turn.prompt}
            onRetry={() => onRetry(turn)}
          />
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
