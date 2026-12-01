import {
  AlertCircle,
  ArrowLeft,
  CheckCircle2,
  ExternalLink,
  HelpCircle,
  Info,
  Megaphone,
  Minus,
  Plus,
  Send,
  Star,
  User,
} from 'lucide-react';
import { useApp } from '../context/AppContext';

function InfoTile({ label, value }: { label: string; value: string }) {
  return (
    <div className="flex items-center justify-between py-1 text-[13px]">
      <span className="text-[var(--color-muted)]">{label}</span>
      <span className="text-[var(--color-ink)]">{value}</span>
    </div>
  );
}

export function TelegramSupportPage() {
  const {
    isInTelegram,
    telegramInitialized,
    telegramWebApp,
    showToast,
    t,
  } = useApp();

  const tgUser = telegramWebApp?.initDataUnsafe?.user;
  const displayName = tgUser?.first_name
    ? tgUser.last_name
      ? `${tgUser.first_name} ${tgUser.last_name}`
      : tgUser.first_name
    : null;

  const statusColor = isInTelegram
    ? 'var(--color-badge)'
    : 'var(--color-muted)';

  const handleMainButton = (visible: boolean) => {
    try {
      if (visible) {
        telegramWebApp?.MainButton?.setText?.('Release Today');
        telegramWebApp?.MainButton?.show?.();
      } else {
        telegramWebApp?.MainButton?.hide?.();
      }
    } catch {
      // Ignore outside Telegram host
    }
  };

  const handleBackButton = () => {
    try {
      telegramWebApp?.BackButton?.show?.();
    } catch {
      // Ignore outside Telegram host
    }
  };

  const handleShowAlert = () => {
    try {
      telegramWebApp?.showAlert?.('Hello from Release Today!');
    } catch {
      // Ignore
    }
  };

  const handleShowConfirm = () => {
    try {
      telegramWebApp?.showConfirm?.('Confirm action?', (ok) => {
        showToast(t('confirm_action', { ok: String(ok) }));
      });
    } catch {
      // Ignore
    }
  };

  const handleOpenLink = () => {
    try {
      if (telegramWebApp?.openLink) {
        telegramWebApp.openLink('https://telegram.org');
      } else {
        window.open('https://telegram.org', '_blank', 'noopener,noreferrer');
      }
    } catch {
      // Ignore
    }
  };

  return (
    <div className="h-full overflow-y-auto">
      <div className="mx-auto w-full max-w-[700px] px-4 pt-4 pb-6 sm:px-6 lg:px-10">
        <div className="flex items-center gap-3">
          <Send className="h-6 w-6 shrink-0 text-[#0088CC]" />
          <h1 className="text-2xl font-semibold text-[var(--color-ink)]">
            {t('telegram_mini_app')}
          </h1>
        </div>

        {/* Status Banner */}
        <div
          className="mt-4 flex items-start gap-3 rounded-xl border p-4"
          style={{
            backgroundColor: `color-mix(in srgb, ${statusColor} 10%, transparent)`,
            borderColor: `color-mix(in srgb, ${statusColor} 30%, transparent)`,
          }}
        >
          {isInTelegram ? (
            <CheckCircle2
              className="h-5 w-5 shrink-0"
              style={{ color: statusColor }}
            />
          ) : !telegramInitialized ? (
            <AlertCircle
              className="h-5 w-5 shrink-0"
              style={{ color: statusColor }}
            />
          ) : (
            <Info className="h-5 w-5 shrink-0" style={{ color: statusColor }} />
          )}
          <span className="text-sm font-semibold text-[var(--color-ink)]">
            {!telegramInitialized
              ? t('initializing_mini_app')
              : isInTelegram
                ? t('running_inside_telegram')
                : t('not_running_inside_telegram')}
          </span>
        </div>

        <div className="mt-6">
          {isInTelegram ? (
            <div className="space-y-6">
              <div className="rounded-2xl border border-[var(--color-line)] bg-[var(--color-field)] p-5">
                <div className="flex items-center gap-3">
                  {tgUser?.photo_url ? (
                    <img
                      src={tgUser.photo_url}
                      alt={displayName ?? 'Telegram user'}
                      className="h-12 w-12 rounded-full object-cover"
                    />
                  ) : (
                    <div className="flex h-12 w-12 items-center justify-center rounded-full bg-[#0088CC] text-white">
                      <User className="h-6 w-6" />
                    </div>
                  )}
                  <div className="min-w-0 flex-1">
                    <div className="truncate text-base font-semibold text-[var(--color-ink)]">
                      {displayName ?? t('telegram_user')}
                    </div>
                    {tgUser?.username && (
                      <div className="truncate text-[13px] text-[var(--color-muted)]">
                        @{tgUser.username}
                      </div>
                    )}
                  </div>
                  {tgUser?.is_premium && (
                    <Star className="h-5 w-5 shrink-0 text-amber-400 fill-amber-400" />
                  )}
                </div>

                <div className="mt-4">
                  <InfoTile
                    label={t('info_theme')}
                    value={telegramWebApp?.colorScheme ?? '—'}
                  />
                  <InfoTile
                    label={t('info_platform')}
                    value={telegramWebApp?.platform ?? '—'}
                  />
                  <InfoTile
                    label={t('bot_api_version')}
                    value={telegramWebApp?.version ?? '—'}
                  />
                  {telegramWebApp?.initData && (
                    <div className="mt-2">
                      <div className="text-xs font-medium text-[var(--color-muted)]">
                        {t('init_data_raw')}
                      </div>
                      <div className="mt-1.5 break-all rounded-lg bg-[var(--color-ink)]/[0.05] p-2.5 font-mono text-[11px] line-clamp-3">
                        {telegramWebApp.initData}
                      </div>
                    </div>
                  )}
                </div>
              </div>

              <div className="flex flex-wrap gap-2.5">
                <button
                  type="button"
                  onClick={() => handleMainButton(true)}
                  className="inline-flex items-center gap-1.5 rounded-full border border-[var(--color-line)] px-4 py-2 text-sm text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer"
                >
                  <Plus className="h-4 w-4" />
                  <span>{t('show_main_button')}</span>
                </button>
                <button
                  type="button"
                  onClick={() => handleMainButton(false)}
                  className="inline-flex items-center gap-1.5 rounded-full border border-[var(--color-line)] px-4 py-2 text-sm text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer"
                >
                  <Minus className="h-4 w-4" />
                  <span>{t('hide_main_button')}</span>
                </button>
                <button
                  type="button"
                  onClick={handleBackButton}
                  className="inline-flex items-center gap-1.5 rounded-full border border-[var(--color-line)] px-4 py-2 text-sm text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer"
                >
                  <ArrowLeft className="h-4 w-4" />
                  <span>{t('show_back_button')}</span>
                </button>
                <button
                  type="button"
                  onClick={handleShowAlert}
                  className="inline-flex items-center gap-1.5 rounded-full bg-[var(--color-accent)] px-4 py-2 text-sm font-medium text-[var(--color-on-accent)] hover:opacity-90 cursor-pointer"
                >
                  <Megaphone className="h-4 w-4" />
                  <span>{t('show_alert')}</span>
                </button>
                <button
                  type="button"
                  onClick={handleShowConfirm}
                  className="inline-flex items-center gap-1.5 rounded-full border border-[var(--color-line)] px-4 py-2 text-sm text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer"
                >
                  <HelpCircle className="h-4 w-4" />
                  <span>{t('show_confirm')}</span>
                </button>
                <button
                  type="button"
                  onClick={handleOpenLink}
                  className="inline-flex items-center gap-1.5 rounded-full border border-[var(--color-line)] px-4 py-2 text-sm text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer"
                >
                  <ExternalLink className="h-4 w-4" />
                  <span>{t('open_link')}</span>
                </button>
              </div>

              <div>
                <InfoTile
                  label={t('info_expanded')}
                  value={telegramWebApp?.isExpanded ? 'Yes' : 'No'}
                />
                <InfoTile
                  label={t('info_viewport_height')}
                  value={`${Math.round(telegramWebApp?.viewportHeight ?? 0)} px`}
                />
              </div>
            </div>
          ) : (
            <div className="rounded-2xl bg-[var(--color-field)] p-5">
              <h2 className="text-base font-semibold text-[var(--color-ink)]">
                {t('outside_telegram')}
              </h2>
              <p className="mt-2 text-sm leading-[1.45] text-[var(--color-muted)]">
                {t('outside_telegram_desc')}
              </p>
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
