import { useEffect, useRef, useState } from 'react';
import { Env } from '../core/env';
import type { TelegramWidgetUser } from '../utils/oauthUtils';

declare global {
  interface Window {
    onReleaseTodayTelegramAuth?: (user: TelegramWidgetUser) => void;
  }
}

interface TelegramLoginWidgetProps {
  onAuth: (user: TelegramWidgetUser) => void;
  disabled?: boolean;
  loading?: boolean;
}

export function TelegramLoginWidget({
  onAuth,
  disabled = false,
  loading = false,
}: TelegramLoginWidgetProps) {
  const containerRef = useRef<HTMLDivElement | null>(null);
  const onAuthRef = useRef(onAuth);
  const [scriptFailed, setScriptFailed] = useState(false);

  onAuthRef.current = onAuth;

  useEffect(() => {
    const container = containerRef.current;
    if (!container) return;

    let cancelled = false;
    setScriptFailed(false);
    const handler = (user: TelegramWidgetUser) => {
      if (cancelled) return;
      onAuthRef.current(user);
    };
    window.onReleaseTodayTelegramAuth = handler;

    const existingWidgetId = `telegram-login-${Env.telegramBotUsername.replace(/[^a-z0-9_]/gi, '-')}`;
    document.getElementById(existingWidgetId)?.remove();

    container.innerHTML = '';
    const script = document.createElement('script');
    script.src = 'https://telegram.org/js/telegram-widget.js?22';
    script.async = true;
    script.setAttribute('data-telegram-login', Env.telegramBotUsername);
    script.setAttribute('data-size', 'large');
    script.setAttribute('data-radius', '12');
    script.setAttribute('data-request-access', 'write');
    script.setAttribute('data-userpic', 'false');
    script.setAttribute('data-onauth', 'onReleaseTodayTelegramAuth(user)');
    script.onerror = () => {
      if (!cancelled) {
        setScriptFailed(true);
      }
    };
    container.appendChild(script);

    return () => {
      cancelled = true;
      if (window.onReleaseTodayTelegramAuth === handler) {
        delete window.onReleaseTodayTelegramAuth;
      }
      document.getElementById(existingWidgetId)?.remove();
      container.innerHTML = '';
    };
  }, []);

  return (
    <div className="relative flex min-h-[44px] w-full flex-col items-center justify-center rounded-[12px] border border-[var(--color-line)] bg-[var(--color-surface)] px-3 py-1.5">
      <div
        ref={containerRef}
        className={`flex min-h-[40px] w-full items-center justify-center overflow-hidden ${
          disabled || loading ? 'pointer-events-none opacity-55' : ''
        }`}
      />
      {loading && (
        <div className="pointer-events-none absolute inset-0 flex items-center justify-center rounded-[12px] bg-[var(--color-surface)]/80">
          <span className="h-4 w-4 animate-spin rounded-full border-2 border-[var(--color-ink)] border-t-transparent" />
        </div>
      )}
      {scriptFailed && (
        <p className="mt-1 text-center text-xs text-[var(--color-muted)]">
          Telegram Login Widget could not load from telegram.org.
        </p>
      )}
    </div>
  );
}
