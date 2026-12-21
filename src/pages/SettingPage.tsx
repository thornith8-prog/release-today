import { ArrowRight, BookOpen, Globe, Monitor, Moon, ShieldCheck, Sun } from 'lucide-react';
import { Link, useNavigate } from 'react-router-dom';
import { useApp } from '../context/AppContext';
import type { ThemePreference } from '../core/storage';
import { AiAssistantIcon } from '../components/AiAssistantIcon';
import { ChristmasHollyMark } from '../components/ChristmasDecor';

const THEME_OPTIONS: Array<{
  value: ThemePreference;
  labelKey: string;
  Icon: typeof Monitor;
}> = [
  { value: 'system', labelKey: 'theme_system', Icon: Monitor },
  { value: 'light', labelKey: 'theme_light', Icon: Sun },
  { value: 'dark', labelKey: 'theme_dark', Icon: Moon },
];

export function SettingPage() {
  const navigate = useNavigate();
  const {
    language,
    setLanguage,
    themeMode,
    setThemeMode,
    christmasTheme,
    setChristmasTheme,
    setActiveTopicId,
    t,
  } = useApp();

  const go = (to: string) => {
    setActiveTopicId(null);
    navigate(to);
  };

  return (
    <div className="h-full w-full overflow-y-auto">
      <div className="page-enter mx-auto w-full max-w-[1040px] px-4 py-7 pb-14 sm:px-6 lg:px-8">
        <div className="pb-6 border-b border-[var(--color-line)]">
          <div className="flex items-start gap-3.5 max-w-2xl">
            <div className="mt-0.5 flex h-10 w-10 shrink-0 items-center justify-center rounded-xl border border-[var(--color-accent)]/25 bg-[var(--color-accent-soft)] text-[var(--color-accent)]">
              <AiAssistantIcon className="h-5 w-5" />
            </div>
            <div>
              <h1 className="text-2xl sm:text-[28px] font-bold tracking-tight text-[var(--color-ink)] [text-wrap:balance]">
                {t('setting_page_title')}
              </h1>
              <p className="mt-1.5 text-sm leading-relaxed text-[var(--color-muted)]">
                {t('setting_page_subtitle')}
              </p>
            </div>
          </div>
        </div>

        <div className="mt-7 grid grid-cols-1 gap-5 md:grid-cols-2">
          {/* Language Preference */}
          <section className="rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] p-6">
            <div className="flex items-center gap-2.5">
              <div className="flex h-9 w-9 items-center justify-center rounded-xl border border-[var(--color-line)] bg-[var(--color-surface)] text-[var(--color-accent)]">
                <Globe className="h-4 w-4" />
              </div>
              <h2 className="text-base font-semibold text-[var(--color-ink)]">
                {t('language')}
              </h2>
            </div>
            <p className="mt-2.5 text-sm leading-relaxed text-[var(--color-muted)]">
              {t('setting_language_desc')}
            </p>
            <div className="mt-4 flex flex-wrap gap-2">
              <button
                type="button"
                onClick={() => setLanguage('en')}
                className={`rounded-xl border px-4 py-2 text-sm font-medium transition-colors cursor-pointer ${
                  language === 'en'
                    ? 'border-[var(--color-accent)] bg-[var(--color-accent-soft)] text-[var(--color-badge)]'
                    : 'border-[var(--color-line)] bg-[var(--color-surface)] text-[var(--color-ink)] hover:bg-[var(--color-field)]'
                }`}
              >
                {t('english')} (EN)
              </button>
              <button
                type="button"
                onClick={() => setLanguage('km')}
                className={`rounded-xl border px-4 py-2 text-sm font-medium transition-colors cursor-pointer ${
                  language === 'km'
                    ? 'border-[var(--color-accent)] bg-[var(--color-accent-soft)] text-[var(--color-badge)]'
                    : 'border-[var(--color-line)] bg-[var(--color-surface)] text-[var(--color-ink)] hover:bg-[var(--color-field)]'
                }`}
              >
                {t('khmer')} (KM)
              </button>
            </div>
          </section>

          {/* Theme Appearance */}
          <section className="rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] p-6">
            <div className="flex items-center gap-2.5">
              <div className="flex h-9 w-9 items-center justify-center rounded-xl border border-[var(--color-line)] bg-[var(--color-surface)] text-[var(--color-accent)]">
                <Monitor className="h-4 w-4" />
              </div>
              <h2 className="text-base font-semibold text-[var(--color-ink)]">
                {t('appearance')}
              </h2>
            </div>
            <p className="mt-2.5 text-sm leading-relaxed text-[var(--color-muted)]">
              {t('setting_theme_desc')}
            </p>
            <div className="mt-4 flex flex-wrap gap-2">
              {THEME_OPTIONS.map(({ value, labelKey, Icon }) => {
                const active = themeMode === value;
                return (
                  <button
                    key={value}
                    type="button"
                    onClick={() => setThemeMode(value)}
                    className={`inline-flex items-center gap-2 rounded-xl border px-4 py-2 text-sm font-medium transition-colors cursor-pointer ${
                      active
                        ? 'border-[var(--color-accent)] bg-[var(--color-accent-soft)] text-[var(--color-badge)]'
                        : 'border-[var(--color-line)] bg-[var(--color-surface)] text-[var(--color-ink)] hover:bg-[var(--color-field)]'
                    }`}
                  >
                    <Icon className="h-4 w-4" />
                    <span>{t(labelKey)}</span>
                  </button>
                );
              })}
            </div>

            <div className="mt-5 flex items-center justify-between gap-4 border-t border-[var(--color-line)]/80 pt-4">
              <div className="min-w-0 flex-1">
                <div className="flex items-center gap-2">
                  <ChristmasHollyMark className="h-4 w-4" />
                  <span className="text-sm font-semibold text-[var(--color-ink)]">
                    {t('christmas_theme_title')}
                  </span>
                </div>
                <p className="mt-1 text-xs leading-relaxed text-[var(--color-muted)]">
                  {t('christmas_theme_desc')}
                </p>
              </div>
              <button
                type="button"
                role="switch"
                data-testid="setting-christmas-toggle"
                aria-checked={christmasTheme}
                aria-label={t('christmas_theme_title')}
                onClick={() => setChristmasTheme(!christmasTheme)}
                className={`relative inline-flex h-6 w-11 shrink-0 items-center rounded-full border transition-colors cursor-pointer focus-visible:outline-2 focus-visible:outline-[var(--color-accent)] ${
                  christmasTheme
                    ? 'border-[var(--color-accent)] bg-[var(--color-accent)]'
                    : 'border-[var(--color-line)] bg-[var(--color-field)]'
                }`}
              >
                <span
                  className={`inline-block h-4 w-4 transform rounded-full bg-white shadow-xs transition-transform ${
                    christmasTheme ? 'translate-x-5.5' : 'translate-x-1'
                  }`}
                />
              </button>
            </div>
          </section>

          {/* Personalization & Memory */}
          <section className="rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] p-6">
            <div className="flex items-center gap-2.5">
              <div className="flex h-9 w-9 items-center justify-center rounded-xl border border-[var(--color-line)] bg-[var(--color-surface)] text-[var(--color-accent)]">
                <BookOpen className="h-4 w-4" />
              </div>
              <h2 className="text-base font-semibold text-[var(--color-ink)]">
                {t('setting_coming_soon_title')}
              </h2>
            </div>
            <p className="mt-2.5 text-sm leading-relaxed text-[var(--color-muted)]">
              {t('setting_coming_soon_desc')}
            </p>
            <div className="mt-5 flex flex-wrap items-center gap-3">
              <button
                type="button"
                data-testid="setting-open-memory-btn"
                onClick={() => go('/memory')}
                className="inline-flex h-10 items-center gap-2 rounded-full bg-[var(--color-accent)] px-5 text-sm font-semibold text-[var(--color-on-accent)] transition-opacity hover:opacity-90 cursor-pointer whitespace-nowrap"
              >
                <span>{t('setting_open_memory')}</span>
                <ArrowRight className="h-4 w-4" />
              </button>
              <button
                type="button"
                data-testid="setting-back-home-btn"
                onClick={() => go('/')}
                className="inline-flex h-10 items-center rounded-full border border-[var(--color-line)] bg-[var(--color-surface)] px-5 text-sm font-medium text-[var(--color-ink)] transition-colors hover:bg-[var(--color-field)] cursor-pointer whitespace-nowrap"
              >
                {t('back_to_home')}
              </button>
            </div>
          </section>

          {/* Editorial Standards & Policies */}
          <section className="rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] p-6">
            <div className="flex items-center gap-2.5">
              <div className="flex h-9 w-9 items-center justify-center rounded-xl border border-[var(--color-line)] bg-[var(--color-surface)] text-[var(--color-accent)]">
                <ShieldCheck className="h-4 w-4" />
              </div>
              <h2 className="text-base font-semibold text-[var(--color-ink)]">
                {t('setting_policies_title')}
              </h2>
            </div>
            <p className="mt-2.5 text-sm leading-relaxed text-[var(--color-muted)]">
              {t('setting_policies_desc')}
            </p>
            <div className="mt-4 grid grid-cols-2 gap-2 text-sm">
              <Link
                to="/about"
                className="rounded-xl border border-[var(--color-line)] bg-[var(--color-surface)] px-3.5 py-2.5 font-medium text-[var(--color-ink)] hover:bg-[var(--color-field)]"
              >
                {t('about_us')}
              </Link>
              <Link
                to="/what-we-do"
                className="rounded-xl border border-[var(--color-line)] bg-[var(--color-surface)] px-3.5 py-2.5 font-medium text-[var(--color-ink)] hover:bg-[var(--color-field)]"
              >
                {t('what_we_do')}
              </Link>
              <Link
                to="/privacy"
                className="rounded-xl border border-[var(--color-line)] bg-[var(--color-surface)] px-3.5 py-2.5 font-medium text-[var(--color-ink)] hover:bg-[var(--color-field)]"
              >
                {t('privacy_policy')}
              </Link>
              <Link
                to="/terms"
                className="rounded-xl border border-[var(--color-line)] bg-[var(--color-surface)] px-3.5 py-2.5 font-medium text-[var(--color-ink)] hover:bg-[var(--color-field)]"
              >
                {t('terms_conditions')}
              </Link>
            </div>
          </section>
        </div>
      </div>
    </div>
  );
}
