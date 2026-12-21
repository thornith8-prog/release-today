import { useMemo, useState } from 'react';
import {
  Bookmark,
  BookOpen,
  Clock,
  ExternalLink,
  Newspaper,
  Search,
  Trash2,
  X,
} from 'lucide-react';
import { Link, useNavigate } from 'react-router-dom';
import { useApp } from '../context/AppContext';
import { trackOutboundArticle } from '../core/analytics';
import { NewsRepository } from '../services/repositories';
import type { ArticleData } from '../types/models';
import {
  estimateReadingMinutes,
  formatRelativeTime,
  getArticleStorageKey,
} from '../utils/readingUtils';
import { ArticleBookmarkButton } from '../components/ArticleBookmarkButton';
import { ArticleImage } from '../components/ArticleImage';
import { ArticleShareButton } from '../components/ArticleShareButton';

type LibraryTab = 'saved' | 'history';

export function SavedPage() {
  const navigate = useNavigate();
  const {
    savedArticles,
    readingHistory,
    recordArticleRead,
    removeHistoryItem,
    clearReadingHistory,
    showToast,
    language,
    t,
  } = useApp();

  const [tab, setTab] = useState<LibraryTab>('saved');
  const [filterText, setFilterText] = useState('');
  const [confirmClearOpen, setConfirmClearOpen] = useState(false);

  const normalizedQuery = filterText.trim().toLowerCase();

  const filteredSaved = useMemo(() => {
    if (!normalizedQuery) return savedArticles;
    return savedArticles.filter(({ article }) => {
      const hay = `${article.title ?? ''} ${article.summary ?? ''} ${article.source ?? ''}`.toLowerCase();
      return hay.includes(normalizedQuery);
    });
  }, [savedArticles, normalizedQuery]);

  const filteredHistory = useMemo(() => {
    if (!normalizedQuery) return readingHistory;
    return readingHistory.filter(({ article }) => {
      const hay = `${article.title ?? ''} ${article.summary ?? ''} ${article.source ?? ''}`.toLowerCase();
      return hay.includes(normalizedQuery);
    });
  }, [readingHistory, normalizedQuery]);

  const openArticle = (article: ArticleData, preferInApp = false) => {
    recordArticleRead(article);
    if (preferInApp && article.id !== undefined) {
      navigate(`/article/${encodeURIComponent(String(article.id))}`, {
        state: { article },
      });
      return;
    }
    const raw = article.url?.trim();
    if (raw) {
      try {
        const parsed = new URL(raw);
        if (parsed.protocol === 'http:' || parsed.protocol === 'https:') {
          trackOutboundArticle(article.id, article.source, parsed.toString());
          void NewsRepository.trackClick(article.id);
          window.open(parsed.toString(), '_blank', 'noopener,noreferrer');
          return;
        }
      } catch {
        // Fall through to in-app article detail
      }
    }
    if (article.id !== undefined) {
      navigate(`/article/${encodeURIComponent(String(article.id))}`, {
        state: { article },
      });
    }
  };

  const activeItems =
    tab === 'saved'
      ? filteredSaved.map((entry) => ({
          article: entry.article,
          timestamp: entry.savedAt,
          kind: 'saved' as const,
        }))
      : filteredHistory.map((entry) => ({
          article: entry.article,
          timestamp: entry.readAt,
          kind: 'history' as const,
        }));

  const hasSourceItems = tab === 'saved' ? savedArticles.length > 0 : readingHistory.length > 0;

  return (
    <div className="h-full w-full overflow-y-auto">
      <div className="page-enter mx-auto w-full max-w-[980px] px-4 py-6 pb-16 sm:px-6 lg:px-8">
        {/* Header */}
        <div className="flex flex-col gap-4 border-b border-[var(--color-line)] pb-5 sm:flex-row sm:items-end sm:justify-between">
          <div className="flex items-start gap-3.5">
            <div className="mt-0.5 flex h-10 w-10 shrink-0 items-center justify-center rounded-xl border border-[var(--color-accent)]/25 bg-[var(--color-accent-soft)] text-[var(--color-accent)]">
              <Bookmark className="h-5 w-5" />
            </div>
            <div>
              <h1 className="text-2xl sm:text-[28px] font-bold tracking-tight text-[var(--color-ink)]">
                {t('saved_library')}
              </h1>
              <p className="mt-1 text-sm leading-relaxed text-[var(--color-muted)]">
                {t('saved_library_subtitle')}
              </p>
            </div>
          </div>

          {tab === 'history' && readingHistory.length > 0 && (
            <button
              type="button"
              onClick={() => setConfirmClearOpen(true)}
              className="inline-flex h-9 shrink-0 items-center gap-1.5 self-start sm:self-auto rounded-lg border border-[var(--color-line)] bg-[var(--color-surface)] px-3 text-xs font-semibold text-[var(--color-danger)] hover:bg-[var(--color-danger)]/10 transition-colors cursor-pointer"
            >
              <Trash2 className="h-3.5 w-3.5" />
              <span>{t('clear_history')}</span>
            </button>
          )}
        </div>

        {/* Segmented tabs & search filter */}
        <div className="mt-5 flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
          <div
            role="tablist"
            aria-label={t('saved_library')}
            className="inline-flex w-full sm:w-auto rounded-xl border border-[var(--color-line)] bg-[var(--color-field)] p-1"
          >
            <button
              type="button"
              role="tab"
              aria-selected={tab === 'saved'}
              onClick={() => setTab('saved')}
              className={`flex flex-1 sm:flex-initial items-center justify-center gap-2 rounded-lg px-4 py-2 text-sm font-semibold transition-colors cursor-pointer ${
                tab === 'saved'
                  ? 'bg-[var(--color-card)] text-[var(--color-ink)] shadow-xs'
                  : 'text-[var(--color-muted)] hover:text-[var(--color-ink)]'
              }`}
            >
              <Bookmark className="h-4 w-4" />
              <span>{t('saved_tab')}</span>
              <span className="tabular-nums text-xs text-[var(--color-muted)]">
                {savedArticles.length}
              </span>
            </button>
            <button
              type="button"
              role="tab"
              aria-selected={tab === 'history'}
              onClick={() => setTab('history')}
              className={`flex flex-1 sm:flex-initial items-center justify-center gap-2 rounded-lg px-4 py-2 text-sm font-semibold transition-colors cursor-pointer ${
                tab === 'history'
                  ? 'bg-[var(--color-card)] text-[var(--color-ink)] shadow-xs'
                  : 'text-[var(--color-muted)] hover:text-[var(--color-ink)]'
              }`}
            >
              <Clock className="h-4 w-4" />
              <span>{t('history_tab')}</span>
              <span className="tabular-nums text-xs text-[var(--color-muted)]">
                {readingHistory.length}
              </span>
            </button>
          </div>

          {hasSourceItems && (
            <div className="relative w-full sm:w-72">
              <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-[var(--color-muted)]" />
              <input
                type="search"
                value={filterText}
                onChange={(e) => setFilterText(e.target.value)}
                placeholder={t('saved_filter_placeholder')}
                className="h-10 w-full rounded-xl border border-[var(--color-line)] bg-[var(--color-card)] pl-9 pr-8 text-sm text-[var(--color-ink)] placeholder:text-[var(--color-muted)] focus:border-[var(--color-accent)] focus:outline-none"
              />
              {filterText && (
                <button
                  type="button"
                  onClick={() => setFilterText('')}
                  aria-label="Clear filter"
                  className="absolute right-2.5 top-1/2 -translate-y-1/2 rounded p-0.5 text-[var(--color-muted)] hover:text-[var(--color-ink)] cursor-pointer"
                >
                  <X className="h-3.5 w-3.5" />
                </button>
              )}
            </div>
          )}
        </div>

        {/* List / Empty states */}
        <div className="mt-5">
          {!hasSourceItems ? (
            <div className="rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] px-6 py-14 text-center">
              <div className="mx-auto flex h-12 w-12 items-center justify-center rounded-2xl bg-[var(--color-accent-soft)] text-[var(--color-accent)]">
                {tab === 'saved' ? (
                  <Bookmark className="h-6 w-6" />
                ) : (
                  <Clock className="h-6 w-6" />
                )}
              </div>
              <h2 className="mt-4 text-lg font-semibold text-[var(--color-ink)]">
                {tab === 'saved' ? t('saved_empty_title') : t('history_empty_title')}
              </h2>
              <p className="mx-auto mt-1.5 max-w-md text-sm leading-relaxed text-[var(--color-muted)]">
                {tab === 'saved' ? t('saved_empty_desc') : t('history_empty_desc')}
              </p>
              <div className="mt-5 flex justify-center">
                <Link
                  to="/more"
                  className="inline-flex items-center gap-2 rounded-full bg-[var(--color-accent)] px-5 py-2.5 text-sm font-semibold text-[var(--color-on-accent)] transition-opacity hover:opacity-90"
                >
                  <Newspaper className="h-4 w-4" />
                  <span>{t('browse_latest_news')}</span>
                </Link>
              </div>
            </div>
          ) : activeItems.length === 0 ? (
            <div className="rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] px-6 py-12 text-center">
              <p className="text-sm font-medium text-[var(--color-muted)]">
                {t('no_results_title_query', { query: filterText.trim() })}
              </p>
            </div>
          ) : (
            <div className="divide-y divide-[var(--color-line)]/70 rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] overflow-hidden">
              {activeItems.map(({ article, timestamp, kind }) => {
                const key = `${kind}:${getArticleStorageKey(article)}`;
                const relTime = formatRelativeTime(timestamp, language);
                const readMin = estimateReadingMinutes(article);
                return (
                  <article
                    key={key}
                    role="button"
                    tabIndex={0}
                    onClick={() => openArticle(article, false)}
                    onKeyDown={(e) => {
                      if (e.key === 'Enter' || e.key === ' ') {
                        e.preventDefault();
                        openArticle(article, false);
                      }
                    }}
                    className="group flex flex-col gap-3 p-4 sm:flex-row sm:items-start sm:gap-4 hover:bg-[var(--color-field)]/55 transition-colors cursor-pointer"
                  >
                    {article.imageUrl && (
                      <div className="relative h-40 w-full shrink-0 overflow-hidden rounded-xl border border-[var(--color-line)]/60 bg-[var(--color-field)] sm:h-[92px] sm:w-[152px]">
                        <ArticleImage
                          src={article.imageUrl}
                          alt={article.title ?? 'Article'}
                          width={152}
                          height={92}
                          className="h-full w-full object-cover transition-transform duration-300 group-hover:scale-[1.03]"
                        />
                      </div>
                    )}

                    <div className="min-w-0 flex-1">
                      <div className="flex items-start justify-between gap-2.5">
                        <h3 className="min-w-0 flex-1 text-[15px] sm:text-base font-semibold leading-[1.45] text-[var(--color-ink)] transition-colors group-hover:text-[var(--color-accent)] break-words">
                          {article.title ?? t('article')}
                        </h3>
                        <div
                          className="flex shrink-0 items-center gap-1.5 -mt-0.5"
                          onClick={(e) => e.stopPropagation()}
                        >
                          <ArticleBookmarkButton article={article} />
                          <ArticleShareButton article={article} align="right" />
                          {kind === 'history' && (
                            <button
                              type="button"
                              title={t('remove_from_history')}
                              aria-label={t('remove_from_history')}
                              onClick={() => removeHistoryItem(article)}
                              className="flex h-8 w-8 items-center justify-center rounded-full text-[var(--color-muted)] hover:bg-[var(--color-danger)]/10 hover:text-[var(--color-danger)] transition-colors cursor-pointer"
                            >
                              <X className="h-4 w-4" />
                            </button>
                          )}
                        </div>
                      </div>

                      {article.summary && (
                        <p className="mt-1.5 line-clamp-2 text-[13.5px] leading-relaxed text-[var(--color-ink)]/80">
                          {article.summary}
                        </p>
                      )}

                      <div className="mt-2.5 flex flex-wrap items-center justify-between gap-2 text-xs text-[var(--color-muted)]">
                        <div className="flex flex-wrap items-center gap-x-2 gap-y-1">
                          {article.source && (
                            <span className="font-semibold text-[var(--color-badge)]">
                              {article.source}
                            </span>
                          )}
                          {article.source && <span aria-hidden="true">·</span>}
                          <span>
                            {kind === 'saved'
                              ? t('saved_at_label', { time: relTime })
                              : t('read_at_label', { time: relTime })}
                          </span>
                          <span aria-hidden="true">·</span>
                          <span className="tabular-nums">
                            {t('min_read', { min: readMin })}
                          </span>
                        </div>

                        <div
                          className="flex items-center gap-2"
                          onClick={(e) => e.stopPropagation()}
                        >
                          {article.id !== undefined && (
                            <button
                              type="button"
                              onClick={() => openArticle(article, true)}
                              className="inline-flex items-center gap-1 rounded-md px-2 py-1 text-xs font-semibold text-[var(--color-ink)] hover:bg-[var(--color-field)] transition-colors cursor-pointer"
                            >
                              <BookOpen className="h-3.5 w-3.5 text-[var(--color-accent)]" />
                              <span>{t('read_in_app')}</span>
                            </button>
                          )}
                          {article.url && (
                            <button
                              type="button"
                              onClick={() => openArticle(article, false)}
                              className="inline-flex items-center gap-1 rounded-md px-2 py-1 text-xs font-semibold text-[var(--color-badge)] hover:bg-[var(--color-accent-soft)]/70 transition-colors cursor-pointer"
                            >
                              <ExternalLink className="h-3.5 w-3.5" />
                              <span>{t('visit_website')}</span>
                            </button>
                          )}
                        </div>
                      </div>
                    </div>
                  </article>
                );
              })}
            </div>
          )}
        </div>
      </div>

      {/* Confirm clear reading history modal */}
      {confirmClearOpen && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center bg-black/45 p-4"
          onClick={() => setConfirmClearOpen(false)}
        >
          <div
            role="dialog"
            aria-modal="true"
            onClick={(e) => e.stopPropagation()}
            className="w-full max-w-sm rounded-2xl border border-[var(--color-line)] bg-[var(--color-surface)] p-6 shadow-2xl"
          >
            <h3 className="text-lg font-semibold text-[var(--color-ink)]">
              {t('clear_history_confirm_title')}
            </h3>
            <p className="mt-2 text-sm leading-relaxed text-[var(--color-muted)]">
              {t('clear_history_confirm_desc')}
            </p>
            <div className="mt-5 flex justify-end gap-2">
              <button
                type="button"
                onClick={() => setConfirmClearOpen(false)}
                className="rounded-lg px-4 py-2 text-sm font-medium text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer"
              >
                {t('cancel')}
              </button>
              <button
                type="button"
                onClick={() => {
                  clearReadingHistory();
                  setConfirmClearOpen(false);
                  showToast(t('history_cleared_toast'), 'info');
                }}
                className="rounded-lg px-4 py-2 text-sm font-semibold text-[var(--color-danger)] hover:bg-[var(--color-danger)]/10 cursor-pointer"
              >
                {t('clear_history')}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
