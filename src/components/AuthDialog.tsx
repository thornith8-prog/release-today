import React, { useEffect, useRef, useState } from 'react';
import {
  AlertCircle,
  ArrowLeft,
  CheckCircle2,
  Eye,
  EyeOff,
  Lock,
  Mail,
  RotateCcw,
  X,
} from 'lucide-react';
import { type AuthDialogMode, useApp } from '../context/AppContext';
import { AuthApiException } from '../services/repositories';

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
    authDialogOpen,
    authDialogMode,
    closeAuthDialog,
    sessionExpiredNotice,
    clearSessionExpiredNotice,
    loginWithEmail,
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
    }
    return () => {
      if (timerRef.current !== null) {
        window.clearInterval(timerRef.current);
        timerRef.current = null;
      }
    };
  }, [authDialogOpen, authDialogMode, sessionExpiredNotice]);

  useEffect(() => {
    if (!authDialogOpen) return;
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape' && !isSubmitting && !isResending) {
        clearSessionExpiredNotice();
        closeAuthDialog();
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [authDialogOpen, isSubmitting, isResending, clearSessionExpiredNotice, closeAuthDialog]);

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
    clearSessionExpiredNotice();
    closeAuthDialog();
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

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center bg-black/45 p-4 backdrop-blur-[1px]"
      onMouseDown={(e) => {
        if (e.target === e.currentTarget && !isSubmitting && !isResending) {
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

            {(errorMessage || infoMessage) && (
              <div className="mt-4 space-y-2">
                {errorMessage && <StatusBanner message={errorMessage} isError />}
                {infoMessage && <StatusBanner message={infoMessage} isError={false} />}
              </div>
            )}

            <div className="mt-5 space-y-3.5">
              <div>
                <label className="mb-1 block text-xs font-medium text-[var(--color-muted)]">
                  {t('email_address')}
                </label>
                <div className="relative">
                  <Mail className="pointer-events-none absolute left-3.5 top-1/2 h-[18px] w-[18px] -translate-y-1/2 text-[var(--color-muted)]" />
                  <input
                    type="email"
                    autoComplete="email"
                    disabled={isSubmitting}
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
                    disabled={isSubmitting}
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
                      disabled={isSubmitting}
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
              disabled={isSubmitting}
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
                  disabled={isSubmitting}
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
                disabled={isSubmitting}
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
