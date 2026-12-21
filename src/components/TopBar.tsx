import { useEffect, useState } from 'react';
import { Mail, Menu, PanelLeft } from 'lucide-react';
import { useNavigate } from 'react-router-dom';
import { useApp } from '../context/AppContext';
import type { LanguageCode } from '../core/translations';
import { BrandLogo } from './BrandLogo';
import { ChristmasHollyMark } from './ChristmasDecor';
import { PillButton } from './PillButton';

export function TopBar({
  onMenu,
  wide,
}: {
  onMenu: () => void;
  wide: boolean;
}) {
  const navigate = useNavigate();
  const {
    user,
    language,
    setLanguage,
    setActiveTopicId,
    openAuthDialog,
    openContactDialog,
    openProfileDialog,
    christmasTheme,
    t,
  } = useApp();

  const [avatarFailed, setAvatarFailed] = useState(false);

  useEffect(() => {
    setAvatarFailed(false);
  }, [user?.avatarUrl]);

  return (
    <header
      className={`relative flex h-14 shrink-0 items-center justify-between gap-2 border-b border-[var(--color-line)]/70 bg-[var(--color-surface)]/85 backdrop-blur-xl ${
        wide ? 'px-5' : 'px-2.5 sm:px-4'
      }`}
    >
      {christmasTheme && (
        <div
          aria-hidden="true"
          className="xmas-garland-line pointer-events-none absolute inset-x-0 bottom-0"
        />
      )}
      <div className="flex min-w-0 items-center gap-1.5 sm:gap-2">
        <button
          type="button"
          onClick={onMenu}
          title={wide ? t('toggle_sidebar') : t('menu')}
          aria-label={wide ? t('toggle_sidebar') : t('menu')}
          className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl text-[var(--color-ink)] transition-colors hover:bg-[var(--color-field)] cursor-pointer"
        >
          {wide ? (
            <PanelLeft className="h-5 w-5" />
          ) : (
            <Menu className="h-5 w-5" />
          )}
        </button>

        <button
          type="button"
          onClick={() => {
            setActiveTopicId(null);
            navigate('/');
          }}
          aria-label={t('app_name')}
          className="flex min-w-0 items-center gap-2 rounded-lg px-1.5 py-1 text-left text-[15px] sm:text-base font-semibold tracking-tight text-[var(--color-ink)] transition-colors hover:bg-[var(--color-field)] cursor-pointer"
        >
          <BrandLogo className="h-7 w-7 shrink-0" />
          <span className="hidden truncate sm:inline">{t('app_name')}</span>
          {christmasTheme && <ChristmasHollyMark className="h-4 w-4" />}
        </button>
      </div>

      <div className="flex shrink-0 items-center gap-1.5 sm:gap-2.5">
        <select
          aria-label={t('language')}
          value={language}
          onChange={(e) => setLanguage(e.target.value as LanguageCode)}
          className="h-9 rounded-lg border border-transparent bg-transparent px-1.5 sm:px-2 text-xs font-semibold text-[var(--color-ink)] hover:border-[var(--color-line)] hover:bg-[var(--color-field)] focus:outline-none cursor-pointer"
        >
          <option value="en" className="bg-[var(--color-surface)] text-[var(--color-ink)]">
            EN
          </option>
          <option value="km" className="bg-[var(--color-surface)] text-[var(--color-ink)]">
            KM
          </option>
        </select>

        {user === null ? (
          <>
            <PillButton
              label={t('sign_in')}
              onClick={() => openAuthDialog('signIn')}
            />
            <PillButton
              label={t('sign_up')}
              filled
              onClick={() => openAuthDialog('signUp')}
            />
          </>
        ) : (
          <button
            type="button"
            onClick={openProfileDialog}
            title={t('profile_open')}
            aria-label={t('profile_open')}
            className="flex h-9 max-w-[170px] items-center gap-2 rounded-full border border-[var(--color-line)] bg-[var(--color-card)] pl-1 pr-1 sm:pr-3 text-left transition-colors hover:border-[var(--color-accent)]/45 hover:bg-[var(--color-field)] cursor-pointer"
          >
            <span className="flex h-7 w-7 shrink-0 items-center justify-center overflow-hidden rounded-full bg-[var(--color-avatar)] text-xs font-semibold text-white">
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
            </span>
            <span className="hidden truncate text-xs font-semibold text-[var(--color-ink)] sm:inline">
              {user.name}
            </span>
          </button>
        )}

        <div className="hidden md:block">
          <PillButton
            label={t('contact_us')}
            onClick={openContactDialog}
          />
        </div>
        <button
          type="button"
          onClick={openContactDialog}
          title={t('contact_us')}
          aria-label={t('contact_us')}
          className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full border border-[var(--color-line)] text-[var(--color-ink)] transition-colors hover:bg-[var(--color-field)] md:hidden cursor-pointer"
        >
          <Mail className="h-4 w-4" />
        </button>
      </div>
    </header>
  );
}
