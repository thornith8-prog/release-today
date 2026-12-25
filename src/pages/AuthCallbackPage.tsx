import { useEffect, useRef, useState } from 'react';
import { AlertCircle, CheckCircle2, Loader2 } from 'lucide-react';
import { useNavigate } from 'react-router-dom';
import { useApp } from '../context/AppContext';
import { AuthStorage } from '../core/storage';
import { AuthApiException } from '../services/repositories';
import { getAuthDisplayName } from '../types/models';
import {
  buildMobileAppAuthDeepLink,
  buildMobileAppAuthIntentLink,
  isMobileAppOAuthState,
  parseTelegramAuthResultFromUrl,
  parseTelegramWidgetFromSearchParams,
  stripOAuthCallbackParamsFromUrl,
  stripTelegramAuthResultFromUrl,
  validateOAuthCallbackInput,
} from '../utils/oauthUtils';

const processedOAuthCodes = new Set<string>();

export function AuthCallbackPage() {
  const navigate = useNavigate();
  const {
    completeOAuthCodeLogin,
    loginWithTelegramWidget,
    showToast,
    openAuthDialog,
    t,
  } = useApp();
  const [status, setStatus] = useState<'processing' | 'handoff' | 'success' | 'error'>('processing');
  const [message, setMessage] = useState<string>('');
  const [mobileHandoffUrl, setMobileHandoffUrl] = useState<string | null>(null);
  const handledRef = useRef(false);

  useEffect(() => {
    if (handledRef.current) return;
    handledRef.current = true;

    const search = new URLSearchParams(window.location.search);
    const telegramUser =
      parseTelegramWidgetFromSearchParams(search) ??
      parseTelegramAuthResultFromUrl(window.location.href);

    const isMobileTelegram =
      search.get('app') === '1' &&
      (telegramUser !== null ||
        window.location.pathname.includes('/telegram/callback') ||
        window.location.hash.includes('tgAuthResult='));
    const rawState = search.get('state');
    const isMobileOAuth = isMobileAppOAuthState(rawState);

    if (isMobileTelegram || isMobileOAuth) {
      const linkParams = {
        isTelegram: isMobileTelegram,
        search: window.location.search,
        hash: window.location.hash,
      };
      const deepLink = buildMobileAppAuthDeepLink(linkParams);
      const intentLink = buildMobileAppAuthIntentLink(linkParams);
      const isAndroid = /android/i.test(navigator.userAgent || '');

      setMobileHandoffUrl(isAndroid ? intentLink : deepLink);
      setStatus('handoff');
      setMessage('Tap below if the Release Today app does not open automatically.');
      window.location.replace(deepLink);
      if (isAndroid) {
        window.setTimeout(() => {
          if (document.visibilityState === 'visible') {
            window.location.replace(intentLink);
          }
        }, 1200);
      }
      return;
    }

    if (telegramUser) {
      window.history.replaceState(
        null,
        '',
        stripTelegramAuthResultFromUrl(window.location.pathname),
      );
      try {
        if (window.opener && !window.opener.closed && window.opener.location.origin === window.location.origin) {
          window.opener.postMessage(
            { type: 'TELEGRAM_WIDGET_CALLBACK', user: telegramUser },
            window.location.origin,
          );
          setStatus('success');
          setMessage(t('telegram_signed_in'));
          window.setTimeout(() => {
            try {
              window.close();
            } catch {
              // Ignore browser close restrictions
            }
          }, 120);
          return;
        }
      } catch {
        // Cross-origin opener or blocked access: complete login directly in this window
      }

      loginWithTelegramWidget(telegramUser)
        .then((tokenResult) => {
          const displayName = getAuthDisplayName(tokenResult.user);
          const successMsg = tokenResult.mustChangePassword
            ? t('temp_password_change_required_toast')
            : displayName && displayName !== 'User'
              ? t('telegram_signed_in_as', { name: displayName })
              : t('telegram_signed_in');
          setStatus('success');
          setMessage(successMsg);
          showToast(successMsg, 'success');
          navigate('/', { replace: true });
        })
        .catch((err) => {
          setStatus('error');
          setMessage(
            err instanceof AuthApiException ? err.message : t('oauth_failed'),
          );
        });
      return;
    }

    const code = search.get('code');
    const state = search.get('state');
    const error = search.get('error');
    const errorDescription = search.get('error_description');

    // Immediately strip one-time OAuth parameters so StrictMode remounts or reloads cannot replay them
    window.history.replaceState(
      null,
      '',
      stripOAuthCallbackParamsFromUrl(window.location.href),
    );

    if (code && processedOAuthCodes.has(code)) {
      return;
    }
    if (code) {
      processedOAuthCodes.add(code);
    }

    // Popup flow: hand the single-use code & state back to the opener and close
    try {
      if (window.opener && !window.opener.closed && window.opener.location.origin === window.location.origin) {
        window.opener.postMessage(
          {
            type: 'OAUTH_CALLBACK',
            code,
            state,
            error,
            errorDescription,
          },
          window.location.origin,
        );
        setStatus('success');
        setMessage(t('signed_in_successfully'));
        window.setTimeout(() => {
          try {
            window.close();
          } catch {
            // Ignore browser close restrictions
          }
        }, 120);
        return;
      }
    } catch {
      // Fall back to direct callback handling when opener is inaccessible
    }

    // Direct redirect flow: verify pending state in storage and exchange code for tokens once
    const pending = AuthStorage.readPendingOAuth();
    AuthStorage.clearPendingOAuth();

    const validation = validateOAuthCallbackInput({
      code,
      state,
      error,
      errorDescription,
      pending,
    });

    if (!validation.ok) {
      setStatus('error');
      setMessage(validation.error);
      return;
    }

    completeOAuthCodeLogin(validation.provider, {
      code: validation.code,
      redirectUri: validation.redirectUri,
    })
      .then((tokenResult) => {
        showToast(
          tokenResult.mustChangePassword
            ? t('temp_password_change_required_toast')
            : t('signed_in_successfully'),
          'success',
        );
        navigate('/', { replace: true });
      })
      .catch((err) => {
        setStatus('error');
        setMessage(
          err instanceof AuthApiException ? err.message : t('oauth_failed'),
        );
      });
  }, [completeOAuthCodeLogin, loginWithTelegramWidget, navigate, showToast, t]);

  return (
    <div className="flex min-h-screen w-full items-center justify-center bg-[var(--color-surface)] px-4 text-[var(--color-ink)]">
      <div className="w-full max-w-[400px] rounded-[20px] border border-[var(--color-line)] bg-[var(--color-surface)] p-7 text-center shadow-lg">
        {status === 'processing' && (
          <>
            <Loader2 className="mx-auto h-8 w-8 animate-spin text-[var(--color-accent)]" />
            <h1 className="mt-4 text-lg font-bold">{t('sign_in')}</h1>
            <p className="mt-1.5 text-sm text-[var(--color-muted)]">
              {t('oauth_connecting', { provider: 'Release Today' })}
            </p>
          </>
        )}

        {status === 'handoff' && mobileHandoffUrl && (
          <>
            <CheckCircle2 className="mx-auto h-9 w-9 text-[var(--color-accent)]" />
            <h1 className="mt-4 text-lg font-bold">Returning to Release Today</h1>
            <p className="mt-1.5 text-sm text-[var(--color-muted)]">{message}</p>
            <div className="mt-6 flex flex-col items-center gap-2.5">
              <a
                href={mobileHandoffUrl}
                className="inline-flex w-full items-center justify-center rounded-full bg-[var(--color-ink)] px-5 py-2.5 text-sm font-semibold text-[var(--color-surface)] hover:opacity-90"
              >
                Open Release Today App
              </a>
              <button
                type="button"
                onClick={() => navigate('/', { replace: true })}
                className="rounded-full border border-[var(--color-line)] px-4 py-2 text-xs font-medium text-[var(--color-muted)] hover:bg-[var(--color-field)] cursor-pointer"
              >
                {t('back_to_home')}
              </button>
            </div>
          </>
        )}

        {status === 'success' && (
          <>
            <CheckCircle2 className="mx-auto h-9 w-9 text-[var(--color-badge)]" />
            <h1 className="mt-4 text-lg font-bold">{t('signed_in_successfully')}</h1>
            <p className="mt-1.5 text-sm text-[var(--color-muted)]">
              {message}
            </p>
          </>
        )}

        {status === 'error' && (
          <>
            <AlertCircle className="mx-auto h-9 w-9 text-[var(--color-danger)]" />
            <h1 className="mt-4 text-lg font-bold">{t('oauth_failed')}</h1>
            <p className="mt-1.5 text-sm text-[var(--color-muted)]">{message}</p>
            <div className="mt-6 flex items-center justify-center gap-2.5">
              <button
                type="button"
                onClick={() => navigate('/', { replace: true })}
                className="rounded-full border border-[var(--color-line)] px-4 py-2 text-sm font-medium text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer"
              >
                {t('back_to_home')}
              </button>
              <button
                type="button"
                onClick={() => {
                  navigate('/', { replace: true });
                  openAuthDialog('signIn');
                }}
                className="rounded-full bg-[var(--color-ink)] px-4 py-2 text-sm font-semibold text-[var(--color-surface)] hover:opacity-90 cursor-pointer"
              >
                {t('sign_in')}
              </button>
            </div>
          </>
        )}
      </div>
    </div>
  );
}
