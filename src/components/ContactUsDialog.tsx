import React, { useEffect, useState } from 'react';
import { FileText, Loader2, Mail, Send, User, X } from 'lucide-react';
import { useApp } from '../context/AppContext';
import { Env } from '../core/env';
import { ApiException, ContactRepository } from '../services/repositories';
import {
  buildContactPayload,
  CONTACT_FIELD_LIMITS,
  type ContactFieldErrors,
  validateContactForm,
} from '../utils/contactUtils';

export function ContactUsDialog() {
  const { contactDialogOpen, closeContactDialog, showToast, t, user } = useApp();

  const [name, setName] = useState('');
  const [email, setEmail] = useState('');
  const [subject, setSubject] = useState('');
  const [message, setMessage] = useState('');
  const [submitting, setSubmitting] = useState(false);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);
  const [fieldErrors, setFieldErrors] = useState<ContactFieldErrors>({});

  useEffect(() => {
    if (contactDialogOpen) {
      setName(user?.name?.trim() || '');
      setEmail(user?.email?.trim() || '');
      setSubject('');
      setMessage('');
      setSubmitting(false);
      setErrorMessage(null);
      setFieldErrors({});
    }
  }, [contactDialogOpen, user?.name, user?.email]);

  useEffect(() => {
    if (!contactDialogOpen) return;
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape' && !submitting) {
        closeContactDialog();
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [contactDialogOpen, submitting, closeContactDialog]);

  if (!contactDialogOpen) return null;

  const clearFieldError = (field: keyof ContactFieldErrors) => {
    setFieldErrors((prev) => {
      if (!prev[field]) return prev;
      const next = { ...prev };
      delete next[field];
      return next;
    });
    if (errorMessage) setErrorMessage(null);
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (submitting) return;

    const errors = validateContactForm({ name, email, subject, message });
    setFieldErrors(errors);
    if (Object.keys(errors).length > 0) return;

    setSubmitting(true);
    setErrorMessage(null);

    try {
      const payload = buildContactPayload({ name, email, subject, message });
      await ContactRepository.submit(payload);
      closeContactDialog();
      showToast(t('contact_sent_success'));
    } catch (err) {
      const msg =
        err instanceof ApiException && err.message.trim().length > 0
          ? err.message
          : t('contact_send_failed');
      setErrorMessage(msg);
    } finally {
      setSubmitting(false);
    }
  };

  const openSocial = (rawUrl: string) => {
    try {
      const uri = new URL(rawUrl);
      if (uri.protocol !== 'https:') return;
      const win = window.open(uri.toString(), '_blank', 'noopener,noreferrer');
      if (!win) {
        showToast(t('could_not_open_link'));
      }
    } catch {
      showToast(t('could_not_open_link'));
    }
  };

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center bg-black/45 p-4 backdrop-blur-[1px]"
      onMouseDown={(e) => {
        if (e.target === e.currentTarget && !submitting) {
          closeContactDialog();
        }
      }}
    >
      <div
        role="dialog"
        aria-modal="true"
        aria-labelledby="contact-us-dialog-title"
        className="w-full max-w-[480px] max-h-[90vh] overflow-y-auto rounded-2xl border border-[var(--color-line)] bg-[var(--color-surface)] p-5 sm:p-7 shadow-2xl"
      >
        <form onSubmit={handleSubmit} noValidate className="flex flex-col">
          <div className="flex items-start justify-between gap-2">
            <h2
              id="contact-us-dialog-title"
              className="text-2xl font-bold text-[var(--color-ink)]"
            >
              {t('contact_us')}
            </h2>
            <button
              type="button"
              title={t('close')}
              aria-label={t('close')}
              disabled={submitting}
              onClick={closeContactDialog}
              className="rounded-lg p-1.5 text-[var(--color-muted)] hover:bg-[var(--color-field)] disabled:opacity-50 cursor-pointer"
            >
              <X className="h-5 w-5" />
            </button>
          </div>

          <p className="mt-1 text-sm text-[var(--color-muted)]">
            {t('contact_us_subtitle')}
          </p>

          {errorMessage && (
            <div
              role="alert"
              className="mt-4 rounded-lg border p-3 text-[13px]"
              style={{
                backgroundColor: 'color-mix(in srgb, var(--color-danger) 8%, transparent)',
                borderColor: 'color-mix(in srgb, var(--color-danger) 35%, transparent)',
                color: 'var(--color-danger)',
              }}
            >
              {errorMessage}
            </div>
          )}

          <div className="mt-5 space-y-3.5">
            <div>
              <label
                htmlFor="contact-username"
                className="mb-1 block text-xs font-medium text-[var(--color-muted)]"
              >
                {t('your_name')}
              </label>
              <div className="relative">
                <User className="pointer-events-none absolute left-3.5 top-1/2 h-[18px] w-[18px] -translate-y-1/2 text-[var(--color-muted)]" />
                <input
                  id="contact-username"
                  name="username"
                  type="text"
                  maxLength={CONTACT_FIELD_LIMITS.usernameMax}
                  disabled={submitting}
                  value={name}
                  onChange={(e) => {
                    setName(e.target.value);
                    clearFieldError('name');
                  }}
                  placeholder={t('your_name_hint')}
                  aria-invalid={Boolean(fieldErrors.name)}
                  className="w-full rounded-[10px] border border-[var(--color-line)] bg-[var(--color-field)] py-3 pl-10 pr-4 text-sm text-[var(--color-ink)] placeholder:text-[var(--color-muted)] focus:border-[var(--color-accent)] focus:outline-none disabled:opacity-60"
                />
              </div>
              {fieldErrors.name && (
                <p className="mt-1 text-xs text-[var(--color-danger)]">{t(fieldErrors.name)}</p>
              )}
            </div>

            <div>
              <label
                htmlFor="contact-email"
                className="mb-1 block text-xs font-medium text-[var(--color-muted)]"
              >
                {t('email_address')}
              </label>
              <div className="relative">
                <Mail className="pointer-events-none absolute left-3.5 top-1/2 h-[18px] w-[18px] -translate-y-1/2 text-[var(--color-muted)]" />
                <input
                  id="contact-email"
                  name="email"
                  type="email"
                  disabled={submitting}
                  value={email}
                  onChange={(e) => {
                    setEmail(e.target.value);
                    clearFieldError('email');
                  }}
                  placeholder={t('hint_email')}
                  aria-invalid={Boolean(fieldErrors.email)}
                  className="w-full rounded-[10px] border border-[var(--color-line)] bg-[var(--color-field)] py-3 pl-10 pr-4 text-sm text-[var(--color-ink)] placeholder:text-[var(--color-muted)] focus:border-[var(--color-accent)] focus:outline-none disabled:opacity-60"
                />
              </div>
              {fieldErrors.email && (
                <p className="mt-1 text-xs text-[var(--color-danger)]">{t(fieldErrors.email)}</p>
              )}
            </div>

            <div>
              <label
                htmlFor="contact-title"
                className="mb-1 block text-xs font-medium text-[var(--color-muted)]"
              >
                {t('subject_label')}
              </label>
              <div className="relative">
                <FileText className="pointer-events-none absolute left-3.5 top-1/2 h-[18px] w-[18px] -translate-y-1/2 text-[var(--color-muted)]" />
                <input
                  id="contact-title"
                  name="title"
                  type="text"
                  maxLength={CONTACT_FIELD_LIMITS.titleMax}
                  disabled={submitting}
                  value={subject}
                  onChange={(e) => {
                    setSubject(e.target.value);
                    clearFieldError('subject');
                  }}
                  placeholder={t('subject_hint')}
                  aria-invalid={Boolean(fieldErrors.subject)}
                  className="w-full rounded-[10px] border border-[var(--color-line)] bg-[var(--color-field)] py-3 pl-10 pr-4 text-sm text-[var(--color-ink)] placeholder:text-[var(--color-muted)] focus:border-[var(--color-accent)] focus:outline-none disabled:opacity-60"
                />
              </div>
              {fieldErrors.subject && (
                <p className="mt-1 text-xs text-[var(--color-danger)]">{t(fieldErrors.subject)}</p>
              )}
            </div>

            <div>
              <div className="mb-1 flex items-center justify-between gap-2">
                <label
                  htmlFor="contact-message"
                  className="block text-xs font-medium text-[var(--color-muted)]"
                >
                  {t('message_label')}
                </label>
                {message.length > 0 && (
                  <span className="text-[11px] tabular-nums text-[var(--color-muted)]">
                    {message.trim().length} / {CONTACT_FIELD_LIMITS.messageMax}
                  </span>
                )}
              </div>
              <textarea
                id="contact-message"
                name="message"
                rows={4}
                maxLength={CONTACT_FIELD_LIMITS.messageMax}
                disabled={submitting}
                value={message}
                onChange={(e) => {
                  setMessage(e.target.value);
                  clearFieldError('message');
                }}
                placeholder={t('message_hint')}
                aria-invalid={Boolean(fieldErrors.message)}
                className="w-full rounded-[10px] border border-[var(--color-line)] bg-[var(--color-field)] p-3.5 text-sm text-[var(--color-ink)] placeholder:text-[var(--color-muted)] focus:border-[var(--color-accent)] focus:outline-none disabled:opacity-60"
              />
              {fieldErrors.message && (
                <p className="mt-1 text-xs text-[var(--color-danger)]">{t(fieldErrors.message)}</p>
              )}
            </div>
          </div>

          <button
            type="submit"
            disabled={submitting}
            className="mt-4 flex h-[46px] items-center justify-center gap-2 rounded-full bg-[var(--color-ink)] text-[15px] font-semibold text-[var(--color-surface)] transition-opacity hover:opacity-90 disabled:opacity-60 disabled:cursor-not-allowed cursor-pointer"
          >
            {submitting ? (
              <>
                <Loader2 className="h-[18px] w-[18px] animate-spin" />
                <span>{t('sending_message')}</span>
              </>
            ) : (
              <>
                <Send className="h-[18px] w-[18px]" />
                <span>{t('send_message')}</span>
              </>
            )}
          </button>

          <div className="mt-5 flex items-center gap-3">
            <div className="h-px flex-1 bg-[var(--color-line)]" />
            <span className="text-[11px] tracking-wider text-[var(--color-muted)]">
              {t('or_find_us_on')}
            </span>
            <div className="h-px flex-1 bg-[var(--color-line)]" />
          </div>

          <div className="mt-4 flex flex-wrap justify-center gap-3">
            <button
              type="button"
              onClick={() => openSocial(Env.telegramUrl)}
              className="inline-flex items-center gap-2 rounded-full border border-[var(--color-line)] px-4 py-2.5 text-sm text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer"
            >
              <span className="flex h-5 w-5 items-center justify-center rounded-full bg-[#229ED9] text-[11px] font-bold text-white">
                T
              </span>
              <span>Telegram</span>
            </button>

            <button
              type="button"
              onClick={() => openSocial(Env.facebookUrl)}
              className="inline-flex items-center gap-2 rounded-full border border-[var(--color-line)] px-4 py-2.5 text-sm text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer"
            >
              <span className="flex h-5 w-5 items-center justify-center rounded-full bg-[#1877F2] text-[12px] font-bold text-white">
                f
              </span>
              <span>Facebook</span>
            </button>

            <button
              type="button"
              onClick={() => openSocial(Env.linkedinUrl)}
              className="inline-flex items-center gap-2 rounded-full border border-[var(--color-line)] px-4 py-2.5 text-sm text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer"
            >
              <span className="flex h-5 w-5 items-center justify-center rounded bg-[#0A66C2] text-[11px] font-extrabold text-white">
                in
              </span>
              <span>LinkedIn</span>
            </button>
          </div>
        </form>
      </div>
    </div>
  );
}
