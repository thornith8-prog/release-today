import { ArrowRight, Settings } from 'lucide-react';
import { useNavigate } from 'react-router-dom';
import { useApp } from '../context/AppContext';
import { AiAssistantIcon } from '../components/AiAssistantIcon';

export function SettingPage() {
  const navigate = useNavigate();
  const { setActiveTopicId, t } = useApp();

  const go = (to: string) => {
    setActiveTopicId(null);
    navigate(to);
  };

  return (
    <div className="h-full w-full overflow-y-auto">
      <div className="page-enter mx-auto w-full max-w-[1160px] px-4 py-7 pb-14 sm:px-6 lg:px-8">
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

        <section
          data-testid="setting-coming-soon"
          className="mt-8 max-w-xl rounded-2xl border border-[var(--color-line)] bg-[var(--color-card)] p-8 sm:p-10 shadow-[0_2px_10px_rgba(15,23,42,0.04)]"
        >
          <div className="flex h-12 w-12 items-center justify-center rounded-xl border border-[var(--color-accent)]/25 bg-[var(--color-accent-soft)] text-[var(--color-accent)]">
            <Settings className="h-5 w-5" strokeWidth={1.75} />
          </div>

          <h2 className="mt-5 text-xl font-semibold tracking-tight text-[var(--color-ink)] [text-wrap:balance]">
            {t('setting_coming_soon_title')}
          </h2>

          <p className="mt-2.5 text-sm leading-relaxed text-[var(--color-muted)]">
            {t('setting_coming_soon_desc')}
          </p>

          <div className="mt-6 flex flex-wrap items-center gap-3">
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
      </div>
    </div>
  );
}
