import { Mail, Menu, PanelLeft } from 'lucide-react';
import { useNavigate } from 'react-router-dom';
import { useApp } from '../context/AppContext';
import type { LanguageCode } from '../core/translations';
import { BrandLogo } from './BrandLogo';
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
    t,
  } = useApp();

  return (
    <header
      className={`flex h-14 shrink-0 items-center justify-between gap-2 border-b border-[var(--color-line)]/60 bg-[var(--color-surface)]/95 backdrop-blur-md ${
        wide ? 'px-5' : 'px-2.5 sm:px-4'
      }`}
    >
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
          className="flex min-w-0 items-center gap-2 rounded-lg px-1.5 py-1 text-left text-[15px] sm:text-base font-semibold tracking-tight text-[var(--color-ink)] transition-colors hover:bg-[var(--color-field)] cursor-pointer"
        >
          <BrandLogo className="h-7 w-7" />
          <span className="truncate">{t('app_name')}</span>
        </button>
      </div>

      <div className="flex shrink-0 items-center gap-1.5 sm:gap-2.5">
        <select
          aria-label={t('language')}
          value={language}
          onChange={(e) => setLanguage(e.target.value as LanguageCode)}
          className="h-9 rounded-lg bg-transparent px-1.5 sm:px-2 text-xs font-medium text-[var(--color-ink)] hover:bg-[var(--color-field)] focus:outline-none cursor-pointer"
        >
          <option value="km" className="bg-[var(--color-surface)] text-[var(--color-ink)]">
            KM
          </option>
          <option value="en" className="bg-[var(--color-surface)] text-[var(--color-ink)]">
            EN
          </option>
        </select>

        {user === null && (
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
