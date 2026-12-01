import { RefreshCw, AlertCircle } from 'lucide-react';
import { useApp } from '../context/AppContext';

export function LoadingView({ height = 140 }: { height?: number }) {
  return (
    <div className="flex items-center justify-center" style={{ height }}>
      <div className="h-7 w-7 animate-spin rounded-full border-2 border-[var(--color-field)] border-t-[var(--color-accent)]" />
    </div>
  );
}

export function ErrorView({
  message,
  onRetry,
}: {
  message: string;
  onRetry: () => void;
}) {
  const { t } = useApp();
  return (
    <div className="flex flex-col items-center justify-center py-6 text-center">
      <AlertCircle className="h-8 w-8 text-[var(--color-muted)]" />
      <p className="mt-2 max-w-md text-sm text-[var(--color-ink)]">{message}</p>
      <button
        type="button"
        onClick={onRetry}
        className="mt-2 inline-flex items-center gap-1.5 rounded-lg px-3 py-1.5 text-sm font-medium text-[var(--color-badge)] hover:bg-[var(--color-field)] transition-colors cursor-pointer"
      >
        <RefreshCw className="h-4 w-4" />
        <span>{t('retry')}</span>
      </button>
    </div>
  );
}

function ShimmerNewsCard({ className = '' }: { className?: string }) {
  return (
    <div
      className={`relative overflow-hidden rounded-[10px] border border-[var(--color-line)] bg-[var(--color-field)] ${className}`}
    >
      <div className="shimmer-bg absolute inset-0" />
      <div
        className="absolute top-2.5 right-2.5 h-3.5 w-[75px] rounded"
        style={{ backgroundColor: 'color-mix(in srgb, var(--color-surface) 75%, transparent)' }}
      />
      <div className="absolute bottom-3 left-2.5 right-14 flex flex-col gap-1.5">
        <div
          className="h-3.5 w-full rounded"
          style={{ backgroundColor: 'color-mix(in srgb, var(--color-surface) 85%, transparent)' }}
        />
        <div
          className="h-3.5 w-full rounded"
          style={{ backgroundColor: 'color-mix(in srgb, var(--color-surface) 85%, transparent)' }}
        />
        <div
          className="h-3.5 w-[100px] rounded"
          style={{ backgroundColor: 'color-mix(in srgb, var(--color-surface) 85%, transparent)' }}
        />
      </div>
      <div
        className="absolute right-2.5 bottom-2.5 h-9 w-9 rounded-full"
        style={{ backgroundColor: 'color-mix(in srgb, var(--color-surface) 85%, transparent)' }}
      />
    </div>
  );
}

export function ShimmerCarousel({ itemCount = 6 }: { itemCount?: number }) {
  return (
    <div className="flex gap-3.5 overflow-hidden pb-5 h-[160px] sm:h-[200px]">
      {Array.from({ length: itemCount }).map((_, idx) => (
        <ShimmerNewsCard
          key={idx}
          className="h-full shrink-0 w-[200px] sm:w-[250px] lg:w-[290px]"
        />
      ))}
    </div>
  );
}

export function ShimmerPartnerRow({ itemCount = 10 }: { itemCount?: number }) {
  return (
    <div className="flex gap-3 overflow-hidden h-[70px]">
      {Array.from({ length: itemCount }).map((_, idx) => (
        <div
          key={idx}
          className="shimmer-bg h-[70px] w-[70px] shrink-0 rounded-full border border-[var(--color-line)]"
        />
      ))}
    </div>
  );
}

export function ShimmerResultList({ itemCount = 6 }: { itemCount?: number }) {
  return (
    <div className="overflow-hidden rounded-2xl border border-[var(--color-line)] bg-[var(--color-surface)] divide-y divide-[var(--color-line)]/60">
      {Array.from({ length: itemCount }).map((_, idx) => (
        <div key={idx} className="flex flex-col gap-3 p-3.5 sm:flex-row sm:items-start sm:gap-4 sm:p-4">
          <div className="shimmer-bg h-44 w-full shrink-0 rounded-xl sm:h-[94px] sm:w-[152px] md:w-[168px]" />
          <div className="min-w-0 flex-1 space-y-2.5">
            <div className="shimmer-bg h-4 w-11/12 rounded" />
            <div className="shimmer-bg h-4 w-3/4 rounded" />
            <div className="shimmer-bg h-3.5 w-full rounded" />
            <div className="shimmer-bg h-3.5 w-2/3 rounded" />
            <div className="shimmer-bg h-3 w-28 rounded" />
          </div>
        </div>
      ))}
    </div>
  );
}
