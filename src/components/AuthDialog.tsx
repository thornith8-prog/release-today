import React, { useCallback, useEffect, useRef, useState } from 'react';
import {
  AlertCircle,
  ArrowLeft,
  CheckCircle2,
  ExternalLink,
  Eye,
  EyeOff,
  Lock,
  Mail,
  RotateCcw,
  X,
} from 'lucide-react';
import { type AuthDialogMode, useApp } from '../context/AppContext';
import { Env } from '../core/env';
import { AuthStorage } from '../core/storage';
import { AuthApiException, AuthRepository } from '../services/repositories';
import { getAuthDisplayName } from '../types/models';
import {
  type OAuthCodeProvider,
  type OAuthProvider,
  type PendingOAuthRequest,
  type TelegramWidgetUser,
  buildTelegramWidgetAuthUrl,
  createClientOAuthState,
  isEmbeddedInIframe,
  normalizeTelegramWidgetPayload,
  parseTelegramOAuthPostMessage,
  validateOAuthCallbackInput,
} from '../utils/oauthUtils';
import { TelegramLoginWidget } from './TelegramLoginWidget';

function GoogleBrandIcon() {
  return (
    <svg className="h-[18px] w-[18px] shrink-0" viewBox="0 0 24 24" aria-hidden="true">
      <path
        fill="#4285F4"
        d="M23.745 12.27c0-.7-.06-1.4-.19-2.07H12v4.51h6.6c-.29 1.52-1.14 2.82-2.4 3.68v3.05h3.88c2.27-2.09 3.665-5.17 3.665-9.17Z"
      />
      <path
        fill="#34A853"
        d="M12 24c3.24 0 5.95-1.08 7.93-2.91l-3.88-3.05c-1.08.72-2.45 1.16-4.05 1.16-3.12 0-5.77-2.11-6.72-4.96H1.29v3.14C3.26 21.3 7.31 24 12 24Z"
      />
      <path
        fill="#FBBC05"
        d="M5.28 14.24c-.24-.72-.38-1.49-.38-2.24s.14-1.52.38-2.24V6.62H1.29C.47 8.24 0 10.06 0 12s.47 3.76 1.29 5.38l3.99-3.14Z"
      />
      <path
        fill="#EA4335"
        d="M12 4.75c1.77 0 3.35.61 4.6 1.8l3.42-3.42C17.95 1.19 15.24 0 12 0 7.31 0 3.26 2.7 1.29 6.62l3.99 3.14c.95-2.85 3.6-4.96 6.72-4.96Z"
      />
    </svg>
  );
}

function LinkedInBrandIcon() {
  return (
    <svg className="h-[18px] w-[18px] shrink-0" viewBox="0 0 24 24" aria-hidden="true">
      <rect width="24" height="24" rx="4" fill="#0A66C2" />
      <path
        fill="#FFFFFF"
        d="M7.36 9.54H4.68v9.12h2.68V9.54ZM6.02 5.26a1.55 1.55 0 1 0 0 3.1 1.55 1.55 0 0 0 0-3.1Zm13.3 7.82c0-2.64-1.41-3.87-3.29-3.87-1.52 0-2.2.83-2.58 1.42v-1.22H10.8c.04.8 0 9.25 0 9.25h2.65v-5.17c0-.28.02-.55.1-.75.22-.55.73-1.12 1.58-1.12 1.11 0 1.56.85 1.56 2.09v4.95h2.65v-5.58Z"
      />
    </svg>
  );
}

const OTP_LENGTH = 6;
const RESEND_COOLDOWN_SECONDS = 60;

function isValidEmail(email: string): boolean {
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email.trim());
}

function maskEmail(email: string): string {
  const trimmed = email.trim();
  const parts = trimmed.split('@');
  if (parts.length !== 2) return trimmed;
  const [local, domain] = parts;
  if (local.length <= 2) {
    return `${local.length === 0 ? '*' : local[0]}***@${domain}`;
  }
  return `${local.slice(0, 2)}***@${domain}`;
}

function StatusBanner({ message, isError }: { message: string; isError: boolean }) {
  return (
    <div
      className="flex items-start gap-2 rounded-lg border px-3 py-2.5 text-[13px] leading-[1.35]"
      style={{
        backgroundColor: isError
          ? 'color-mix(in srgb, var(--color-danger) 8%, transparent)'
          : 'var(--color-accent-soft)',
        borderColor: isError
          ? 'color-mix(in srgb, var(--color-danger) 35%, transparent)'
          : 'color-mix(in srgb, var(--color-accent) 40%, transparent)',
        color: isError ? 'var(--color-danger)' : 'var(--color-badge)',
      }}
    >
      {isError ? (
        <AlertCircle className="mt-0.5 h-[18px] w-[18px] shrink-0" />
      ) : (
        <CheckCircle2 className="mt-0.5 h-[18px] w-[18px] shrink-0" />
      )}
      <span className="flex-1">{message}</span>
    </div>
  );
}

export function AuthDialog() {
  const {
    language,
    authDialogOpen,
    authDialogMode,
    closeAuthDialog,
    sessionExpiredNotice,
    clearSessionExpiredNotice,
    loginWithEmail,
    completeOAuthCodeLogin,
    loginWithTelegramWidget,
    registerWithEmail,
    verifyEmailOtp,
    resendVerificationOtp,
    showToast,
    t,
  } = useApp();

  const [mode, setMode] = useState<AuthDialogMode>(authDialogMode);
  const [previousMode, setPreviousMode] = useState<AuthDialogMode>('signUp');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [otpDigits, setOtpDigits] = useState<string[]>(Array(OTP_LENGTH).fill(''));
  const [obscurePassword, setObscurePassword] = useState(true);
  const [obscureConfirm, setObscureConfirm] = useState(true);
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [oauthLoading, setOauthLoading] = useState<OAuthProvider | null>(null);
  const [fallbackAuthUrl, setFallbackAuthUrl] = useState<{
    provider: OAuthProvider;
    url: string;
  } | null>(null);
  const [isResending, setIsResending] = useState(false);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);
  const [infoMessage, setInfoMessage] = useState<string | null>(null);
  const [fieldErrors, setFieldErrors] = useState<{
    email?: string;
    password?: string;
    confirm?: string;
  }>({});
  const [resendSeconds, setResendSeconds] = useState(0);

  const otpInputRefs = useRef<Array<HTMLInputElement | null>>([]);
  const timerRef = useRef<number | null>(null);
  const oauthPopupRef = useRef<Window | null>(null);
  const oauthCleanupRef = useRef<(() => void) | null>(null);
  const pendingOAuthRef = useRef<PendingOAuthRequest | null>(null);
  const telegramExchangeInFlightRef = useRef(false);

  const cleanupOAuthListeners = useCallback(() => {
    oauthCleanupRef.current?.();
    oauthCleanupRef.current = null;
  }, []);

  useEffect(() => {
    if (authDialogOpen) {
      setMode(authDialogMode);
      setErrorMessage(null);
      setInfoMessage(authDialogMode === 'signIn' ? sessionExpiredNotice : null);
      setFieldErrors({});
      setEmail('');
      setPassword('');
      setConfirmPassword('');
      setOtpDigits(Array(OTP_LENGTH).fill(''));
      setResendSeconds(0);
      setOauthLoading(null);
      setFallbackAuthUrl(null);
      pendingOAuthRef.current = null;
    } else {
      cleanupOAuthListeners();
      setFallbackAuthUrl(null);
      pendingOAuthRef.current = null;
    }
    return () => {
      if (timerRef.current !== null) {
        window.clearInterval(timerRef.current);
        timerRef.current = null;
      }
      cleanupOAuthListeners();
    };
  }, [authDialogOpen, authDialogMode, sessionExpiredNotice, cleanupOAuthListeners]);

  useEffect(() => {
    if (!authDialogOpen) return;
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape' && !isSubmitting && !isResending && !oauthLoading) {
        clearSessionExpiredNotice();
        closeAuthDialog();
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [authDialogOpen, isSubmitting, isResending, oauthLoading, clearSessionExpiredNotice, closeAuthDialog]);

  const handleTelegramWidgetAuth = useCallback(
    async (widgetUser: TelegramWidgetUser) => {
      if (
        telegramExchangeInFlightRef.current ||
        isSubmitting ||
        isResending ||
        oauthLoading === 'google' ||
        oauthLoading === 'linkedin'
      ) {
        return;
      }
      telegramExchangeInFlightRef.current = true;
      cleanupOAuthListeners();
      setErrorMessage(null);
      setInfoMessage(null);
      setFallbackAuthUrl(null);
      setOauthLoading('telegram');
      try {
        const tokenResult = await loginWithTelegramWidget(widgetUser);
        clearSessionExpiredNotice();
        closeAuthDialog();
        const displayName = getAuthDisplayName(tokenResult.user);
        showToast(
          tokenResult.mustChangePassword
            ? t('temp_password_change_required_toast')
            : displayName && displayName !== 'User'
              ? t('telegram_signed_in_as', { name: displayName })
              : t('telegram_signed_in'),
          'success',
        );
      } catch (err) {
        setErrorMessage(
          err instanceof AuthApiException ? err.message : t('oauth_failed'),
        );
      } finally {
        telegramExchangeInFlightRef.current = false;
        setOauthLoading(null);
      }
    },
    [
      cleanupOAuthListeners,
      clearSessionExpiredNotice,
      closeAuthDialog,
      isResending,
      isSubmitting,
      loginWithTelegramWidget,
      oauthLoading,
      showToast,
      t,
    ],
  );

  useEffect(() => {
    if (!authDialogOpen) return;
    const onWidgetMessage = (event: MessageEvent) => {
      if (event.origin !== window.location.origin) return;
      const data = event.data as { type?: unknown; user?: unknown } | null;
      if (!data || typeof data !== 'object') return;
      if (data.type === 'TELEGRAM_WIDGET_CALLBACK') {
        const parsed = normalizeTelegramWidgetPayload(data.user);
        if (parsed) {
          void handleTelegramWidgetAuth(parsed);
        }
      }
    };
    window.addEventListener('message', onWidgetMessage);
    return () => window.removeEventListener('message', onWidgetMessage);
  }, [authDialogOpen, handleTelegramWidgetAuth]);

  if (!authDialogOpen) return null;

  const startResendCooldown = () => {
    if (timerRef.current !== null) window.clearInterval(timerRef.current);
    setResendSeconds(RESEND_COOLDOWN_SECONDS);
    timerRef.current = window.setInterval(() => {
      setResendSeconds((prev) => {
        if (prev <= 1) {
          if (timerRef.current !== null) {
            window.clearInterval(timerRef.current);
            timerRef.current = null;
          }
          return 0;
        }
        return prev - 1;
      });
    }, 1000);
  };

  const switchMode = (nextMode: AuthDialogMode, info?: string) => {
    if (nextMode === 'verifyCode' && mode !== 'verifyCode') {
      setPreviousMode(mode);
    }
    setMode(nextMode);
    setErrorMessage(null);
    setInfoMessage(info ?? null);
    setFallbackAuthUrl(null);
    setFieldErrors({});
    if (nextMode === 'verifyCode') {
      setOtpDigits(Array(OTP_LENGTH).fill(''));
      window.setTimeout(() => otpInputRefs.current[0]?.focus(), 50);
    }
  };

  const validateCredentials = (isSignUp: boolean): boolean => {
    const errors: { email?: string; password?: string; confirm?: string } = {};
    const trimmedEmail = email.trim();
    if (!trimmedEmail) {
      errors.email = t('please_enter_email');
    } else if (isSignUp && !isValidEmail(trimmedEmail)) {
      errors.email = t('please_enter_valid_email');
    }

    if (!password) {
      errors.password = t('please_enter_password');
    } else if (isSignUp && password.length < 8) {
      errors.password = t('password_min_length');
    } else if (password.length > 128) {
      errors.password = t('password_max_length');
    }

    if (isSignUp) {
      if (!confirmPassword) {
        errors.confirm = t('please_confirm_password');
      } else if (confirmPassword !== password) {
        errors.confirm = t('passwords_do_not_match');
      }
    }

    setFieldErrors(errors);
    return Object.keys(errors).length === 0;
  };

  const handleSignUp = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!validateCredentials(true)) return;
    setIsSubmitting(true);
    setErrorMessage(null);
    setInfoMessage(null);
    try {
      const result = await registerWithEmail(email.trim(), password);
      startResendCooldown();
      switchMode('verifyCode', result.message);
    } catch (err) {
      if (err instanceof AuthApiException) {
        setErrorMessage(err.message);
      } else {
        setErrorMessage(t('error_something_went_wrong_signup'));
      }
    } finally {
      setIsSubmitting(false);
    }
  };

  const handleClose = () => {
    cleanupOAuthListeners();
    try {
      if (oauthPopupRef.current && !oauthPopupRef.current.closed) {
        oauthPopupRef.current.close();
      }
    } catch {
      // Ignore cross-origin close restrictions
    }
    oauthPopupRef.current = null;
    pendingOAuthRef.current = null;
    AuthStorage.clearPendingOAuth();
    setFallbackAuthUrl(null);
    setOauthLoading(null);
    clearSessionExpiredNotice();
    closeAuthDialog();
  };

  const handleOAuthCodeSignIn = async (provider: OAuthCodeProvider) => {
    if (isSubmitting || isResending || oauthLoading) return;
    cleanupOAuthListeners();
    setErrorMessage(null);
    setInfoMessage(null);
    setFallbackAuthUrl(null);
    setOauthLoading(provider);

    const callbackUrl = `${window.location.origin}/auth/callback`;
    const clientState = createClientOAuthState(provider);
    const inIframe = isEmbeddedInIframe();

    const width = 520;
    const height = 660;
    const left = Math.max(0, Math.round(window.screenX + (window.outerWidth - width) / 2));
    const top = Math.max(0, Math.round(window.screenY + (window.outerHeight - height) / 2));
    const features = `popup=yes,width=${width},height=${height},left=${left},top=${top},scrollbars=yes,resizable=yes`;

    let preOpenedPopup: Window | null = null;
    let authNavigationUrl: string;
    let resolvedState = clientState;
    let resolvedRedirectUri = callbackUrl;

    if (provider === 'linkedin') {
      authNavigationUrl = AuthRepository.getLinkedInRedirectUrl({
        redirectUri: callbackUrl,
        state: clientState,
      });
      if (inIframe) {
        preOpenedPopup = window.open(authNavigationUrl, 'release_today_oauth', features);
        oauthPopupRef.current = preOpenedPopup;
      }
    } else {
      if (inIframe) {
        preOpenedPopup = window.open('about:blank', 'release_today_oauth', features);
        oauthPopupRef.current = preOpenedPopup;
      }

      let session: { authUrl: string; redirectUri: string; state: string };
      try {
        session = await AuthRepository.getOAuthAuthSession(provider, {
          redirectUri: callbackUrl,
          state: clientState,
          prompt: 'select_account',
        });
      } catch (err) {
        try {
          if (preOpenedPopup && !preOpenedPopup.closed) {
            preOpenedPopup.close();
          }
        } catch {
          // Ignore close errors
        }
        oauthPopupRef.current = null;
        pendingOAuthRef.current = null;
        AuthStorage.clearPendingOAuth();
        setOauthLoading(null);
        setErrorMessage(err instanceof Error ? err.message : t('oauth_failed'));
        return;
      }

      authNavigationUrl = session.authUrl;
      resolvedState = session.state;
      resolvedRedirectUri = session.redirectUri;
    }

    const pending: PendingOAuthRequest = {
      provider,
      state: resolvedState,
      redirectUri: resolvedRedirectUri,
      createdAt: Date.now(),
    };
    pendingOAuthRef.current = pending;
    AuthStorage.savePendingOAuth(pending);

    if (!inIframe) {
      window.location.assign(authNavigationUrl);
      return;
    }

    let settled = false;
    let pollTimer: number | null = null;
    let closeGraceTimer: number | null = null;

    const clearTimers = () => {
      if (pollTimer !== null) {
        window.clearInterval(pollTimer);
        pollTimer = null;
      }
      if (closeGraceTimer !== null) {
        window.clearTimeout(closeGraceTimer);
        closeGraceTimer = null;
      }
    };

    const teardown = () => {
      window.removeEventListener('message', onMessage);
      clearTimers();
    };

    const closePopupIfOpen = () => {
      try {
        if (oauthPopupRef.current && !oauthPopupRef.current.closed) {
          oauthPopupRef.current.close();
        }
      } catch {
        // Ignore cross-origin close restrictions
      }
      oauthPopupRef.current = null;
    };

    const failOAuth = (message: string) => {
      if (settled) return;
      settled = true;
      teardown();
      oauthCleanupRef.current = null;
      pendingOAuthRef.current = null;
      AuthStorage.clearPendingOAuth();
      closePopupIfOpen();
      setOauthLoading(null);
      setErrorMessage(message);
    };

    const completeFromCallbackPayload = async (payload: {
      code?: unknown;
      state?: unknown;
      error?: unknown;
      errorDescription?: unknown;
    }) => {
      if (settled) return;
      settled = true;
      teardown();
      oauthCleanupRef.current = null;
      closePopupIfOpen();

      const validation = validateOAuthCallbackInput({
        code: typeof payload.code === 'string' ? payload.code : null,
        state: typeof payload.state === 'string' ? payload.state : null,
        error: typeof payload.error === 'string' ? payload.error : null,
        errorDescription:
          typeof payload.errorDescription === 'string' ? payload.errorDescription : null,
        pending: pendingOAuthRef.current,
      });

      pendingOAuthRef.current = null;
      AuthStorage.clearPendingOAuth();
      setFallbackAuthUrl(null);

      if (!validation.ok) {
        setOauthLoading(null);
        setErrorMessage(validation.error);
        return;
      }

      setOauthLoading(validation.provider);
      try {
        const tokenResult = await completeOAuthCodeLogin(validation.provider, {
          code: validation.code,
          redirectUri: validation.redirectUri,
        });
        clearSessionExpiredNotice();
        closeAuthDialog();
        showToast(
          tokenResult.mustChangePassword
            ? t('temp_password_change_required_toast')
            : t('signed_in_successfully'),
          'success',
        );
      } catch (err) {
        setErrorMessage(
          err instanceof AuthApiException ? err.message : t('oauth_failed'),
        );
      } finally {
        setOauthLoading(null);
      }
    };

    const onMessage = (event: MessageEvent) => {
      if (event.origin !== window.location.origin) return;
      if (oauthPopupRef.current && event.source !== oauthPopupRef.current) return;
      const data = event.data as {
        type?: unknown;
        code?: unknown;
        state?: unknown;
        error?: unknown;
        errorDescription?: unknown;
      } | null;
      if (!data || typeof data !== 'object') return;
      if (data.type === 'OAUTH_CALLBACK') {
        void completeFromCallbackPayload(data);
      }
    };

    window.addEventListener('message', onMessage);
    oauthCleanupRef.current = teardown;

    if (!preOpenedPopup || preOpenedPopup.closed) {
      // Keep the message listener & pending state alive so clicking the direct fallback link finishes sign-in
      clearTimers();
      oauthPopupRef.current = null;
      setOauthLoading(null);
      setFallbackAuthUrl({ provider, url: authNavigationUrl });
      setErrorMessage(t('oauth_popup_blocked'));
      return;
    }

    try {
      if (provider !== 'linkedin') {
        preOpenedPopup.location.replace(authNavigationUrl);
      }
      preOpenedPopup.focus();
    } catch {
      clearTimers();
      oauthPopupRef.current = null;
      setOauthLoading(null);
      setFallbackAuthUrl({ provider, url: authNavigationUrl });
      setErrorMessage(t('oauth_popup_blocked'));
      return;
    }

    pollTimer = window.setInterval(() => {
      if (settled) return;
      const currentPopup = oauthPopupRef.current;
      if (!currentPopup) return;
      let isClosed = false;
      try {
        isClosed = currentPopup.closed;
      } catch {
        isClosed = false;
      }
      if (!isClosed) return;

      clearTimers();
      // Give postMessage a short grace window when the callback closes the popup immediately
      closeGraceTimer = window.setTimeout(() => {
        if (!settled) {
          failOAuth(t('oauth_cancelled'));
        }
      }, 350);
    }, 400);
  };

  const handleTelegramSignIn = () => {
    if (isSubmitting || isResending || oauthLoading) return;
    cleanupOAuthListeners();
    setErrorMessage(null);
    setInfoMessage(null);
    setFallbackAuthUrl(null);
    setOauthLoading('telegram');

    const appOrigin = window.location.origin;
    const returnTo = `${appOrigin}${Env.telegramCallbackPath}`;
    const telegramAuthUrl = buildTelegramWidgetAuthUrl({
      botId: Env.telegramBotId,
      origin: appOrigin,
      returnTo,
      lang: language,
    });

    const width = 550;
    const height = 470;
    const left = Math.max(0, Math.round(window.screenX + (window.outerWidth - width) / 2));
    const top = Math.max(0, Math.round(window.screenY + (window.outerHeight - height) / 2));
    const features = `popup=yes,width=${width},height=${height},left=${left},top=${top},scrollbars=yes,resizable=yes,status=no,location=no`;

    const popup = window.open(telegramAuthUrl, 'release_today_telegram_oauth', features);
    oauthPopupRef.current = popup;

    let settled = false;
    let pollTimer: number | null = null;
    let closeGraceTimer: number | null = null;

    const clearTimers = () => {
      if (pollTimer !== null) {
        window.clearInterval(pollTimer);
        pollTimer = null;
      }
      if (closeGraceTimer !== null) {
        window.clearTimeout(closeGraceTimer);
        closeGraceTimer = null;
      }
    };

    const closePopupIfOpen = () => {
      try {
        if (oauthPopupRef.current && !oauthPopupRef.current.closed) {
          oauthPopupRef.current.close();
        }
      } catch {
        // Ignore cross-origin close restrictions
      }
      oauthPopupRef.current = null;
    };

    const teardown = () => {
      window.removeEventListener('message', onMessage);
      clearTimers();
    };

    const onMessage = (event: MessageEvent) => {
      if (oauthPopupRef.current && event.source && event.source !== oauthPopupRef.current) {
        return;
      }
      const parsed = parseTelegramOAuthPostMessage(event.origin, event.data, appOrigin);
      if (parsed.status === 'ignore') return;

      settled = true;
      teardown();
      oauthCleanupRef.current = null;
      closePopupIfOpen();

      if (parsed.status === 'cancelled') {
        setOauthLoading(null);
        return;
      }

      void handleTelegramWidgetAuth(parsed.user);
    };

    window.addEventListener('message', onMessage);
    oauthCleanupRef.current = teardown;

    if (!popup || popup.closed) {
      clearTimers();
      oauthPopupRef.current = null;
      if (!isEmbeddedInIframe()) {
        teardown();
        oauthCleanupRef.current = null;
        setOauthLoading(null);
        window.location.assign(telegramAuthUrl);
        return;
      }
      // Keep the listener active in case the user completes login via the fallback tab
      setOauthLoading(null);
      setFallbackAuthUrl({ provider: 'telegram', url: telegramAuthUrl });
      setErrorMessage(t('oauth_popup_blocked'));
      return;
    }

    try {
      popup.focus();
    } catch {
      // Ignore focus restrictions
    }

    pollTimer = window.setInterval(() => {
      if (settled) return;
      const currentPopup = oauthPopupRef.current;
      if (!currentPopup) return;
      let isClosed = false;
      try {
        isClosed = currentPopup.closed;
      } catch {
        isClosed = false;
      }
      if (!isClosed) return;

      clearTimers();
      closeGraceTimer = window.setTimeout(() => {
        if (settled) return;
        settled = true;
        teardown();
        oauthCleanupRef.current = null;
        oauthPopupRef.current = null;
        setOauthLoading(null);
      }, 400);
    }, 300);
  };

  const handleSignIn = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!validateCredentials(false)) return;
    setIsSubmitting(true);
    setErrorMessage(null);
    setInfoMessage(null);
    try {
      const result = await loginWithEmail(email.trim(), password);
      clearSessionExpiredNotice();
      closeAuthDialog();
      showToast(
        result.mustChangePassword
          ? t('temp_password_change_required_toast')
          : t('signed_in_successfully'),
      );
    } catch (err) {
      if (err instanceof AuthApiException) {
        setErrorMessage(err.message);
      } else {
        setErrorMessage(t('error_unable_sign_in'));
      }
    } finally {
      setIsSubmitting(false);
    }
  };

  const currentOtp = otpDigits.join('');

  const handleVerifyCode = async (e?: React.FormEvent) => {
    e?.preventDefault();
    const trimmedEmail = email.trim();
    if (!trimmedEmail || !isValidEmail(trimmedEmail)) {
      setErrorMessage(t('error_provide_valid_email'));
      return;
    }
    if (currentOtp.length < OTP_LENGTH) {
      setErrorMessage(t('error_full_otp'));
      return;
    }

    setIsSubmitting(true);
    setErrorMessage(null);
    setInfoMessage(null);
    try {
      const result = await verifyEmailOtp(trimmedEmail, currentOtp, password || undefined);
      if (result.signedIn) {
        closeAuthDialog();
        showToast(result.message || t('email_verified'));
      } else {
        switchMode('signIn', result.message || t('email_verified_please_sign_in'));
      }
    } catch (err) {
      if (err instanceof AuthApiException) {
        setErrorMessage(err.message);
      } else {
        setErrorMessage(t('error_failed_verify'));
      }
    } finally {
      setIsSubmitting(false);
    }
  };

  const handleResendCode = async () => {
    if (resendSeconds > 0 || isResending) return;
    const trimmedEmail = email.trim();
    if (!trimmedEmail || !isValidEmail(trimmedEmail)) {
      setErrorMessage(t('error_provide_valid_email'));
      return;
    }
    setIsResending(true);
    setErrorMessage(null);
    setInfoMessage(null);
    try {
      const msg = await resendVerificationOtp(trimmedEmail);
      setOtpDigits(Array(OTP_LENGTH).fill(''));
      startResendCooldown();
      setInfoMessage(msg);
      otpInputRefs.current[0]?.focus();
    } catch (err) {
      if (err instanceof AuthApiException) {
        setErrorMessage(err.message);
      } else {
        setErrorMessage(t('error_could_not_resend'));
      }
    } finally {
      setIsResending(false);
    }
  };

  const handleOtpChange = (index: number, rawValue: string) => {
    const digitsOnly = rawValue.replace(/[^0-9]/g, '');
    if (digitsOnly.length > 1) {
      const next = Array(OTP_LENGTH).fill('');
      for (let i = 0; i < OTP_LENGTH; i++) {
        next[i] = digitsOnly[i] ?? '';
      }
      setOtpDigits(next);
      setErrorMessage(null);
      const targetIdx = Math.min(digitsOnly.length - 1, OTP_LENGTH - 1);
      otpInputRefs.current[targetIdx]?.focus();
      return;
    }

    const next = [...otpDigits];
    next[index] = digitsOnly;
    setOtpDigits(next);
    setErrorMessage(null);
    if (digitsOnly && index < OTP_LENGTH - 1) {
      otpInputRefs.current[index + 1]?.focus();
    }
  };

  const handleOtpKeyDown = (index: number, e: React.KeyboardEvent<HTMLInputElement>) => {
    if (e.key === 'Backspace' && !otpDigits[index] && index > 0) {
      const next = [...otpDigits];
      next[index - 1] = '';
      setOtpDigits(next);
      otpInputRefs.current[index - 1]?.focus();
    } else if (e.key === 'Enter' && currentOtp.length === OTP_LENGTH) {
      handleVerifyCode();
    }
  };

  const isSignUp = mode === 'signUp';
  const hasValidEmail = email.trim().length > 0 && isValidEmail(email);
  const busy = isSubmitting || oauthLoading !== null;

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center bg-black/45 p-4 backdrop-blur-[1px]"
      onMouseDown={(e) => {
        if (e.target === e.currentTarget && !busy && !isResending) {
          handleClose();
        }
      }}
    >
      <div
        role="dialog"
        aria-modal="true"
        className="w-full max-w-[440px] max-h-[90vh] overflow-y-auto rounded-[20px] border border-[var(--color-line)] bg-[var(--color-surface)] p-5 sm:p-7 shadow-2xl"
      >
        {mode === 'verifyCode' ? (
          <form onSubmit={handleVerifyCode} className="flex flex-col">
            <div className="flex items-center gap-1">
              <button
                type="button"
                title={t('back')}
                disabled={isSubmitting || isResending}
                onClick={() => switchMode(previousMode)}
                className="rounded-lg p-1.5 text-[var(--color-muted)] hover:bg-[var(--color-field)] cursor-pointer disabled:opacity-50"
              >
                <ArrowLeft className="h-5 w-5" />
              </button>
              <h2 className="flex-1 text-xl font-bold text-[var(--color-ink)]">
                {t('verify_email')}
              </h2>
              <button
                type="button"
                title={t('close')}
                onClick={handleClose}
                className="rounded-lg p-1.5 text-[var(--color-muted)] hover:bg-[var(--color-field)] cursor-pointer"
              >
                <X className="h-5 w-5" />
              </button>
            </div>

            <p className="mt-2 text-sm text-[var(--color-muted)]">
              {hasValidEmail
                ? t('enter_otp', { email: maskEmail(email) })
                : t('verify_email_no_email')}
            </p>

            <div className="mt-4 space-y-3">
              {errorMessage && <StatusBanner message={errorMessage} isError />}
              {infoMessage && <StatusBanner message={infoMessage} isError={false} />}
            </div>

            {!hasValidEmail && (
              <div className="mt-4">
                <label className="mb-1 block text-xs font-medium text-[var(--color-muted)]">
                  {t('email_address')}
                </label>
                <div className="relative">
                  <Mail className="pointer-events-none absolute left-3.5 top-1/2 h-[18px] w-[18px] -translate-y-1/2 text-[var(--color-muted)]" />
                  <input
                    type="email"
                    value={email}
                    disabled={isSubmitting || isResending}
                    onChange={(e) => setEmail(e.target.value)}
                    placeholder={t('hint_email')}
                    className="w-full rounded-[10px] border border-[var(--color-line)] bg-[var(--color-field)] py-3 pl-10 pr-4 text-sm text-[var(--color-ink)] placeholder:text-[var(--color-muted)] focus:border-[var(--color-accent)] focus:outline-none"
                  />
                </div>
              </div>
            )}

            <div className="mt-5 grid grid-cols-6 gap-1.5 sm:gap-2">
              {otpDigits.map((digit, index) => (
                <input
                  key={index}
                  ref={(el) => {
                    otpInputRefs.current[index] = el;
                  }}
                  type="text"
                  inputMode="numeric"
                  maxLength={6}
                  disabled={isSubmitting}
                  value={digit}
                  onChange={(e) => handleOtpChange(index, e.target.value)}
                  onKeyDown={(e) => handleOtpKeyDown(index, e)}
                  className={`h-12 sm:h-[54px] w-full min-w-0 rounded-[10px] border bg-[var(--color-field)] text-center text-lg sm:text-xl font-bold text-[var(--color-ink)] focus:border-2 focus:border-[var(--color-accent)] focus:outline-none ${
                    digit ? 'border-[var(--color-ink)]' : 'border-[var(--color-line)]'
                  }`}
                />
              ))}
            </div>

            <button
              type="submit"
              disabled={isSubmitting || currentOtp.length < OTP_LENGTH}
              className="mt-6 flex h-[46px] items-center justify-center rounded-full bg-[var(--color-ink)] text-[15px] font-semibold text-[var(--color-surface)] transition-opacity hover:opacity-90 disabled:opacity-40 cursor-pointer"
            >
              {isSubmitting ? (
                <span className="h-5 w-5 animate-spin rounded-full border-2 border-[var(--color-surface)] border-t-transparent" />
              ) : (
                t('verify_code')
              )}
            </button>

            <div className="mt-4 flex items-center justify-center gap-1.5 text-sm">
              <span className="text-[var(--color-muted)]">{t('didnt_receive_code')}</span>
              {resendSeconds > 0 ? (
                <span className="font-semibold text-[var(--color-muted)] tabular-nums">
                  {t('resend_in', { seconds: resendSeconds })}
                </span>
              ) : (
                <button
                  type="button"
                  disabled={isResending || isSubmitting}
                  onClick={handleResendCode}
                  className="font-bold text-[var(--color-badge)] hover:underline cursor-pointer disabled:opacity-50"
                >
                  {isResending ? '...' : t('resend_code')}
                </button>
              )}
            </div>
          </form>
        ) : (
          <form onSubmit={isSignUp ? handleSignUp : handleSignIn} className="flex flex-col">
            <div className="flex items-start justify-between gap-2">
              <h2 className="text-2xl font-bold text-[var(--color-ink)]">
                {isSignUp ? t('create_an_account') : t('sign_in_title')}
              </h2>
              <button
                type="button"
                title={t('close')}
                onClick={handleClose}
                className="rounded-lg p-1.5 text-[var(--color-muted)] hover:bg-[var(--color-field)] cursor-pointer"
              >
                <X className="h-5 w-5" />
              </button>
            </div>

            <p className="mt-1 text-sm text-[var(--color-muted)]">
              {isSignUp ? t('sign_up_desc') : t('welcome_back')}
            </p>

            {(errorMessage || infoMessage || fallbackAuthUrl) && (
              <div className="mt-4 space-y-2">
                {errorMessage && <StatusBanner message={errorMessage} isError />}
                {infoMessage && <StatusBanner message={infoMessage} isError={false} />}
                {fallbackAuthUrl && (
                  <a
                    href={fallbackAuthUrl.url}
                    target="_blank"
                    rel="opener"
                    className="flex items-center justify-center gap-2 rounded-[10px] border border-[var(--color-line)] bg-[var(--color-field)] px-3.5 py-2.5 text-sm font-semibold text-[var(--color-badge)] hover:opacity-90"
                  >
                    <span>
                      {fallbackAuthUrl.provider === 'google'
                        ? t('continue_with_google')
                        : fallbackAuthUrl.provider === 'linkedin'
                          ? t('continue_with_linkedin')
                          : t('continue_with_telegram')}
                    </span>
                    <ExternalLink className="h-4 w-4 shrink-0" />
                  </a>
                )}
              </div>
            )}

            <div className="mt-5 flex flex-col gap-2.5">
              <button
                type="button"
                disabled={busy}
                onClick={() => void handleOAuthCodeSignIn('google')}
                className="flex h-[44px] w-full items-center justify-center gap-2.5 rounded-[12px] border border-[var(--color-line)] bg-[var(--color-surface)] px-4 text-sm font-semibold text-[var(--color-ink)] transition-colors hover:bg-[var(--color-field)] disabled:opacity-55 cursor-pointer"
              >
                {oauthLoading === 'google' ? (
                  <span className="h-4 w-4 animate-spin rounded-full border-2 border-[var(--color-ink)] border-t-transparent" />
                ) : (
                  <GoogleBrandIcon />
                )}
                <span>{t('continue_with_google')}</span>
              </button>

              <button
                type="button"
                disabled={busy}
                onClick={() => void handleOAuthCodeSignIn('linkedin')}
                className="flex h-[44px] w-full items-center justify-center gap-2.5 rounded-[12px] border border-[var(--color-line)] bg-[var(--color-surface)] px-4 text-sm font-semibold text-[var(--color-ink)] transition-colors hover:bg-[var(--color-field)] disabled:opacity-55 cursor-pointer"
              >
                {oauthLoading === 'linkedin' ? (
                  <span className="h-4 w-4 animate-spin rounded-full border-2 border-[var(--color-ink)] border-t-transparent" />
                ) : (
                  <LinkedInBrandIcon />
                )}
                <span>{t('continue_with_linkedin')}</span>
              </button>

              <TelegramLoginWidget
                label={t('continue_with_telegram')}
                onClick={handleTelegramSignIn}
                disabled={busy}
                loading={oauthLoading === 'telegram'}
              />
            </div>

            <div className="my-4 flex items-center gap-3">
              <div className="h-px flex-1 bg-[var(--color-line)]" />
              <span className="text-[11.5px] font-medium uppercase tracking-wider text-[var(--color-muted)]">
                {t('or_continue_with_email')}
              </span>
              <div className="h-px flex-1 bg-[var(--color-line)]" />
            </div>

            <div className="space-y-3.5">
              <div>
                <label className="mb-1 block text-xs font-medium text-[var(--color-muted)]">
                  {t('email_address')}
                </label>
                <div className="relative">
                  <Mail className="pointer-events-none absolute left-3.5 top-1/2 h-[18px] w-[18px] -translate-y-1/2 text-[var(--color-muted)]" />
                  <input
                    type="email"
                    autoComplete="email"
                    disabled={busy}
                    value={email}
                    onChange={(e) => setEmail(e.target.value)}
                    placeholder={t('hint_email')}
                    className={`w-full rounded-[10px] border bg-[var(--color-field)] py-3 pl-10 pr-4 text-sm text-[var(--color-ink)] placeholder:text-[var(--color-muted)] focus:border-[var(--color-accent)] focus:outline-none ${
                      fieldErrors.email
                        ? 'border-[var(--color-danger)]'
                        : 'border-[var(--color-line)]'
                    }`}
                  />
                </div>
                {fieldErrors.email && (
                  <p className="mt-1 text-xs text-[var(--color-danger)]">{fieldErrors.email}</p>
                )}
              </div>

              <div>
                <label className="mb-1 block text-xs font-medium text-[var(--color-muted)]">
                  {t('password')}
                </label>
                <div className="relative">
                  <Lock className="pointer-events-none absolute left-3.5 top-1/2 h-[18px] w-[18px] -translate-y-1/2 text-[var(--color-muted)]" />
                  <input
                    type={obscurePassword ? 'password' : 'text'}
                    autoComplete={isSignUp ? 'new-password' : 'current-password'}
                    disabled={busy}
                    value={password}
                    onChange={(e) => setPassword(e.target.value)}
                    placeholder={
                      isSignUp ? t('hint_password_signup') : t('hint_password_signin')
                    }
                    className={`w-full rounded-[10px] border bg-[var(--color-field)] py-3 pl-10 pr-10 text-sm text-[var(--color-ink)] placeholder:text-[var(--color-muted)] focus:border-[var(--color-accent)] focus:outline-none ${
                      fieldErrors.password
                        ? 'border-[var(--color-danger)]'
                        : 'border-[var(--color-line)]'
                    }`}
                  />
                  <button
                    type="button"
                    title={obscurePassword ? t('show_password') : t('hide_password')}
                    onClick={() => setObscurePassword((v) => !v)}
                    className="absolute right-3 top-1/2 -translate-y-1/2 text-[var(--color-muted)] hover:text-[var(--color-ink)] cursor-pointer"
                  >
                    {obscurePassword ? (
                      <Eye className="h-[18px] w-[18px]" />
                    ) : (
                      <EyeOff className="h-[18px] w-[18px]" />
                    )}
                  </button>
                </div>
                {fieldErrors.password && (
                  <p className="mt-1 text-xs text-[var(--color-danger)]">
                    {fieldErrors.password}
                  </p>
                )}
              </div>

              {isSignUp && (
                <div>
                  <label className="mb-1 block text-xs font-medium text-[var(--color-muted)]">
                    {t('confirm_new_password_label')}
                  </label>
                  <div className="relative">
                    <RotateCcw className="pointer-events-none absolute left-3.5 top-1/2 h-[18px] w-[18px] -translate-y-1/2 text-[var(--color-muted)]" />
                    <input
                      type={obscureConfirm ? 'password' : 'text'}
                      autoComplete="new-password"
                      disabled={busy}
                      value={confirmPassword}
                      onChange={(e) => setConfirmPassword(e.target.value)}
                      placeholder={t('hint_confirm_password')}
                      className={`w-full rounded-[10px] border bg-[var(--color-field)] py-3 pl-10 pr-10 text-sm text-[var(--color-ink)] placeholder:text-[var(--color-muted)] focus:border-[var(--color-accent)] focus:outline-none ${
                        fieldErrors.confirm
                          ? 'border-[var(--color-danger)]'
                          : 'border-[var(--color-line)]'
                      }`}
                    />
                    <button
                      type="button"
                      title={obscureConfirm ? t('show_password') : t('hide_password')}
                      onClick={() => setObscureConfirm((v) => !v)}
                      className="absolute right-3 top-1/2 -translate-y-1/2 text-[var(--color-muted)] hover:text-[var(--color-ink)] cursor-pointer"
                    >
                      {obscureConfirm ? (
                        <Eye className="h-[18px] w-[18px]" />
                      ) : (
                        <EyeOff className="h-[18px] w-[18px]" />
                      )}
                    </button>
                  </div>
                  {fieldErrors.confirm && (
                    <p className="mt-1 text-xs text-[var(--color-danger)]">
                      {fieldErrors.confirm}
                    </p>
                  )}
                </div>
              )}
            </div>

            <button
              type="submit"
              disabled={busy}
              className="mt-5 flex h-[46px] items-center justify-center rounded-full bg-[var(--color-ink)] text-[15px] font-semibold text-[var(--color-surface)] transition-opacity hover:opacity-90 disabled:opacity-50 cursor-pointer"
            >
              {isSubmitting ? (
                <span className="h-5 w-5 animate-spin rounded-full border-2 border-[var(--color-surface)] border-t-transparent" />
              ) : isSignUp ? (
                t('sign_up')
              ) : (
                t('sign_in')
              )}
            </button>

            {isSignUp && (
              <div className="mt-2.5 flex justify-end">
                <button
                  type="button"
                  disabled={busy}
                  onClick={() => switchMode('verifyCode')}
                  className="text-[13px] font-medium text-[var(--color-badge)] hover:underline cursor-pointer"
                >
                  {t('have_verification_code')}
                </button>
              </div>
            )}

            <div className="mt-5 flex items-center justify-center gap-1.5 text-sm">
              <span className="text-[var(--color-ink)]">
                {isSignUp ? t('already_have_account') : t('dont_have_account')}
              </span>
              <button
                type="button"
                disabled={busy}
                onClick={() => switchMode(isSignUp ? 'signIn' : 'signUp')}
                className="font-bold text-[var(--color-badge)] hover:underline cursor-pointer"
              >
                {isSignUp ? t('sign_in') : t('sign_up')}
              </button>
            </div>
          </form>
        )}
      </div>
    </div>
  );
}
