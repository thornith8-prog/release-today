import { useEffect } from 'react';
import { ExternalLink, X } from 'lucide-react';
import { useApp } from '../context/AppContext';
import type { PartnerItem } from '../types/models';
import { PartnerCircle, isValidPartnerUrl } from './PartnerCircle';

function formatDomain(rawUrl?: string): string {
  if (!rawUrl) return '';
  try {
    return new URL(rawUrl).hostname.replace(/^www\./i, '');
  } catch {
    return '';
  }
}

export function PartnerDetailDialog({
  partner,
  onClose,
}: {
  partner: PartnerItem | null;
  onClose: () => void;
}) {
  const { t } = useApp();

  useEffect(() => {
    if (!partner) return;
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        onClose();
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [partner, onClose]);

  if (!partner) return null;

  const hasValidUrl = isValidPartnerUrl(partner.url);
  const safeUrl = hasValidUrl ? partner.url!.trim() : '';
  const domain = hasValidUrl ? formatDomain(safeUrl) : '';
  const title = partner.name?.trim() || domain || 'Partner';
  const description = partner.description?.trim();

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center bg-black/45 p-4 backdrop-blur-[1px]"
      onMouseDown={(e) => {
        if (e.target === e.currentTarget) {
          onClose();
        }
      }}
    >
      <div
        role="dialog"
        aria-modal="true"
        aria-labelledby="partner-detail-dialog-title"
        className="w-full max-w-[500px] max-h-[88vh] overflow-y-auto rounded-2xl border border-[var(--color-line)] bg-[var(--color-surface)] p-5 sm:p-6 shadow-2xl"
      >
        <div className="flex items-start gap-3.5">
          <PartnerCircle partner={partner} size={60} interactive={false} />
          <div className="min-w-0 flex-1 pt-0.5">
            <p className="text-[11px] font-semibold uppercase tracking-wider text-[var(--color-badge)]">
              {t('truth_by_partner')}
            </p>
            <h2
              id="partner-detail-dialog-title"
              className="mt-0.5 text-lg sm:text-xl font-bold leading-snug text-[var(--color-ink)] break-words"
            >
              {title}
            </h2>
            {domain && (
              <p className="mt-0.5 text-xs text-[var(--color-muted)] truncate">
                {domain}
              </p>
            )}
          </div>
          <button
            type="button"
            title={t('close')}
            aria-label={t('close')}
            onClick={onClose}
            className="shrink-0 rounded-lg p-1.5 text-[var(--color-muted)] hover:bg-[var(--color-field)] cursor-pointer"
          >
            <X className="h-5 w-5" />
          </button>
        </div>

        <div className="my-4 h-px bg-[var(--color-line)]" />

        <div className="rounded-xl border border-[var(--color-line)] bg-[var(--color-card)] p-4">
          <p className="text-sm leading-relaxed text-[var(--color-ink)] whitespace-pre-line break-words">
            {description || t('no_partner_description')}
          </p>
        </div>

        <div className="mt-5 flex flex-wrap items-center justify-end gap-2.5">
          <button
            type="button"
            onClick={onClose}
            className="rounded-xl border border-[var(--color-line)] bg-[var(--color-card)] px-4 py-2 text-sm font-medium text-[var(--color-ink)] hover:bg-[var(--color-field)] transition-colors cursor-pointer"
          >
            {t('close')}
          </button>
          {hasValidUrl && (
            <a
              href={safeUrl}
              target="_blank"
              rel="noopener noreferrer"
              className="inline-flex items-center gap-1.5 rounded-xl bg-[var(--color-accent)] px-4 py-2 text-sm font-semibold text-white hover:opacity-90 transition-opacity"
            >
              <span>{t('visit_website')}</span>
              <ExternalLink className="h-4 w-4 shrink-0" />
            </a>
          )}
        </div>
      </div>
    </div>
  );
}
