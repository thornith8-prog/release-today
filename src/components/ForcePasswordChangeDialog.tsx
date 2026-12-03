import React, { useEffect, useRef, useState } from 'react';
import {
  AlertCircle,
  Check,
  Eye,
  EyeOff,
  KeyRound,
  Lock,
  LogOut,
  RotateCcw,
  ShieldCheck,
} from 'lucide-react';
import { useApp } from '../context/AppContext';
import { AuthApiException } from '../services/repositories';
import {
  getPasswordStrength,
  validateSetNewPasswordForm,
} from '../utils/authFlowUtils';

export function ForcePasswordChangeDialog() {
  const {
    user,
    mustChangePassword,
    pendingTempPassword,
    completeForcedPasswordChange,
    logout,
    openAuthDialog,
    showToast,
    t,
  } = useApp();

  const [currentPassword, setCurrentPassword] = useState('');
  const [newPassword, setNewPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [showCurrent, setShowCurrent] = useState(false);
  const [showNew, setShowNew] = useState(false);
  const [showConfirm, setShowConfirm] = useState(false);
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);
  const [fieldErrors, setFieldErrors] = useState<{
    currentPassword?: string;
    newPassword?: string;
    confirmPassword?: string;
  }>({});

  const currentInputRef = useRef<HTMLInputElement | null>(null);
  const newInputRef = useRef<HTMLInputElement | null>(null);

  useEffect(() => {
    if (mustChangePassword && user) {
      setCurrentPassword(pendingTempPassword || '');
      setNewPassword('');
      setConfirmPassword('');
      setShowCurrent(false);
      setShowNew(false);
      setShowConfirm(false);
      setErrorMessage(null);
      setFieldErrors({});
      window.setTimeout(() => {
        if (pendingTempPassword) {
          newInputRef.current?.focus();
        } else {
          currentInputRef.current?.focus();
        }
      }, 60);
    } else {
      setCurrentPassword('');
      setNewPassword('');
      setConfirmPassword('');
      setErrorMessage(null);
      setFieldErrors({});
    }
  }, [mustChangePassword, pendingTempPassword, user]);

  if (!mustChangePassword || !user) return null;

  const strength = getPasswordStrength(newPassword, currentPassword);
  const strengthLabels = [
    '',
    t('password_strength_weak'),
    t('password_strength_fair'),
    t('password_strength_good'),
    t('password_strength_strong'),
  ];
  const strengthColors = [
    'bg-[var(--color-line)]',
    'bg-[var(--color-danger)]',
    'bg-amber-500',
    'bg-emerald-500',
    'bg-emerald-600',
  ];

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (isSubmitting) return;

    const rawErrors = validateSetNewPasswordForm({
      currentPassword,
      newPassword,
      confirmPassword,
    });

    const mappedErrors: {
      currentPassword?: string;
      newPassword?: string;
      confirmPassword?: string;
    } = {};

    if (rawErrors.currentPassword === 'required') {
      mappedErrors.currentPassword = t('please_enter_temp_password');
    }
    if (rawErrors.newPassword === 'required') {
      mappedErrors.newPassword = t('please_enter_new_password');
    } else if (rawErrors.newPassword === 'min_length') {
      mappedErrors.newPassword = t('password_min_length');
    } else if (rawErrors.newPassword === 'max_length') {
      mappedErrors.newPassword = t('password_max_length');
    } else if (rawErrors.newPassword === 'same_as_current') {
      mappedErrors.newPassword = t('new_password_must_differ');
    }
    if (rawErrors.confirmPassword === 'required') {
      mappedErrors.confirmPassword = t('please_confirm_password');
    } else if (rawErrors.confirmPassword === 'mismatch') {
      mappedErrors.confirmPassword = t('passwords_do_not_match');
    }

    setFieldErrors(mappedErrors);
    if (Object.keys(mappedErrors).length > 0) {
      setErrorMessage(null);
      return;
    }

    setIsSubmitting(true);
    setErrorMessage(null);
    try {
      await completeForcedPasswordChange(currentPassword, newPassword, confirmPassword);
      setCurrentPassword('');
      setNewPassword('');
      setConfirmPassword('');
      showToast(t('password_updated_unlocked'));
    } catch (err) {
      if (err instanceof AuthApiException) {
        if (err.statusCode === 401) {
          // Session expiration handler will clear tokens and reopen Sign In
          return;
        }
        setErrorMessage(err.message || t('force_password_update_failed'));
      } else {
        setErrorMessage(t('force_password_update_failed'));
      }
    } finally {
      setIsSubmitting(false);
    }
  };

  const handleSignOut = () => {
    setCurrentPassword('');
    setNewPassword('');
    setConfirmPassword('');
    logout();
    openAuthDialog('signIn');
  };

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center bg-black/55 p-4 backdrop-blur-[2px]"
      onKeyDown={(e) => {
        if (e.key === 'Escape') {
          e.preventDefault();
          e.stopPropagation();
        }
      }}
    >
      <div
        role="dialog"
        aria-modal="true"
        aria-labelledby="force-password-title"
        aria-describedby="force-password-desc"
        className="page-enter w-full max-w-[460px] max-h-[92vh] overflow-y-auto rounded-[20px] border border-[var(--color-line)] bg-[var(--color-surface)] p-5 sm:p-7 shadow-2xl"
      >
        <form onSubmit={handleSubmit} className="flex flex-col">
          {/* Header */}
          <div className="flex items-start gap-3.5">
            <div className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl bg-[var(--color-ink)] text-[var(--color-surface)]">
              <ShieldCheck className="h-5 w-5" />
            </div>
            <div className="min-w-0 flex-1">
              <h2
                id="force-password-title"
                className="text-xl font-bold tracking-tight text-[var(--color-ink)]"
              >
                {t('force_password_title')}
              </h2>
              <p className="mt-0.5 truncate text-xs text-[var(--color-muted)]">
                {user.email || user.name}
              </p>
            </div>
          </div>

          <p
            id="force-password-desc"
            className="mt-3 text-sm leading-relaxed text-[var(--color-muted)]"
          >
            {t('force_password_desc')}
          </p>

          {/* Error banner */}
          {errorMessage && (
            <div
              role="alert"
              className="mt-4 flex items-start gap-2 rounded-lg border px-3 py-2.5 text-[13px] leading-[1.35]"
              style={{
                backgroundColor:
                  'color-mix(in srgb, var(--color-danger) 8%, transparent)',
                borderColor:
                  'color-mix(in srgb, var(--color-danger) 35%, transparent)',
                color: 'var(--color-danger)',
              }}
            >
              <AlertCircle className="mt-0.5 h-[18px] w-[18px] shrink-0" />
              <span className="flex-1">{errorMessage}</span>
            </div>
          )}

          {/* Fields */}
          <div className="mt-5 space-y-4">
            {/* Current / temporary password */}
            <div>
              <label
                htmlFor="force-current-password"
                className="mb-1 block text-xs font-medium text-[var(--color-muted)]"
              >
                {t('temp_password_label')}
              </label>
              <div className="relative">
                <KeyRound className="pointer-events-none absolute left-3.5 top-1/2 h-[18px] w-[18px] -translate-y-1/2 text-[var(--color-muted)]" />
                <input
                  id="force-current-password"
                  ref={currentInputRef}
                  type={showCurrent ? 'text' : 'password'}
                  autoComplete="current-password"
                  disabled={isSubmitting}
                  value={currentPassword}
                  onChange={(e) => {
                    setCurrentPassword(e.target.value);
                    if (fieldErrors.currentPassword) {
                      setFieldErrors((prev) => ({ ...prev, currentPassword: undefined }));
                    }
                  }}
                  placeholder={t('temp_password_hint')}
                  className={`w-full rounded-[10px] border bg-[var(--color-field)] py-3 pl-10 pr-10 text-sm text-[var(--color-ink)] placeholder:text-[var(--color-muted)] focus:border-[var(--color-accent)] focus:outline-none ${
                    fieldErrors.currentPassword
                      ? 'border-[var(--color-danger)]'
                      : 'border-[var(--color-line)]'
                  }`}
                />
                <button
                  type="button"
                  title={showCurrent ? t('hide_password') : t('show_password')}
                  aria-label={showCurrent ? t('hide_password') : t('show_password')}
                  onClick={() => setShowCurrent((v) => !v)}
                  className="absolute right-3 top-1/2 -translate-y-1/2 text-[var(--color-muted)] hover:text-[var(--color-ink)] cursor-pointer"
                >
                  {showCurrent ? (
                    <EyeOff className="h-[18px] w-[18px]" />
                  ) : (
                    <Eye className="h-[18px] w-[18px]" />
                  )}
                </button>
              </div>
              {pendingTempPassword && !fieldErrors.currentPassword && (
                <p className="mt-1 text-[11px] text-[var(--color-muted)]">
                  {t('temp_password_prefilled_note')}
                </p>
              )}
              {fieldErrors.currentPassword && (
                <p className="mt-1 text-xs text-[var(--color-danger)]">
                  {fieldErrors.currentPassword}
                </p>
              )}
            </div>

            {/* New password */}
            <div>
              <div className="mb-1 flex items-center justify-between gap-2">
                <label
                  htmlFor="force-new-password"
                  className="text-xs font-medium text-[var(--color-muted)]"
                >
                  {t('new_password_label')}
                </label>
                {strength.score > 0 && (
                  <span className="text-[11px] font-semibold text-[var(--color-muted)]">
                    {strengthLabels[strength.score]}
                  </span>
                )}
              </div>
              <div className="relative">
                <Lock className="pointer-events-none absolute left-3.5 top-1/2 h-[18px] w-[18px] -translate-y-1/2 text-[var(--color-muted)]" />
                <input
                  id="force-new-password"
                  ref={newInputRef}
                  type={showNew ? 'text' : 'password'}
                  autoComplete="new-password"
                  disabled={isSubmitting}
                  value={newPassword}
                  onChange={(e) => {
                    setNewPassword(e.target.value);
                    if (fieldErrors.newPassword) {
                      setFieldErrors((prev) => ({ ...prev, newPassword: undefined }));
                    }
                  }}
                  placeholder={t('new_password_hint')}
                  className={`w-full rounded-[10px] border bg-[var(--color-field)] py-3 pl-10 pr-10 text-sm text-[var(--color-ink)] placeholder:text-[var(--color-muted)] focus:border-[var(--color-accent)] focus:outline-none ${
                    fieldErrors.newPassword
                      ? 'border-[var(--color-danger)]'
                      : 'border-[var(--color-line)]'
                  }`}
                />
                <button
                  type="button"
                  title={showNew ? t('hide_password') : t('show_password')}
                  aria-label={showNew ? t('hide_password') : t('show_password')}
                  onClick={() => setShowNew((v) => !v)}
                  className="absolute right-3 top-1/2 -translate-y-1/2 text-[var(--color-muted)] hover:text-[var(--color-ink)] cursor-pointer"
                >
                  {showNew ? (
                    <EyeOff className="h-[18px] w-[18px]" />
                  ) : (
                    <Eye className="h-[18px] w-[18px]" />
                  )}
                </button>
              </div>

              {/* Strength meter & quiet requirement checks */}
              <div className="mt-2 grid grid-cols-4 gap-1.5" aria-hidden="true">
                {[1, 2, 3, 4].map((step) => (
                  <div
                    key={step}
                    className={`h-1 rounded-full transition-colors duration-200 ${
                      strength.score >= step
                        ? strengthColors[strength.score]
                        : 'bg-[var(--color-line)]'
                    }`}
                  />
                ))}
              </div>
              <ul className="mt-2 space-y-1 text-[12px] text-[var(--color-muted)]">
                <li className="flex items-center gap-1.5">
                  <Check
                    className={`h-3.5 w-3.5 shrink-0 ${
                      strength.minLength
                        ? 'text-emerald-600 dark:text-emerald-400'
                        : 'opacity-35'
                    }`}
                  />
                  <span>{t('password_rule_min_length')}</span>
                </li>
                <li className="flex items-center gap-1.5">
                  <Check
                    className={`h-3.5 w-3.5 shrink-0 ${
                      strength.differsFromCurrent
                        ? 'text-emerald-600 dark:text-emerald-400'
                        : 'opacity-35'
                    }`}
                  />
                  <span>{t('password_rule_different')}</span>
                </li>
                <li className="flex items-center gap-1.5">
                  <Check
                    className={`h-3.5 w-3.5 shrink-0 ${
                      strength.hasMixedCase && strength.hasNumber
                        ? 'text-emerald-600 dark:text-emerald-400'
                        : 'opacity-35'
                    }`}
                  />
                  <span>{t('password_rule_mix')}</span>
                </li>
              </ul>

              {fieldErrors.newPassword && (
                <p className="mt-1 text-xs text-[var(--color-danger)]">
                  {fieldErrors.newPassword}
                </p>
              )}
            </div>

            {/* Confirm new password */}
            <div>
              <label
                htmlFor="force-confirm-password"
                className="mb-1 block text-xs font-medium text-[var(--color-muted)]"
              >
                {t('confirm_new_password_label')}
              </label>
              <div className="relative">
                <RotateCcw className="pointer-events-none absolute left-3.5 top-1/2 h-[18px] w-[18px] -translate-y-1/2 text-[var(--color-muted)]" />
                <input
                  id="force-confirm-password"
                  type={showConfirm ? 'text' : 'password'}
                  autoComplete="new-password"
                  disabled={isSubmitting}
                  value={confirmPassword}
                  onChange={(e) => {
                    setConfirmPassword(e.target.value);
                    if (fieldErrors.confirmPassword) {
                      setFieldErrors((prev) => ({ ...prev, confirmPassword: undefined }));
                    }
                  }}
                  placeholder={t('hint_confirm_password')}
                  className={`w-full rounded-[10px] border bg-[var(--color-field)] py-3 pl-10 pr-10 text-sm text-[var(--color-ink)] placeholder:text-[var(--color-muted)] focus:border-[var(--color-accent)] focus:outline-none ${
                    fieldErrors.confirmPassword
                      ? 'border-[var(--color-danger)]'
                      : 'border-[var(--color-line)]'
                  }`}
                />
                <button
                  type="button"
                  title={showConfirm ? t('hide_password') : t('show_password')}
                  aria-label={showConfirm ? t('hide_password') : t('show_password')}
                  onClick={() => setShowConfirm((v) => !v)}
                  className="absolute right-3 top-1/2 -translate-y-1/2 text-[var(--color-muted)] hover:text-[var(--color-ink)] cursor-pointer"
                >
                  {showConfirm ? (
                    <EyeOff className="h-[18px] w-[18px]" />
                  ) : (
                    <Eye className="h-[18px] w-[18px]" />
                  )}
                </button>
              </div>
              {fieldErrors.confirmPassword && (
                <p className="mt-1 text-xs text-[var(--color-danger)]">
                  {fieldErrors.confirmPassword}
                </p>
              )}
            </div>
          </div>

          {/* Primary submit CTA */}
          <button
            type="submit"
            disabled={isSubmitting}
            className="mt-6 flex h-[46px] items-center justify-center rounded-full bg-[var(--color-ink)] text-[15px] font-semibold text-[var(--color-surface)] transition-opacity hover:opacity-90 disabled:opacity-50 cursor-pointer"
          >
            {isSubmitting ? (
              <span className="h-5 w-5 animate-spin rounded-full border-2 border-[var(--color-surface)] border-t-transparent" />
            ) : (
              t('force_password_submit')
            )}
          </button>

          {/* Secondary escape: Sign out */}
          <div className="mt-4 flex items-center justify-center border-t border-[var(--color-line)]/70 pt-4">
            <button
              type="button"
              disabled={isSubmitting}
              onClick={handleSignOut}
              className="inline-flex items-center gap-1.5 rounded-lg px-3 py-1.5 text-xs font-medium text-[var(--color-muted)] transition-colors hover:bg-[var(--color-field)] hover:text-[var(--color-ink)] cursor-pointer disabled:opacity-50"
            >
              <LogOut className="h-3.5 w-3.5" />
              <span>{t('force_password_sign_out')}</span>
            </button>
          </div>
        </form>
      </div>
    </div>
  );
}
