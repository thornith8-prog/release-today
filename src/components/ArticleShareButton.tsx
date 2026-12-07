import React, { useCallback, useEffect, useRef, useState } from 'react';
import { createPortal } from 'react-dom';
import { Link2, Share2 } from 'lucide-react';
import { useApp } from '../context/AppContext';
import { trackArticleShare } from '../core/analytics';
import { ArticleShare, type ShareTarget } from '../core/articleShare';
import { NewsRepository } from '../services/repositories';
import type { ArticleData } from '../types/models';

interface TelegramWebApp {
  openTelegramLink?: (url: string) => void;
  openLink?: (url: string) => void;
}

const MENU_WIDTH = 176;
const MENU_ESTIMATED_HEIGHT = 216;
const VIEWPORT_PADDING = 8;

async function copyTextToClipboard(text: string): Promise<boolean> {
  if (typeof navigator !== 'undefined' && navigator.clipboard?.writeText) {
    try {
      await navigator.clipboard.writeText(text);
      return true;
    } catch {
      // Fall back to execCommand('copy') when Clipboard API is restricted (e.g. inside an iframe)
    }
  }
  if (typeof document === 'undefined') return false;
  try {
    const textarea = document.createElement('textarea');
    textarea.value = text;
    textarea.setAttribute('readonly', '');
    textarea.style.position = 'fixed';
    textarea.style.top = '-9999px';
    textarea.style.left = '-9999px';
    textarea.style.opacity = '0';
    document.body.appendChild(textarea);
    textarea.focus();
    textarea.select();
    textarea.setSelectionRange(0, text.length);
    const copied = document.execCommand('copy');
    document.body.removeChild(textarea);
    return copied;
  } catch {
    return false;
  }
}

export function ArticleShareButton({
  article,
  align = 'left',
}: {
  article: ArticleData;
  align?: 'left' | 'right';
}) {
  const { t, showToast } = useApp();
  const [open, setOpen] = useState(false);
  const [menuPos, setMenuPos] = useState<{ top: number; left: number } | null>(null);
  const buttonRef = useRef<HTMLButtonElement>(null);
  const menuRef = useRef<HTMLDivElement>(null);

  const shareUrl = ArticleShare.shareUrl(article);

  const updateMenuPosition = useCallback(() => {
    const btn = buttonRef.current;
    if (!btn) return;
    const rect = btn.getBoundingClientRect();
    const vw = window.innerWidth;
    const vh = window.innerHeight;

    let left = align === 'right' ? rect.right - MENU_WIDTH : rect.left;
    if (left + MENU_WIDTH > vw - VIEWPORT_PADDING) {
      left = vw - MENU_WIDTH - VIEWPORT_PADDING;
    }
    if (left < VIEWPORT_PADDING) {
      left = VIEWPORT_PADDING;
    }

    const spaceBelow = vh - rect.bottom;
    const openUpward = spaceBelow < MENU_ESTIMATED_HEIGHT + 12 && rect.top > MENU_ESTIMATED_HEIGHT + 12;
    let top = openUpward ? rect.top - MENU_ESTIMATED_HEIGHT - 6 : rect.bottom + 6;
    if (top < VIEWPORT_PADDING) top = VIEWPORT_PADDING;

    setMenuPos({ top, left });
  }, [align]);

  useEffect(() => {
    if (!open) return;
    updateMenuPosition();

    const handleOutside = (e: MouseEvent) => {
      const target = e.target as Node;
      if (
        menuRef.current?.contains(target) ||
        buttonRef.current?.contains(target)
      ) {
        return;
      }
      setOpen(false);
    };

    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        setOpen(false);
      }
    };

    const handleViewportChange = () => {
      setOpen(false);
    };

    document.addEventListener('mousedown', handleOutside);
    document.addEventListener('keydown', handleKeyDown);
    window.addEventListener('resize', handleViewportChange);
    window.addEventListener('scroll', handleViewportChange, true);
    return () => {
      document.removeEventListener('mousedown', handleOutside);
      document.removeEventListener('keydown', handleKeyDown);
      window.removeEventListener('resize', handleViewportChange);
      window.removeEventListener('scroll', handleViewportChange, true);
    };
  }, [open, updateMenuPosition]);

  if (!shareUrl) return null;

  const handleCopy = async (e: React.MouseEvent) => {
    e.stopPropagation();
    setOpen(false);
    const copied = await copyTextToClipboard(shareUrl);
    if (copied) {
      trackArticleShare('copy_link', article.id, article.source);
      void NewsRepository.trackShare(article.id, 'copy_link');
      showToast(t('link_copied'));
    } else {
      showToast(t('failed_to_copy_link'));
    }
  };

  const handleTarget = (e: React.MouseEvent, target: ShareTarget) => {
    e.stopPropagation();
    setOpen(false);
    const url = ArticleShare.targetUrl(target, article);
    if (!url) return;
    trackArticleShare(target, article.id, article.source);
    void NewsRepository.trackShare(article.id, target);

    const tgWebApp = (window as unknown as { Telegram?: { WebApp?: TelegramWebApp } }).Telegram?.WebApp;
    if (target === 'telegram' && tgWebApp?.openTelegramLink) {
      try {
        tgWebApp.openTelegramLink(url);
        return;
      } catch {
        // Fall back to window.open
      }
    } else if (tgWebApp?.openLink) {
      try {
        tgWebApp.openLink(url);
        return;
      } catch {
        // Fall back to window.open
      }
    }

    const win = window.open(url, '_blank', 'noopener,noreferrer');
    if (!win) {
      showToast(t('could_not_open_share_page'));
    }
  };

  const menuNode =
    open && menuPos
      ? createPortal(
          <div
            ref={menuRef}
            role="menu"
            style={{ top: `${menuPos.top}px`, left: `${menuPos.left}px`, width: `${MENU_WIDTH}px` }}
            className="fixed z-[100] overflow-hidden rounded-xl border border-[var(--color-line)] bg-[var(--color-surface)] py-1 shadow-xl"
            onClick={(e) => e.stopPropagation()}
          >
            <button
              type="button"
              role="menuitem"
              onClick={handleCopy}
              className="flex w-full items-center gap-3 px-3.5 py-2 text-left text-sm text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer"
            >
              <Link2 className="h-4 w-4 shrink-0 text-[var(--color-ink)]" />
              <span>{t('copy_link')}</span>
            </button>
            <div className="my-1 h-px bg-[var(--color-line)]" />
            <button
              type="button"
              role="menuitem"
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
              role="menuitem"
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
              role="menuitem"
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
              role="menuitem"
              onClick={(e) => handleTarget(e, 'x')}
              className="flex w-full items-center gap-3 px-3.5 py-2 text-left text-sm text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer"
            >
              <span className="flex h-5 w-5 items-center justify-center rounded bg-[var(--color-ink)] text-[11px] font-extrabold text-[var(--color-surface)]">
                𝕏
              </span>
              <span>X</span>
            </button>
          </div>,
          document.body,
        )
      : null;

  return (
    <div className="relative inline-block" onClick={(e) => e.stopPropagation()}>
      <button
        ref={buttonRef}
        type="button"
        title={t('share')}
        aria-label={t('share')}
        aria-haspopup="menu"
        aria-expanded={open}
        onClick={(e) => {
          e.stopPropagation();
          setOpen((v) => !v);
        }}
        className="flex h-9 w-9 sm:h-8 sm:w-8 items-center justify-center rounded-full bg-[var(--color-surface)]/90 text-[var(--color-ink)] shadow-sm transition-transform hover:scale-105 cursor-pointer focus-visible:outline-2 focus-visible:outline-[var(--color-accent)]"
      >
        <Share2 className="h-[18px] w-[18px]" />
      </button>
      {menuNode}
    </div>
  );
}
