import { ArrowUpRight, ExternalLink } from 'lucide-react';
import { Link, useNavigate } from 'react-router-dom';
import { useApp } from '../context/AppContext';
import { canServeAdsOnScreen, filterEnglishArticles } from '../utils/adPolicyUtils';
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

const COVERAGE_DESKS = [
  {
    title: 'Cambodia & ASEAN Economy',
    query: 'Cambodia economy & business',
    summary:
      'Daily reporting on banking, regional trade corridors, manufacturing, infrastructure investment, and market policy across Phnom Penh and ASEAN.',
  },
  {
    title: 'Technology & Digital Policy',
    query: 'Latest AI & technology news',
    summary:
      'Coverage of artificial intelligence systems, cloud infrastructure, cybersecurity, fintech adoption, and software engineering across regional newsrooms.',
  },
  {
    title: 'Regional Diplomacy & Governance',
    query: 'Global headlines today',
    summary:
      'Verified dispatches tracking bilateral agreements, cross-border cooperation, public administration updates, and international summits.',
  },
  {
    title: 'Source Attribution Standard',
    query: 'Climate & clean energy',
    summary:
      'Every headline indexed on Release Today displays its originating publisher, publication timestamp, and a direct link to the primary newsroom report.',
  },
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
    t,
  } = useApp();
  const nextArticleKey = createArticleKeyFactory('home-art');

  const visibleArticles =
    language === 'en' ? filterEnglishArticles(homeArticles) : homeArticles;

  const activePartnersWithNotes = partners.filter(
    (partner) =>
      partner.isActive !== false &&
      Boolean(partner.name?.trim()) &&
      Boolean(partner.description?.trim()),
  );

  const editorialTexts = [
    t('editorial_brief_title'),
    t('editorial_brief_subtitle'),
    t('find_latest_news'),
    t('ai_news_subtitle'),
    ...COVERAGE_DESKS.map((desk) => `${desk.title} ${desk.summary}`),
    ...activePartnersWithNotes.map(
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

          {activePartnersWithNotes.length > 0 && (
            <div className="mt-4 grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-3">
              {activePartnersWithNotes.slice(0, 6).map((partner, idx) => {
                const domain = formatPartnerDomain(partner.url);
                return (
                  <article
                    key={`partner-card-${partner.id ?? partner.name ?? idx}`}
                    className="flex flex-col justify-between rounded-xl border border-[var(--color-line)] bg-[var(--color-card)] p-4"
                  >
                    <div>
                      <div className="flex items-center justify-between gap-2">
                        <h3 className="text-sm font-semibold text-[var(--color-ink)] truncate">
                          {partner.name}
                        </h3>
                        {partner.url && (
                          <a
                            href={partner.url}
                            target="_blank"
                            rel="noopener noreferrer"
                            aria-label={partner.name ?? 'Partner website'}
                            className="inline-flex shrink-0 items-center gap-1 text-xs font-medium text-[var(--color-badge)] hover:underline"
                          >
                            <span>{domain || 'Visit'}</span>
                            <ExternalLink className="h-3 w-3" />
                          </a>
                        )}
                      </div>
                      <p className="mt-1.5 text-xs leading-relaxed text-[var(--color-muted)] line-clamp-3">
                        {partner.description}
                      </p>
                    </div>
                  </article>
                );
              })}
            </div>
          )}
        </section>

        {/* Editorial Coverage & Source Verification Section */}
        <section className="mt-6 rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] p-5 sm:p-6">
          <div className="flex flex-col gap-2 sm:flex-row sm:items-end sm:justify-between border-b border-[var(--color-line)]/70 pb-4">
            <div className="max-w-2xl">
              <h2 className="text-base sm:text-lg font-semibold tracking-tight text-[var(--color-ink)]">
                {t('editorial_brief_title')}
              </h2>
              <p className="mt-1 text-xs sm:text-sm leading-relaxed text-[var(--color-muted)]">
                {t('editorial_brief_subtitle')}
              </p>
            </div>
            <div className="flex flex-wrap items-center gap-3 text-xs font-semibold text-[var(--color-badge)] shrink-0">
              <Link to="/more" className="hover:underline">
                {t('more_news')}
              </Link>
              <span aria-hidden="true" className="text-[var(--color-muted)]">
                ·
              </span>
              <Link to="/about" className="hover:underline">
                {t('about_us')}
              </Link>
              <span aria-hidden="true" className="text-[var(--color-muted)]">
                ·
              </span>
              <Link to="/what-we-do" className="hover:underline">
                {t('what_we_do')}
              </Link>
            </div>
          </div>

          <div className="mt-4 grid grid-cols-1 gap-3 sm:grid-cols-2">
            {COVERAGE_DESKS.map((desk) => (
              <div
                key={desk.title}
                className="flex flex-col justify-between rounded-xl border border-[var(--color-line)]/80 bg-[var(--color-surface)] p-4"
              >
                <div>
                  <h3 className="text-sm font-semibold text-[var(--color-ink)]">
                    {desk.title}
                  </h3>
                  <p className="mt-1.5 text-xs leading-relaxed text-[var(--color-muted)]">
                    {desk.summary}
                  </p>
                </div>
                <div className="mt-3">
                  <button
                    type="button"
                    onClick={() => submitSearch(desk.query)}
                    className="inline-flex items-center gap-1 text-xs font-semibold text-[var(--color-badge)] hover:underline cursor-pointer"
                  >
                    <span>Explore {desk.title}</span>
                    <ArrowUpRight className="h-3.5 w-3.5" />
                  </button>
                </div>
              </div>
            ))}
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
      </div>
    </div>
  );
}
