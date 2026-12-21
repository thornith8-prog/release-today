import { memo, useEffect, useState } from 'react';
import { useApp } from '../context/AppContext';
import { trackOutboundArticle } from '../core/analytics';
import { NewsRepository } from '../services/repositories';
import type { ArticleData } from '../types/models';
import { ArticleBookmarkButton } from './ArticleBookmarkButton';
import { ArticleImage } from './ArticleImage';
import { ArticleShareButton } from './ArticleShareButton';

const streamedHistory = new Set<string>();
const MONTHS = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
] as const;

function formatArticleDate(dateStr?: string): string {
  if (!dateStr) return '';
  const parsed = new Date(dateStr);
  if (Number.isNaN(parsed.getTime())) return dateStr;
  const day = String(parsed.getDate()).padStart(2, '0');
  return `${day}/${MONTHS[parsed.getMonth()]}/${parsed.getFullYear()}`;
}

function StreamingText({
  text,
  streamKey,
  speedMs = 0,
  charChunk = 2,
  startDelayMs = 0,
  className = '',
}: {
  text: string;
  streamKey: string;
  speedMs?: number;
  charChunk?: number;
  startDelayMs?: number;
  className?: string;
}) {
  const prefersReducedMotion =
    typeof window !== 'undefined' &&
    window.matchMedia?.('(prefers-reduced-motion: reduce)').matches;

  const shouldSkip =
    !text || speedMs <= 0 || prefersReducedMotion || streamedHistory.has(streamKey);

  const [charCount, setCharCount] = useState(() => (shouldSkip ? text.length : 0));
  const [isComplete, setIsComplete] = useState(() => shouldSkip);

  useEffect(() => {
    if (shouldSkip) {
      setCharCount(text.length);
      setIsComplete(true);
      return;
    }

    setCharCount(0);
    setIsComplete(false);

    let intervalId: number | undefined;
    const delayId = window.setTimeout(() => {
      intervalId = window.setInterval(() => {
        setCharCount((prev) => {
          const next = Math.min(prev + charChunk, text.length);
          if (next >= text.length) {
            setIsComplete(true);
            streamedHistory.add(streamKey);
            if (intervalId !== undefined) window.clearInterval(intervalId);
          }
          return next;
        });
      }, speedMs);
    }, startDelayMs);

    return () => {
      window.clearTimeout(delayId);
      if (intervalId !== undefined) window.clearInterval(intervalId);
    };
  }, [charChunk, shouldSkip, speedMs, startDelayMs, streamKey, text]);

  if (isComplete) {
    return <span className={className}>{text}</span>;
  }

  return (
    <span className={className}>
      {text.slice(0, charCount)}
      <span
        className="font-bold"
        style={{ color: 'color-mix(in srgb, var(--color-accent) 70%, transparent)' }}
      >
        {' ▍'}
      </span>
    </span>
  );
}

export const ResultTile = memo(function ResultTile({
  article,
  streamText = false,
  streamDelayMs = 0,
  priority = false,
  searchQuery,
}: {
  article: ArticleData;
  streamText?: boolean;
  streamDelayMs?: number;
  priority?: boolean;
  searchQuery?: string;
}) {
  const { recordArticleRead } = useApp();
  const title = article.title ?? '';
  const imageUrl = article.imageUrl ?? '';
  const summary = article.summary ?? '';
  const source = article.source ?? '';
  const itemKey = article.url && article.url.length > 0 ? article.url : title;
  const dateText = formatArticleDate(article.publishedAt);

  const handleOpen = () => {
    const raw = article.url?.trim();
    if (!raw) return;
    try {
      const uri = new URL(raw);
      if (uri.protocol === 'http:' || uri.protocol === 'https:') {
        recordArticleRead(article);
        trackOutboundArticle(article.id, article.source, uri.toString());
        void NewsRepository.trackClick(
          article.id,
          searchQuery ? { searchQuery } : undefined,
        );
        window.open(uri.toString(), '_blank', 'noopener,noreferrer');
      }
    } catch {
      // Ignore invalid URL
    }
  };

  return (
    <article
      role={article.url ? 'button' : undefined}
      tabIndex={article.url ? 0 : undefined}
      onClick={article.url ? handleOpen : undefined}
      onKeyDown={(e) => {
        if (article.url && (e.key === 'Enter' || e.key === ' ')) {
          e.preventDefault();
          handleOpen();
        }
      }}
      className={`result-tile-item group rounded-xl p-3 sm:p-4 transition-colors duration-150 hover:bg-[var(--color-field)]/65 focus-visible:outline-2 focus-visible:outline-[var(--color-accent)] ${
        article.url ? 'cursor-pointer' : ''
      }`}
    >
      <div className="flex flex-col gap-3 sm:flex-row sm:items-start sm:gap-4">
        {imageUrl && (
          <div className="relative h-44 w-full shrink-0 overflow-hidden rounded-xl border border-[var(--color-line)]/60 bg-[var(--color-field)] sm:h-[94px] sm:w-[152px] md:w-[168px]">
            <ArticleImage
              src={imageUrl}
              alt={title || 'Article'}
              priority={priority}
              width={168}
              height={94}
              className="h-full w-full object-cover transition-transform duration-300 group-hover:scale-[1.03]"
            />
          </div>
        )}

        <div className="min-w-0 flex-1">
          <div className="flex items-start justify-between gap-2.5">
            <h3 className="min-w-0 flex-1 text-[15px] sm:text-base font-semibold leading-[1.45] text-[var(--color-ink)] transition-colors group-hover:text-[var(--color-accent)] break-words [overflow-wrap:anywhere] whitespace-normal">
              <StreamingText
                text={title}
                streamKey={`title_${itemKey}`}
                speedMs={streamText ? 18 : 0}
                charChunk={2}
                startDelayMs={streamText ? streamDelayMs : 0}
              />
            </h3>

            <div className="flex shrink-0 items-center gap-1.5 -mt-0.5">
              <ArticleBookmarkButton article={article} />
              <ArticleShareButton article={article} align="right" />
            </div>
          </div>

          {summary && (
            <p
              className="mt-1.5 text-[13.5px] sm:text-sm leading-[1.55] break-words [overflow-wrap:anywhere] whitespace-normal"
              style={{ color: 'color-mix(in srgb, var(--color-ink) 84%, transparent)' }}
            >
              <StreamingText
                text={summary}
                streamKey={`summary_${itemKey}`}
                speedMs={streamText ? 12 : 0}
                charChunk={3}
                startDelayMs={streamText ? streamDelayMs + 200 : 0}
              />
            </p>
          )}

          {(source || dateText) && (
            <div className="mt-2.5 flex flex-wrap items-center gap-x-2 gap-y-1 text-xs text-[var(--color-muted)]">
              {source && (
                <span className="font-semibold text-[var(--color-badge)] break-words">
                  {source}
                </span>
              )}
              {source && dateText && <span aria-hidden="true">·</span>}
              {dateText && <span className="tabular-nums">{dateText}</span>}
            </div>
          )}
        </div>
      </div>
    </article>
  );
});
