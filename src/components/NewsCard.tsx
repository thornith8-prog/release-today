import { memo } from 'react';
import { useApp } from '../context/AppContext';
import { trackOutboundArticle } from '../core/analytics';
import { NewsRepository } from '../services/repositories';
import type { ArticleData } from '../types/models';
import { ArticleBookmarkButton } from './ArticleBookmarkButton';
import { ArticleImage } from './ArticleImage';
import { ArticleShareButton } from './ArticleShareButton';

const MONTHS = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
] as const;

function formatCardDate(dateStr?: string): string {
  if (!dateStr) return '';
  const parsed = new Date(dateStr);
  if (Number.isNaN(parsed.getTime())) return '';
  const day = String(parsed.getDate()).padStart(2, '0');
  const month = MONTHS[parsed.getMonth()];
  const year = parsed.getFullYear();
  return `${day}/${month}/${year}`;
}

export const NewsCard = memo(function NewsCard({
  article,
  priority = false,
}: {
  article: ArticleData;
  priority?: boolean;
}) {
  const { recordArticleRead } = useApp();

  const handleOpen = () => {
    const raw = article.url?.trim();
    if (!raw) return;
    try {
      const parsed = new URL(raw);
      if (parsed.protocol === 'http:' || parsed.protocol === 'https:') {
        recordArticleRead(article);
        trackOutboundArticle(article.id, article.source, parsed.toString());
        void NewsRepository.trackClick(article.id);
        window.open(parsed.toString(), '_blank', 'noopener,noreferrer');
      }
    } catch {
      // Ignore invalid URL
    }
  };

  const formattedDate = formatCardDate(article.publishedAt);

  return (
    <div
      role="button"
      tabIndex={0}
      onClick={handleOpen}
      onKeyDown={(e) => {
        if (e.key === 'Enter' || e.key === ' ') {
          e.preventDefault();
          handleOpen();
        }
      }}
      className="group relative h-full w-full shrink-0 overflow-hidden rounded-[14px] border border-[var(--color-line)] bg-[#070B16] text-left shadow-xs transition-[border-color,transform] duration-200 hover:border-[var(--color-accent)]/60 cursor-pointer focus-visible:outline-2 focus-visible:outline-[var(--color-accent)]"
    >
      {/* Background image */}
      {article.imageUrl && (
        <ArticleImage
          src={article.imageUrl}
          alt={article.title ?? 'News article'}
          priority={priority}
          width={290}
          height={204}
          className="absolute inset-0 h-full w-full object-cover transition-transform duration-300 group-hover:scale-[1.04]"
        />
      )}

      {/* Measured contrast scrim */}
      <div
        className="pointer-events-none absolute inset-0"
        style={{
          background:
            'linear-gradient(to top, rgba(7, 11, 22, 0.92) 0%, rgba(7, 11, 22, 0.45) 45%, rgba(7, 11, 22, 0.08) 100%)',
        }}
      />

      {/* Top-left share & bookmark actions */}
      <div className="absolute top-1.5 left-1.5 z-20 flex items-center gap-1.5">
        <ArticleShareButton article={article} />
        <ArticleBookmarkButton article={article} />
      </div>

      {/* Top-right date overlay */}
      {formattedDate && (
        <div className="absolute top-2 right-2 z-10 rounded-md bg-black/50 px-2 py-0.5 text-[11px] sm:text-xs font-semibold tabular-nums leading-tight text-white/95 backdrop-blur-sm">
          {formattedDate}
        </div>
      )}

      {/* Bottom-left title container */}
      <div className="absolute bottom-2.5 left-2.5 right-12 sm:right-14 z-10">
        {article.source && (
          <p className="mb-0.5 truncate text-[11px] font-semibold tracking-wide text-[#FDE68A]">
            {article.source}
          </p>
        )}
        <p className="line-clamp-2 sm:line-clamp-3 text-[13.5px] sm:text-[14.5px] font-semibold leading-[1.3] text-white break-words drop-shadow-xs">
          {article.title ?? ''}
        </p>
      </div>

      {/* Bottom-right source logo */}
      <div className="absolute right-2.5 bottom-2.5 z-10 flex h-8 w-8 sm:h-9 sm:w-9 items-center justify-center overflow-hidden rounded-full border border-white/25 bg-white/95 dark:bg-[#101623]/95 shadow-sm">
        {article.logoUrl ? (
          <ArticleImage
            src={article.logoUrl}
            alt={article.source ?? 'Source'}
            priority={priority}
            width={36}
            height={36}
            showShimmer={false}
            className="h-full w-full object-cover"
          />
        ) : (
          <img
            src="/assets/icons/ic_news.png"
            alt="News"
            width={36}
            height={36}
            decoding="async"
            className="h-full w-full object-cover"
          />
        )}
      </div>
    </div>
  );
});
