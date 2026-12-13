import { Fragment } from 'react';
import { ArrowUpRight } from 'lucide-react';
import { useNavigate } from 'react-router-dom';
import { useApp } from '../context/AppContext';
import { createArticleKeyFactory } from '../utils/articleFeedUtils';
import { BrandLogo } from '../components/BrandLogo';
import { AdPlacementArea } from '../components/DisplayAdSlot';
import { NewsCard } from '../components/NewsCard';
import { PartnerCircle } from '../components/PartnerCircle';
import {
  ErrorView,
  ShimmerCarousel,
  ShimmerPartnerRow,
} from '../components/StatusViews';

const STARTER_KEYS = [
  'starter_prompt_1',
  'starter_prompt_2',
  'starter_prompt_3',
  'starter_prompt_4',
] as const;

export function HomePage() {
  const navigate = useNavigate();
  const {
    homeArticles,
    homeLoading,
    homeError,
    loadHomeArticles,
    partners,
    partnersLoading,
    partnersError,
    loadPartners,
    submitSearch,
    t,
  } = useApp();
  const nextArticleKey = createArticleKeyFactory('home-art');

  return (
    <div className="h-full overflow-y-auto">
      <div className="mx-auto flex min-h-full w-full max-w-[1120px] flex-col px-3 sm:px-6 lg:px-10">
        <AdPlacementArea placement="header" className="pt-3" />

        {/* Latest News Section */}
        <section className="pt-4 sm:pt-5">
          <div className="flex items-center justify-between gap-3">
            <h2 className="min-w-0 text-lg sm:text-[22px] font-semibold tracking-tight text-[var(--color-ink)] break-words">
              {t('the_latest_news')}
            </h2>
            <button
              type="button"
              onClick={() => navigate('/more')}
              className="shrink-0 rounded-lg px-2.5 py-1.5 text-sm font-semibold text-[var(--color-badge)] hover:bg-[var(--color-accent-soft)]/70 transition-colors cursor-pointer"
            >
              {t('more')}
            </button>
          </div>

          <div className="mt-3 sm:mt-4">
            {homeLoading && homeArticles.length === 0 ? (
              <ShimmerCarousel />
            ) : homeError && homeArticles.length === 0 ? (
              <ErrorView message={homeError} onRetry={loadHomeArticles} />
            ) : homeArticles.length === 0 ? (
              <ErrorView
                message={t('no_articles_available')}
                onRetry={loadHomeArticles}
              />
            ) : (
              <div
                data-testid="home-latest-news-carousel"
                className="flex h-[176px] sm:h-[208px] gap-3.5 overflow-x-auto pb-4 snap-x snap-mandatory"
              >
                {homeArticles.map((article, idx) => {
                  const itemKey = nextArticleKey(article, idx);
                  return (
                    <Fragment key={itemKey}>
                      <div
                        data-testid="home-latest-news-item"
                        className="h-full w-[220px] sm:w-[260px] lg:w-[290px] shrink-0 snap-start"
                      >
                        <NewsCard article={article} priority={idx < 4} />
                      </div>
                      {(idx + 1) % 2 === 0 && (
                        <AdPlacementArea
                          key={`home-latest-ad-${idx + 1}`}
                          placement="sidebar"
                          occurrenceIndex={Math.floor(idx / 2)}
                          fullWidth={false}
                          className="contents"
                          slotClassName="flex h-full w-[220px] sm:w-[260px] lg:w-[290px] shrink-0 snap-start flex-col justify-center rounded-[14px] border border-[var(--color-line)] bg-[var(--color-card)] p-2"
                        />
                      )}
                    </Fragment>
                  );
                })}
              </div>
            )}
          </div>

          <div className="my-4 h-px bg-[var(--color-line)]/80" />

          <h2 className="text-lg sm:text-[22px] font-semibold tracking-tight text-[var(--color-ink)] break-words">
            {t('truth_by_partner')}
          </h2>

          <div className="mt-3">
            {partnersLoading ? (
              <ShimmerPartnerRow />
            ) : partnersError ? (
              <ErrorView message={partnersError} onRetry={loadPartners} />
            ) : partners.length === 0 ? null : (
              <div className="flex h-[74px] items-center gap-3 overflow-x-auto px-0.5">
                {partners.map((partner, idx) => (
                  <PartnerCircle
                    key={`${partner.id ?? partner.url ?? 'partner'}-${idx}`}
                    partner={partner}
                  />
                ))}
              </div>
            )}
          </div>
        </section>

        <AdPlacementArea placement="feed" maxSlots={1} className="pt-4" />

        {/* Centered Editorial Prompt Starter Section (previous layout with Cobalt Neural styling) */}
        <section className="mt-auto flex flex-col items-center justify-center py-6 sm:py-8 text-center">
          <div className="mb-3 flex h-11 w-11 items-center justify-center rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] shadow-[0_4px_14px_-4px_rgba(79,70,229,0.16)]">
            <BrandLogo className="h-7 w-7" />
          </div>

          <h1 className="text-balance text-[22px] sm:text-[28px] font-bold tracking-tight text-[var(--color-ink)]">
            {t('find_latest_news')}
          </h1>
          <p className="mt-1.5 max-w-lg text-xs sm:text-sm leading-relaxed text-[var(--color-muted)]">
            {t('ai_news_subtitle')}
          </p>

          <div className="mt-5 grid w-full max-w-[720px] grid-cols-1 gap-2.5 sm:grid-cols-2">
            {STARTER_KEYS.map((key) => {
              const promptText = t(key);
              return (
                <button
                  key={key}
                  type="button"
                  onClick={() => submitSearch(promptText)}
                  className="group flex items-center justify-between gap-2.5 rounded-xl border border-[var(--color-line)] bg-[var(--color-card)] px-4 py-3 text-left text-[13px] font-medium text-[var(--color-ink)] shadow-[0_2px_10px_-4px_rgba(15,23,42,0.06)] transition-all hover:border-[var(--color-accent)]/60 hover:bg-[var(--color-accent-soft)]/45 cursor-pointer"
                >
                  <span className="min-w-0 flex-1 break-words leading-snug">
                    {promptText}
                  </span>
                  <ArrowUpRight className="h-4 w-4 shrink-0 text-[var(--color-muted)] transition-transform group-hover:translate-x-0.5 group-hover:-translate-y-0.5 group-hover:text-[var(--color-accent)]" />
                </button>
              );
            })}
          </div>
        </section>

        <AdPlacementArea placement="footer" className="pb-4" />
      </div>
    </div>
  );
}
