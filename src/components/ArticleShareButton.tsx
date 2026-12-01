import React, { useEffect, useRef, useState } from 'react';
import { Link2, Share2 } from 'lucide-react';
import { useApp } from '../context/AppContext';
import { ArticleShare, type ShareTarget } from '../core/articleShare';
import type { ArticleData } from '../types/models';

export function ArticleShareButton({
  article,
  align = 'left',
}: {
  article: ArticleData;
  align?: 'left' | 'right';
}) {
  const { t, showToast } = useApp();
  const [open, setOpen] = useState(false);
  const menuRef = useRef<HTMLDivElement>(null);

  const shareUrl = ArticleShare.shareUrl(article);

  useEffect(() => {
    if (!open) return;
    const handleOutside = (e: MouseEvent) => {
      if (menuRef.current && !menuRef.current.contains(e.target as Node)) {
        setOpen(false);
      }
    };
    document.addEventListener('mousedown', handleOutside);
    return () => document.removeEventListener('mousedown', handleOutside);
  }, [open]);

  if (!shareUrl) return null;

  const handleCopy = async (e: React.MouseEvent) => {
    e.stopPropagation();
    setOpen(false);
    try {
      await navigator.clipboard.writeText(shareUrl);
      showToast(t('link_copied'));
    } catch {
      showToast(t('failed_to_copy_link'));
    }
  };

  const handleTarget = (e: React.MouseEvent, target: ShareTarget) => {
    e.stopPropagation();
    setOpen(false);
    const url = ArticleShare.targetUrl(target, article);
    if (!url) return;
    const win = window.open(url, '_blank', 'noopener,noreferrer');
    if (!win) {
      showToast(t('could_not_open_share_page'));
    }
  };

  return (
    <div
      ref={menuRef}
      className="relative inline-block"
      onClick={(e) => e.stopPropagation()}
    >
      <button
        type="button"
        title={t('share')}
        aria-label={t('share')}
        onClick={(e) => {
          e.stopPropagation();
          setOpen((v) => !v);
        }}
        className="flex h-9 w-9 sm:h-8 sm:w-8 items-center justify-center rounded-full bg-[var(--color-surface)]/90 text-[var(--color-ink)] shadow-sm transition-transform hover:scale-105 cursor-pointer focus-visible:outline-2 focus-visible:outline-[var(--color-accent)]"
      >
        <Share2 className="h-[18px] w-[18px]" />
      </button>

      {open && (
        <div
          className={`absolute ${
            align === 'right' ? 'right-0' : 'left-0'
          } top-10 z-40 min-w-[168px] overflow-hidden rounded-xl border border-[var(--color-line)] bg-[var(--color-surface)] py-1 shadow-lg`}
          onClick={(e) => e.stopPropagation()}
        >
          <button
            type="button"
            onClick={handleCopy}
            className="flex w-full items-center gap-3 px-3.5 py-2 text-left text-sm text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer"
          >
            <Link2 className="h-4 w-4 shrink-0 text-[var(--color-ink)]" />
            <span>{t('copy_link')}</span>
          </button>
          <div className="my-1 h-px bg-[var(--color-line)]" />
          <button
            type="button"
            onClick={(e) => handleTarget(e, 'telegram')}
            className="flex w-full items-center gap-3 px-3.5 py-2 text-left text-sm text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer"
          >
            <span className="flex h-5 w-5 items-center justify-center rounded-full bg-[#229ED9] text-[11px] font-bold text-white">
              T
            </span>
            <span>Telegram</span>
          </button>
          <button
            type="button"
            onClick={(e) => handleTarget(e, 'facebook')}
            className="flex w-full items-center gap-3 px-3.5 py-2 text-left text-sm text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer"
          >
            <span className="flex h-5 w-5 items-center justify-center rounded-full bg-[#1877F2] text-[12px] font-bold text-white">
              f
            </span>
            <span>Facebook</span>
          </button>
          <button
            type="button"
            onClick={(e) => handleTarget(e, 'linkedin')}
            className="flex w-full items-center gap-3 px-3.5 py-2 text-left text-sm text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer"
          >
            <span className="flex h-5 w-5 items-center justify-center rounded bg-[#0A66C2] text-[11px] font-extrabold text-white">
              in
            </span>
            <span>LinkedIn</span>
          </button>
          <button
            type="button"
            onClick={(e) => handleTarget(e, 'x')}
            className="flex w-full items-center gap-3 px-3.5 py-2 text-left text-sm text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer"
          >
            <span className="flex h-5 w-5 items-center justify-center rounded bg-[var(--color-ink)] text-[11px] font-extrabold text-[var(--color-surface)]">
              𝕏
            </span>
            <span>X</span>
          </button>
        </div>
      )}
    </div>
  );
}
