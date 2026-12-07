import { useEffect } from 'react';
import { createPortal } from 'react-dom';
import {
  AlertCircle,
  Loader2,
  Mic,
  SlidersHorizontal,
  X,
} from 'lucide-react';
import { useApp } from '../context/AppContext';

export type MicPermissionDialogState = 'prompt' | 'denied' | 'unsupported';

interface MicPermissionDialogProps {
  open: boolean;
  permissionState: MicPermissionDialogState;
  requesting: boolean;
  errorText?: string | null;
  onRequestPermission: () => void;
  onClose: () => void;
}

export function MicPermissionDialog({
  open,
  permissionState,
  requesting,
  errorText,
  onRequestPermission,
  onClose,
}: MicPermissionDialogProps) {
  const { t } = useApp();

  useEffect(() => {
    if (!open) return;
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape' && !requesting) {
        onClose();
      }
    };
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [open, requesting, onClose]);

  if (!open) return null;

  const isDenied = permissionState === 'denied';
  const isUnsupported = permissionState === 'unsupported';

  const modalContent = (
    <div
      role="dialog"
      aria-modal="true"
      aria-labelledby="mic-permission-dialog-title"
      data-testid="mic-permission-dialog"
      className="fixed inset-0 z-[9999] flex items-center justify-center p-4 bg-black/60"
      onClick={() => {
        if (!requesting) onClose();
      }}
    >
      <div
        className="w-full max-w-[460px] max-h-[90vh] overflow-y-auto rounded-2xl border border-[var(--color-line)] bg-[var(--color-surface)] text-[var(--color-ink)] shadow-2xl"
        onClick={(e) => e.stopPropagation()}
      >
        {/* Header */}
        <div className="flex items-start justify-between gap-3 px-5 pt-5 pb-4 border-b border-[var(--color-line)]">
          <div className="flex items-start gap-3">
            <div
              className={`flex h-10 w-10 shrink-0 items-center justify-center rounded-xl border ${
                isDenied
                  ? 'border-[var(--color-danger)]/30 bg-[var(--color-danger)]/10 text-[var(--color-danger)]'
                  : 'border-[var(--color-line)] bg-[var(--color-field)] text-[var(--color-ink)]'
              }`}
            >
              <Mic className="h-5 w-5" />
            </div>
            <div>
              <h2
                id="mic-permission-dialog-title"
                className="text-base font-bold tracking-tight text-[var(--color-ink)]"
              >
                {isDenied
                  ? t('meeting_mic_dialog_title_denied')
                  : t('meeting_mic_dialog_title')}
              </h2>
              <p className="mt-0.5 text-xs text-[var(--color-muted)] leading-relaxed">
                {t('meeting_mic_dialog_subtitle')}
              </p>
            </div>
          </div>

          <button
            type="button"
            onClick={onClose}
            disabled={requesting}
            aria-label={t('close')}
            className="inline-flex h-8 w-8 shrink-0 items-center justify-center rounded-lg text-[var(--color-muted)] hover:bg-[var(--color-field)] hover:text-[var(--color-ink)] transition-colors cursor-pointer disabled:opacity-40"
          >
            <X className="h-4 w-4" />
          </button>
        </div>

        {/* Body */}
        <div className="px-5 py-4 space-y-4">
          {isDenied || errorText ? (
            <div
              role="alert"
              className="flex items-start gap-2.5 rounded-xl border border-[var(--color-danger)]/30 bg-[var(--color-danger)]/5 px-3.5 py-2.5 text-xs leading-relaxed text-[var(--color-danger)]"
            >
              <AlertCircle className="h-4 w-4 shrink-0 mt-0.5" />
              <span>{errorText || t('meeting_mic_dialog_denied_banner')}</span>
            </div>
          ) : null}

          {/* Visual Guide: Where to Allow Microphone in Browser */}
          <div className="rounded-xl border border-[var(--color-line)] bg-[var(--color-field)] p-3.5 space-y-3">
            <p className="text-xs font-semibold text-[var(--color-ink)]">
              {t('meeting_mic_dialog_guide_heading')}
            </p>

            {/* Stylized Browser Address Bar Locator */}
            <div className="rounded-lg border border-[var(--color-line)] bg-[var(--color-surface)] p-2.5">
              <div className="flex items-center gap-2 rounded-md bg-[var(--color-field)] px-2.5 py-1.5 text-xs">
                <span className="relative inline-flex h-6 w-6 shrink-0 items-center justify-center rounded-md bg-[var(--color-accent)] text-[var(--color-on-accent)] shadow-sm">
                  <SlidersHorizontal className="h-3.5 w-3.5" />
                </span>
                <span className="truncate font-mono text-[11px] text-[var(--color-muted)]">
                  releasetoday.online/meeting
                </span>
              </div>
              <div className="mt-2 flex items-center justify-between gap-2 px-1 text-[11px]">
                <span className="font-medium text-[var(--color-ink)]">
                  ↑ {t('meeting_mic_dialog_address_bar_hint')}
                </span>
                <span className="inline-flex items-center gap-1 font-semibold text-[var(--color-ink)]">
                  <Mic className="h-3 w-3" />
                  <span>Allow</span>
                </span>
              </div>
            </div>

            {/* Numbered Step-by-Step Guide */}
            <ol className="space-y-2 text-xs text-[var(--color-muted)] leading-relaxed">
              <li className="flex items-start gap-2.5">
                <span className="inline-flex h-5 w-5 shrink-0 items-center justify-center rounded-full border border-[var(--color-line)] bg-[var(--color-surface)] text-[11px] font-semibold text-[var(--color-ink)] tabular-nums">
                  1
                </span>
                <span>{t('meeting_mic_dialog_step_1')}</span>
              </li>
              <li className="flex items-start gap-2.5">
                <span className="inline-flex h-5 w-5 shrink-0 items-center justify-center rounded-full border border-[var(--color-line)] bg-[var(--color-surface)] text-[11px] font-semibold text-[var(--color-ink)] tabular-nums">
                  2
                </span>
                <span>{t('meeting_mic_dialog_step_2')}</span>
              </li>
              <li className="flex items-start gap-2.5">
                <span className="inline-flex h-5 w-5 shrink-0 items-center justify-center rounded-full border border-[var(--color-line)] bg-[var(--color-surface)] text-[11px] font-semibold text-[var(--color-ink)] tabular-nums">
                  3
                </span>
                <span>{t('meeting_mic_dialog_step_3')}</span>
              </li>
            </ol>
          </div>
        </div>

        {/* Footer Actions */}
        <div className="flex items-center justify-end gap-2.5 px-5 py-3.5 border-t border-[var(--color-line)] bg-[var(--color-field)]/50">
          <button
            type="button"
            data-testid="mic-dismiss-btn"
            onClick={onClose}
            disabled={requesting}
            className="inline-flex h-10 items-center justify-center rounded-xl border border-[var(--color-line)] bg-[var(--color-surface)] px-4 text-sm font-medium text-[var(--color-ink)] hover:bg-[var(--color-field)] transition-colors cursor-pointer disabled:opacity-50"
          >
            {t('meeting_mic_dialog_later_btn')}
          </button>

          {!isUnsupported ? (
            <button
              type="button"
              data-testid="mic-allow-btn"
              onClick={onRequestPermission}
              disabled={requesting}
              className="inline-flex h-10 items-center justify-center gap-2 rounded-xl bg-[var(--color-accent)] px-4 text-sm font-semibold text-[var(--color-on-accent)] hover:opacity-90 active:scale-[0.98] transition-all cursor-pointer disabled:opacity-70"
            >
              {requesting ? (
                <>
                  <Loader2 className="h-4 w-4 animate-spin shrink-0" />
                  <span>{t('meeting_mic_dialog_requesting_btn')}</span>
                </>
              ) : (
                <>
                  <Mic className="h-4 w-4 shrink-0" />
                  <span>
                    {isDenied
                      ? t('meeting_mic_dialog_retry_btn')
                      : t('meeting_mic_dialog_allow_btn')}
                  </span>
                </>
              )}
            </button>
          ) : null}
        </div>
      </div>
    </div>
  );

  return typeof document !== 'undefined'
    ? createPortal(modalContent, document.body)
    : modalContent;
}
