import React, { useCallback, useEffect, useLayoutEffect, useRef, useState } from 'react';
import { createPortal } from 'react-dom';
import { Settings, User } from 'lucide-react';
import { useApp } from '../context/AppContext';
import { MemoryNodesIcon, SignOutIcon, TelegramMiniAppIcon } from './SidebarIcons';

interface ProfileMenuPopoverProps {
  open: boolean;
  anchorRef: React.RefObject<HTMLElement | null>;
  currentPath: string;
  onClose: () => void;
  onSelectUserProfile: () => void;
  onSelectMemory: () => void;
  onSelectSetting: () => void;
  onSelectTelegramMiniApp: () => void;
  onSignOut: () => void;
}

interface MenuPosition {
  left: number;
  bottom: number;
  width: number;
}

export function ProfileMenuPopover({
  open,
  anchorRef,
  currentPath,
  onClose,
  onSelectUserProfile,
  onSelectMemory,
  onSelectSetting,
  onSelectTelegramMiniApp,
  onSignOut,
}: ProfileMenuPopoverProps) {
  const { user, isInTelegram, t } = useApp();
  const menuRef = useRef<HTMLDivElement>(null);
  const [avatarFailed, setAvatarFailed] = useState(false);
  const [position, setPosition] = useState<MenuPosition | null>(null);

  useEffect(() => {
    setAvatarFailed(false);
  }, [user?.avatarUrl]);

  const updatePosition = useCallback(() => {
    const anchor = anchorRef.current;
    if (!anchor) return;
    const rect = anchor.getBoundingClientRect();
    const viewportWidth = window.innerWidth;
    if (rect.width < 120) {
      const desiredWidth = Math.min(256, viewportWidth - rect.right - 22);
      const left = Math.max(12, Math.min(rect.right + 10, viewportWidth - desiredWidth - 12));
      const bottom = Math.max(12, window.innerHeight - rect.bottom);
      setPosition({ left, bottom, width: Math.max(220, desiredWidth) });
      return;
    }
    const desiredWidth = Math.min(Math.max(rect.width + 16, 256), viewportWidth - 24);
    const left = Math.max(12, Math.min(rect.left - 8, viewportWidth - desiredWidth - 12));
    const bottom = Math.max(12, window.innerHeight - rect.top + 8);
    setPosition({ left, bottom, width: desiredWidth });
  }, [anchorRef]);

  useLayoutEffect(() => {
    if (!open) return;
    updatePosition();
    window.addEventListener('resize', updatePosition);
    window.addEventListener('scroll', updatePosition, true);
    return () => {
      window.removeEventListener('resize', updatePosition);
      window.removeEventListener('scroll', updatePosition, true);
    };
  }, [open, updatePosition]);

  useEffect(() => {
    if (!open) return;

    const handlePointerDown = (e: MouseEvent) => {
      const target = e.target as Node;
      if (
        menuRef.current?.contains(target) ||
        anchorRef.current?.contains(target)
      ) {
        return;
      }
      onClose();
    };

    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        e.preventDefault();
        onClose();
        anchorRef.current?.focus();
        return;
      }

      if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
        const items = menuRef.current?.querySelectorAll<HTMLButtonElement>('[role="menuitem"]');
        if (!items || items.length === 0) return;
        e.preventDefault();
        const activeIdx = Array.from(items).findIndex((el) => el === document.activeElement);
        const nextIdx =
          e.key === 'ArrowDown'
            ? (activeIdx + 1 + items.length) % items.length
            : (activeIdx - 1 + items.length) % items.length;
        items[nextIdx]?.focus();
      }
    };

    document.addEventListener('mousedown', handlePointerDown);
    document.addEventListener('keydown', handleKeyDown);
    return () => {
      document.removeEventListener('mousedown', handlePointerDown);
      document.removeEventListener('keydown', handleKeyDown);
    };
  }, [open, anchorRef, onClose]);

  if (!open || !user || !position) return null;

  const isMemory = currentPath === '/memory';
  const isSettings = currentPath === '/settings';
  const isTelegram = currentPath === '/telegram-support';

  const itemClass = (active = false) =>
    `group flex w-full items-center gap-3 rounded-xl px-3 py-2.5 text-left text-[14px] transition-colors duration-150 focus-visible:outline-2 focus-visible:outline-offset-[-2px] focus-visible:outline-[var(--color-accent)] cursor-pointer ${
      active
        ? 'bg-[var(--color-accent)]/[0.11] font-semibold text-[var(--color-badge)]'
        : 'font-medium text-[var(--color-ink)]/90 hover:bg-[var(--color-field)] hover:text-[var(--color-ink)]'
    }`;

  return createPortal(
    <div
      ref={menuRef}
      role="menu"
      aria-label={t('profile_menu_label')}
      data-testid="profile-bottom-menu"
      style={{
        left: `${position.left}px`,
        bottom: `${position.bottom}px`,
        width: `${position.width}px`,
      }}
      className="profile-menu-in fixed z-50 overflow-hidden rounded-[20px] border border-[var(--color-line)] bg-[var(--color-card)] shadow-[0_14px_38px_-6px_rgba(15,23,42,0.18),0_2px_10px_rgba(15,23,42,0.06)] dark:shadow-[0_18px_46px_-6px_rgba(0,0,0,0.68)]"
    >
      {/* Compact account header */}
      <div className="flex items-center gap-3 border-b border-[var(--color-line)]/80 px-4 py-3.5">
        <div className="flex h-9 w-9 shrink-0 items-center justify-center overflow-hidden rounded-full bg-[var(--color-avatar)] text-sm font-semibold text-white">
          {user.avatarUrl && !avatarFailed ? (
            <img
              src={user.avatarUrl}
              alt={user.name}
              referrerPolicy="no-referrer"
              onError={() => setAvatarFailed(true)}
              className="h-full w-full object-cover"
            />
          ) : (
            <span>{(user.name.trim()[0] ?? 'U').toUpperCase()}</span>
          )}
        </div>
        <div className="min-w-0 flex-1">
          <div className="truncate text-sm font-semibold text-[var(--color-ink)]">
            {user.name}
          </div>
          {user.email && (
            <div className="truncate text-xs text-[var(--color-muted)]">
              {user.email}
            </div>
          )}
        </div>
      </div>

      {/* Primary menu items: User profile, Memory, Setting */}
      <div className="p-1.5 space-y-0.5">
        <button
          type="button"
          role="menuitem"
          data-testid="profile-menu-user-profile"
          onClick={onSelectUserProfile}
          className={itemClass(false)}
        >
          <User
            className="h-[18px] w-[18px] shrink-0 text-[var(--color-muted)] transition-colors group-hover:text-[var(--color-ink)]"
            strokeWidth={1.85}
          />
          <span className="truncate whitespace-nowrap">{t('profile_menu_user_profile')}</span>
        </button>

        <button
          type="button"
          role="menuitem"
          data-testid="profile-menu-memory"
          onClick={onSelectMemory}
          className={itemClass(isMemory)}
        >
          <MemoryNodesIcon
            active={isMemory}
            className={`h-[18px] w-[18px] shrink-0 transition-colors ${
              isMemory
                ? 'text-[var(--color-accent)]'
                : 'text-[var(--color-muted)] group-hover:text-[var(--color-ink)]'
            }`}
          />
          <span className="truncate whitespace-nowrap">{t('profile_menu_memory')}</span>
        </button>

        <button
          type="button"
          role="menuitem"
          data-testid="profile-menu-setting"
          onClick={onSelectSetting}
          className={itemClass(isSettings)}
        >
          <Settings
            className={`h-[18px] w-[18px] shrink-0 transition-colors ${
              isSettings
                ? 'text-[var(--color-accent)]'
                : 'text-[var(--color-muted)] group-hover:text-[var(--color-ink)]'
            }`}
            strokeWidth={1.85}
          />
          <span className="truncate whitespace-nowrap">{t('profile_menu_setting')}</span>
        </button>

        {isInTelegram && (
          <button
            type="button"
            role="menuitem"
            data-testid="profile-menu-telegram-mini-app"
            onClick={onSelectTelegramMiniApp}
            className={itemClass(isTelegram)}
          >
            <TelegramMiniAppIcon
              active={isTelegram}
              className={`h-[18px] w-[18px] shrink-0 transition-colors ${
                isTelegram
                  ? 'text-[var(--color-accent)]'
                  : 'text-[var(--color-muted)] group-hover:text-[var(--color-ink)]'
              }`}
            />
            <span className="truncate whitespace-nowrap">{t('telegram_mini_app')}</span>
          </button>
        )}
      </div>

      {/* Sign out footer */}
      <div className="border-t border-[var(--color-line)]/80 p-1.5">
        <button
          type="button"
          role="menuitem"
          data-testid="profile-menu-signout"
          onClick={onSignOut}
          className="group flex w-full items-center gap-3 rounded-xl px-3 py-2.5 text-left text-[14px] font-medium text-[var(--color-ink)]/85 transition-colors duration-150 hover:bg-[var(--color-danger)]/10 hover:text-[var(--color-danger)] focus-visible:outline-2 focus-visible:outline-offset-[-2px] focus-visible:outline-[var(--color-accent)] cursor-pointer"
        >
          <SignOutIcon className="h-[18px] w-[18px] shrink-0 text-[var(--color-muted)] transition-colors group-hover:text-[var(--color-danger)]" />
          <span className="truncate whitespace-nowrap">{t('sign_out')}</span>
        </button>
      </div>
    </div>,
    document.body,
  );
}
