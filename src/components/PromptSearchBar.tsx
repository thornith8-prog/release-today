import React, { memo, useEffect, useRef, useState } from 'react';
import { ArrowUp } from 'lucide-react';
import { useApp } from '../context/AppContext';
import { BrandLogo } from './BrandLogo';

export const PromptSearchBar = memo(function PromptSearchBar() {
  const { submitSearch, t } = useApp();
  const [query, setQuery] = useState('');
  const textareaRef = useRef<HTMLTextAreaElement | null>(null);

  useEffect(() => {
    const el = textareaRef.current;
    if (!el) return;
    el.style.height = 'auto';
    el.style.height = `${Math.min(el.scrollHeight, 132)}px`;
  }, [query]);

  const sendQuery = () => {
    const trimmed = query.trim();
    if (!trimmed) return;
    setQuery('');
    submitSearch(trimmed);
  };

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    sendQuery();
  };

  const handleKeyDown = (e: React.KeyboardEvent<HTMLTextAreaElement>) => {
    if (e.key === 'Enter' && !e.shiftKey) {
      e.preventDefault();
      sendQuery();
    }
  };

  const hasText = query.trim().length > 0;

  return (
    <div className="shrink-0 bg-gradient-to-t from-[var(--color-surface)] via-[var(--color-surface)]/95 to-transparent px-3 pt-2 pb-3 sm:px-6 sm:pb-4">
      <form
        onSubmit={handleSubmit}
        className="mx-auto flex w-full max-w-[840px] items-end gap-2 rounded-[24px] border border-[var(--color-line)] bg-[var(--color-field)]/90 py-1.5 pl-3.5 pr-1.5 shadow-[0_4px_20px_rgba(0,0,0,0.06)] transition-all focus-within:border-[var(--color-accent)] focus-within:ring-2 focus-within:ring-[var(--color-accent)]/15 sm:pl-4 sm:pr-2"
      >
        <BrandLogo className="mb-2 h-6 w-6" alt="" />
        <textarea
          ref={textareaRef}
          rows={1}
          value={query}
          onChange={(e) => setQuery(e.target.value)}
          onKeyDown={handleKeyDown}
          placeholder={t('search_news')}
          aria-label={t('search_news')}
          className="max-h-[132px] min-w-0 flex-1 resize-none bg-transparent py-2 text-[15px] leading-[1.45] text-[var(--color-ink)] placeholder:text-[var(--color-muted)] focus:outline-none caret-[var(--color-accent)]"
        />
        <button
          type="submit"
          title={t('search')}
          aria-label={t('search')}
          className={`flex h-9 w-9 sm:h-10 sm:w-10 shrink-0 items-center justify-center rounded-full bg-[var(--color-accent)] text-[var(--color-on-accent)] transition-opacity cursor-pointer ${
            hasText ? 'opacity-100 hover:opacity-90' : 'opacity-65 hover:opacity-85'
          }`}
        >
          <ArrowUp className="h-[18px] w-[18px] sm:h-5 sm:w-5" />
        </button>
      </form>
      <p className="mt-1.5 hidden text-center text-[11px] text-[var(--color-muted)] sm:block">
        {t('shift_enter_hint')}
      </p>
    </div>
  );
});
