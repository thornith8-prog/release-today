import React, { useEffect, useState } from 'react';
import { FileText, Mail, Send, User, X } from 'lucide-react';
import { useApp } from '../context/AppContext';
import { Env } from '../core/env';

function isValidEmail(email: string): boolean {
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email.trim());
}

export function ContactUsDialog() {
  const { contactDialogOpen, closeContactDialog, showToast, t } = useApp();

  const [name, setName] = useState('');
  const [email, setEmail] = useState('');
  const [subject, setSubject] = useState('');
  const [message, setMessage] = useState('');
  const [errorMessage, setErrorMessage] = useState<string | null>(null);
  const [fieldErrors, setFieldErrors] = useState<{
    name?: string;
    email?: string;
    message?: string;
  }>({});

  useEffect(() => {
    if (contactDialogOpen) {
      setName('');
      setEmail('');
      setSubject('');
      setMessage('');
      setErrorMessage(null);
      setFieldErrors({});
    }
  }, [contactDialogOpen]);

  if (!contactDialogOpen) return null;

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    const errors: { name?: string; email?: string; message?: string } = {};
    if (!name.trim()) errors.name = t('please_enter_your_name');
    if (!email.trim()) {
      errors.email = t('please_enter_email');
    } else if (!isValidEmail(email)) {
      errors.email = t('please_enter_valid_email');
    }
    const trimmedMsg = message.trim();
    if (!trimmedMsg) {
      errors.message = t('please_enter_a_message');
    } else if (trimmedMsg.length < 10) {
      errors.message = t('message_min_length');
    }

    setFieldErrors(errors);
    if (Object.keys(errors).length > 0) return;

    const mailSubject = subject.trim() || `Release Today contact from ${name.trim()}`;
    const mailBody = `Name: ${name.trim()}\nEmail: ${email.trim()}\n\n${trimmedMsg}`;
    const mailtoUrl = `mailto:${encodeURIComponent(Env.contactEmail)}?subject=${encodeURIComponent(mailSubject)}&body=${encodeURIComponent(mailBody)}`;

    try {
      window.location.href = mailtoUrl;
      closeContactDialog();
      showToast(t('thanks_email_ready'));
    } catch {
      setErrorMessage(t('could_not_open_email_app', { email: Env.contactEmail }));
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
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/45 p-4 backdrop-blur-[1px]">
      <div
        role="dialog"
        aria-modal="true"
        className="w-full max-w-[480px] max-h-[90vh] overflow-y-auto rounded-2xl border border-[var(--color-line)] bg-[var(--color-surface)] p-5 sm:p-7 shadow-2xl"
      >
        <form onSubmit={handleSubmit} className="flex flex-col">
          <div className="flex items-start justify-between gap-2">
            <h2 className="text-2xl font-bold text-[var(--color-ink)]">
              {t('contact_us')}
            </h2>
            <button
              type="button"
              title={t('close')}
              onClick={closeContactDialog}
              className="rounded-lg p-1.5 text-[var(--color-muted)] hover:bg-[var(--color-field)] cursor-pointer"
            >
              <X className="h-5 w-5" />
            </button>
          </div>

          <p className="mt-1 text-sm text-[var(--color-muted)]">
            {t('contact_us_subtitle')}
          </p>

          {errorMessage && (
            <div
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
              <label className="mb-1 block text-xs font-medium text-[var(--color-muted)]">
                {t('your_name')}
              </label>
              <div className="relative">
                <User className="pointer-events-none absolute left-3.5 top-1/2 h-[18px] w-[18px] -translate-y-1/2 text-[var(--color-muted)]" />
                <input
                  type="text"
                  maxLength={80}
                  value={name}
                  onChange={(e) => setName(e.target.value)}
                  className="w-full rounded-[10px] border border-[var(--color-line)] bg-[var(--color-field)] py-3 pl-10 pr-4 text-sm text-[var(--color-ink)] focus:border-[var(--color-accent)] focus:outline-none"
                />
              </div>
              {fieldErrors.name && (
                <p className="mt-1 text-xs text-[var(--color-danger)]">{fieldErrors.name}</p>
              )}
            </div>

            <div>
              <label className="mb-1 block text-xs font-medium text-[var(--color-muted)]">
                {t('email_address')}
              </label>
              <div className="relative">
                <Mail className="pointer-events-none absolute left-3.5 top-1/2 h-[18px] w-[18px] -translate-y-1/2 text-[var(--color-muted)]" />
                <input
                  type="email"
                  value={email}
                  onChange={(e) => setEmail(e.target.value)}
                  placeholder={t('hint_email')}
                  className="w-full rounded-[10px] border border-[var(--color-line)] bg-[var(--color-field)] py-3 pl-10 pr-4 text-sm text-[var(--color-ink)] placeholder:text-[var(--color-muted)] focus:border-[var(--color-accent)] focus:outline-none"
                />
              </div>
              {fieldErrors.email && (
                <p className="mt-1 text-xs text-[var(--color-danger)]">{fieldErrors.email}</p>
              )}
            </div>

            <div>
              <label className="mb-1 block text-xs font-medium text-[var(--color-muted)]">
                {t('subject_optional')}
              </label>
              <div className="relative">
                <FileText className="pointer-events-none absolute left-3.5 top-1/2 h-[18px] w-[18px] -translate-y-1/2 text-[var(--color-muted)]" />
                <input
                  type="text"
                  maxLength={120}
                  value={subject}
                  onChange={(e) => setSubject(e.target.value)}
                  className="w-full rounded-[10px] border border-[var(--color-line)] bg-[var(--color-field)] py-3 pl-10 pr-4 text-sm text-[var(--color-ink)] focus:border-[var(--color-accent)] focus:outline-none"
                />
              </div>
            </div>

            <div>
              <label className="mb-1 block text-xs font-medium text-[var(--color-muted)]">
                {t('message_label')}
              </label>
              <textarea
                rows={4}
                maxLength={2000}
                value={message}
                onChange={(e) => setMessage(e.target.value)}
                placeholder={t('message_hint')}
                className="w-full rounded-[10px] border border-[var(--color-line)] bg-[var(--color-field)] p-3.5 text-sm text-[var(--color-ink)] placeholder:text-[var(--color-muted)] focus:border-[var(--color-accent)] focus:outline-none"
              />
              {fieldErrors.message && (
                <p className="mt-1 text-xs text-[var(--color-danger)]">{fieldErrors.message}</p>
              )}
            </div>
          </div>

          <button
            type="submit"
            className="mt-4 flex h-[46px] items-center justify-center gap-2 rounded-full bg-[var(--color-ink)] text-[15px] font-semibold text-[var(--color-surface)] transition-opacity hover:opacity-90 cursor-pointer"
          >
            <Send className="h-[18px] w-[18px]" />
            <span>{t('send_message')}</span>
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
