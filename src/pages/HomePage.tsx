import { useState } from 'react';
import { ArrowUpRight, ExternalLink } from 'lucide-react';
import { useNavigate } from 'react-router-dom';
import { useApp } from '../context/AppContext';
import type { PartnerItem } from '../types/models';
import { canServeAdsOnScreen, filterEnglishArticles } from '../utils/adPolicyUtils';
import { createArticleKeyFactory } from '../utils/articleFeedUtils';
import { BrandLogo } from '../components/BrandLogo';
import { ChristmasHollyMark } from '../components/ChristmasDecor';
import { AdPlacementArea } from '../components/DisplayAdSlot';
import { NewsCard } from '../components/NewsCard';
import { PartnerCircle, isValidPartnerUrl } from '../components/PartnerCircle';
import { PartnerDetailDialog } from '../components/PartnerDetailDialog';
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

function formatPartnerDomain(rawUrl?: string): string {
  if (!rawUrl) return '';
  try {
    return new URL(rawUrl).hostname.replace(/^www\./i, '');
  } catch {
    return rawUrl;
  }
}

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
    language,
    isOnline,
    adsConfig,
    christmasTheme,
    t,
  } = useApp();
  const [selectedPartner, setSelectedPartner] = useState<PartnerItem | null>(null);
  const nextArticleKey = createArticleKeyFactory('home-art');

  const visibleArticles =
    language === 'en' ? filterEnglishArticles(homeArticles) : homeArticles;

  const activePartners = partners.filter(
    (partner) =>
      partner.isActive !== false &&
      (Boolean(partner.name?.trim()) || Boolean(partner.logoUrl?.trim())),
  );

  const editorialTexts = [
    t('find_latest_news'),
    t('ai_news_subtitle'),
    ...activePartners.map(
      (partner) => `${partner.name ?? ''} ${partner.description ?? ''}`,
    ),
    ...visibleArticles
      .slice(0, 8)
      .map((article) => `${article.title ?? ''} ${article.summary ?? ''}`),
  ];

  const homeAdEligible =
    !homeLoading &&
    canServeAdsOnScreen({
      pathname: '/',
      language,
      isOnline,
      adsEnabled: Boolean(adsConfig?.adsEnabled),
      hasPublisherContent: visibleArticles.length >= 3,
      contentTexts: editorialTexts,
    });

  return (
    <div className="h-full overflow-y-auto">
      <div className="mx-auto flex min-h-full w-full max-w-[1120px] flex-col px-3 sm:px-6 lg:px-10">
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
            {homeLoading && visibleArticles.length === 0 ? (
              <ShimmerCarousel />
            ) : homeError && visibleArticles.length === 0 ? (
              <ErrorView message={homeError} onRetry={loadHomeArticles} />
            ) : visibleArticles.length === 0 ? (
              <ErrorView
                message={t('no_articles_available')}
                onRetry={loadHomeArticles}
              />
            ) : (
              <div
                data-testid="home-latest-news-carousel"
                className="flex h-[176px] sm:h-[208px] gap-3.5 overflow-x-auto pb-4 snap-x snap-mandatory"
              >
                {visibleArticles.map((article, idx) => {
                  const itemKey = nextArticleKey(article, idx);
                  return (
                    <div
                      key={itemKey}
                      data-testid="home-latest-news-item"
                      className="h-full w-[220px] sm:w-[260px] lg:w-[290px] shrink-0 snap-start"
                    >
                      <NewsCard article={article} priority={idx < 4} />
                    </div>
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
            {partnersLoading && activePartners.length === 0 ? (
              <ShimmerPartnerRow />
            ) : partnersError && activePartners.length === 0 ? (
              <ErrorView message={partnersError} onRetry={loadPartners} />
            ) : activePartners.length === 0 ? null : (
              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-3">
                {activePartners.map((partner, idx) => {
                  const hasValidUrl = isValidPartnerUrl(partner.url);
                  const domain = hasValidUrl ? formatPartnerDomain(partner.url) : '';
                  const description = partner.description?.trim();
                  const title = partner.name?.trim() || domain || 'Partner';
                  return (
                    <article
                      key={`partner-card-${partner.id ?? partner.url ?? partner.name ?? idx}`}
                      role="button"
                      tabIndex={0}
                      aria-label={title}
                      onClick={() => setSelectedPartner(partner)}
                      onKeyDown={(e) => {
                        if (e.key === 'Enter' || e.key === ' ') {
                          e.preventDefault();
                          setSelectedPartner(partner);
                        }
                      }}
                      className="flex items-center gap-3.5 rounded-xl border border-[var(--color-line)] bg-[var(--color-card)] p-4 text-left transition-colors hover:border-[var(--color-accent)]/60 hover:bg-[var(--color-accent-soft)]/35 focus-visible:outline-2 focus-visible:outline-[var(--color-accent)] cursor-pointer"
                    >
                      <PartnerCircle partner={partner} size={56} interactive={false} />
                      <div className="min-w-0 flex-1">
                        <div className="flex items-center justify-between gap-2">
                          <h3 className="text-sm font-semibold leading-5 text-[var(--color-ink)] truncate">
                            {title}
                          </h3>
                          {hasValidUrl && (
                            <a
                              href={partner.url!.trim()}
                              target="_blank"
                              rel="noopener noreferrer"
                              onClick={(e) => e.stopPropagation()}
                              aria-label={partner.name ?? 'Partner website'}
                              className="inline-flex shrink-0 items-center gap-1 text-xs font-medium text-[var(--color-badge)] hover:underline"
                            >
                              <span>{domain || 'Visit'}</span>
                              <ExternalLink className="h-3 w-3" />
                            </a>
                          )}
                        </div>
                        {description && (
                          <p
                            title={description}
                            className="mt-1 text-xs leading-4 text-[var(--color-muted)] line-clamp-2"
                          >
                            {description}
                          </p>
                        )}
                      </div>
                    </article>
                  );
                })}
              </div>
            )}
          </div>
        </section>

        <AdPlacementArea
          placement="feed"
          maxSlots={1}
          eligible={homeAdEligible}
          className="pt-5"
        />

        {/* Centered Editorial Prompt Starter Section */}
        <section className="mt-auto flex flex-col items-center justify-center py-6 sm:py-8 text-center">
          <div className="relative mb-3 flex h-12 w-12 items-center justify-center rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] shadow-[0_6px_18px_-4px_color-mix(in_srgb,var(--color-accent)_22%,transparent)]">
            <BrandLogo className="h-7 w-7" />
            {christmasTheme && (
              <ChristmasHollyMark className="pointer-events-none absolute -top-1.5 -right-1.5 h-4 w-4" />
            )}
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
      </div>

      <PartnerDetailDialog
        partner={selectedPartner}
        onClose={() => setSelectedPartner(null)}
      />
    </div>
  );
}
