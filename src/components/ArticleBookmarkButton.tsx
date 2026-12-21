import React from 'react';
import { Bookmark } from 'lucide-react';
import { useApp } from '../context/AppContext';
import type { ArticleData } from '../types/models';

export function ArticleBookmarkButton({
  article,
  variant = 'icon',
}: {
  article: ArticleData;
  variant?: 'icon' | 'button';
}) {
  const { isArticleSaved, toggleSaveArticle, showToast, t } = useApp();
  const saved = isArticleSaved(article);

  const handleToggle = (e: React.MouseEvent) => {
    e.stopPropagation();
    const nowSaved = toggleSaveArticle(article);
    showToast(
      nowSaved ? t('article_saved_toast') : t('article_unsaved_toast'),
      nowSaved ? 'success' : 'info',
    );
  };

  if (variant === 'button') {
    return (
      <button
        type="button"
        aria-pressed={saved}
        onClick={handleToggle}
        className={`inline-flex h-9 items-center gap-1.5 rounded-full border px-3.5 text-xs font-semibold transition-colors cursor-pointer focus-visible:outline-2 focus-visible:outline-[var(--color-accent)] ${
          saved
            ? 'border-[var(--color-accent)] bg-[var(--color-accent-soft)] text-[var(--color-accent)]'
            : 'border-[var(--color-line)] bg-[var(--color-surface)] text-[var(--color-ink)] hover:bg-[var(--color-field)]'
        }`}
      >
        <Bookmark
          className={`h-4 w-4 shrink-0 ${saved ? 'fill-current' : ''}`}
          strokeWidth={1.85}
        />
        <span>{saved ? t('unsave_article') : t('save_article')}</span>
      </button>
    );
  }

  return (
    <button
      type="button"
      title={saved ? t('unsave_article') : t('save_article')}
      aria-label={saved ? t('unsave_article') : t('save_article')}
      aria-pressed={saved}
      onClick={handleToggle}
      className={`flex h-9 w-9 sm:h-8 sm:w-8 items-center justify-center rounded-full shadow-sm transition-transform hover:scale-105 cursor-pointer focus-visible:outline-2 focus-visible:outline-[var(--color-accent)] ${
        saved
          ? 'bg-[var(--color-accent)] text-[var(--color-on-accent)]'
          : 'bg-[var(--color-surface)]/90 text-[var(--color-ink)]'
      }`}
    >
      <Bookmark
        className={`h-[17px] w-[17px] ${saved ? 'fill-current' : ''}`}
        strokeWidth={1.9}
      />
    </button>
  );
}
