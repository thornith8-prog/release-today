import { memo } from 'react';
import { trackOutboundArticle } from '../core/analytics';
import { NewsRepository } from '../services/repositories';
import type { ArticleData } from '../types/models';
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
  const handleOpen = () => {
    const raw = article.url?.trim();
    if (!raw) return;
    try {
      const parsed = new URL(raw);
      if (parsed.protocol === 'http:' || parsed.protocol === 'https:') {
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
      className="group relative h-full w-full shrink-0 overflow-hidden rounded-[10px] border border-[var(--color-line)] bg-[#0A0E28] text-left cursor-pointer focus-visible:outline-2 focus-visible:outline-[var(--color-accent)]"
    >
      {/* Background image */}
      {article.imageUrl && (
        <ArticleImage
          src={article.imageUrl}
          alt={article.title ?? 'News article'}
          priority={priority}
          width={290}
          height={204}
          className="absolute inset-0 h-full w-full object-cover transition-transform duration-300 group-hover:scale-[1.03]"
        />
      )}

      {/* Bottom gradient scrim */}
      <div
        className="pointer-events-none absolute inset-0"
        style={{
          background:
            'linear-gradient(to top, rgba(10, 14, 40, 0.85) 0%, rgba(10, 14, 40, 0) 55%)',
        }}
      />

      {/* Top-left share button */}
      <div className="absolute top-1 left-1 z-20">
        <ArticleShareButton article={article} />
      </div>

      {/* Top-right date badge */}
      {formattedDate && (
        <div className="absolute top-[5px] right-2 z-10 rounded-[6px] bg-black/45 px-1.5 py-0.5 text-[12px] sm:text-[14px] font-bold leading-tight text-white">
          {formattedDate}
        </div>
      )}

      {/* Bottom-left title container */}
      <div className="absolute bottom-2.5 left-2.5 right-11 sm:right-14 z-10 rounded-md bg-black/35 px-2 py-1.5 backdrop-blur-[3px]">
        <p className="line-clamp-3 text-[13.5px] sm:text-[15px] font-medium leading-[1.3] text-white break-words">
          {article.title ?? ''}
        </p>
      </div>

      {/* Bottom-right source logo */}
      <div className="absolute right-2 bottom-2 z-10 flex h-8 w-8 sm:h-9 sm:w-9 items-center justify-center overflow-hidden rounded-full bg-[var(--color-accent)]">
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
