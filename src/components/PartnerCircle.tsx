import { memo, useState } from 'react';
import { Globe } from 'lucide-react';
import type { PartnerItem } from '../types/models';

function isValidPartnerUrl(rawUrl?: string): boolean {
  if (!rawUrl || !rawUrl.trim()) return false;
  try {
    const uri = new URL(rawUrl.trim());
    return (uri.protocol === 'http:' || uri.protocol === 'https:') && uri.hostname.length > 0;
  } catch {
    return false;
  }
}

export const PartnerCircle = memo(function PartnerCircle({
  partner,
  size = 70,
}: {
  partner: PartnerItem;
  size?: number;
}) {
  const [imgError, setImgError] = useState(false);
  const logoUrl = (partner.logoUrl ?? '').trim();
  const name = (partner.name ?? '').trim();

  const handleOpen = () => {
    const raw = partner.url?.trim();
    if (!isValidPartnerUrl(raw)) return;
    window.open(raw!, '_blank', 'noopener,noreferrer');
  };

  return (
    <button
      type="button"
      title={name || undefined}
      aria-label={name || 'Partner'}
      onClick={handleOpen}
      style={{ width: size, height: size }}
      className="flex shrink-0 items-center justify-center overflow-hidden rounded-full border border-[var(--color-line)] bg-[var(--color-card)] p-1.5 shadow-[0_1px_4px_rgba(15,23,42,0.05)] transition-all duration-150 hover:scale-105 hover:border-[var(--color-accent)]/60 cursor-pointer focus-visible:outline-2 focus-visible:outline-[var(--color-accent)]"
    >
      {logoUrl && !imgError ? (
        <img
          src={logoUrl}
          alt={name || 'Partner'}
          width={size}
          height={size}
          loading="lazy"
          decoding="async"
          referrerPolicy="no-referrer"
          onError={() => setImgError(true)}
          className="h-full w-full rounded-full object-contain"
        />
      ) : name ? (
        <span className="text-base font-semibold text-[var(--color-ink)]">
          {name.slice(0, 1).toUpperCase()}
        </span>
      ) : (
        <Globe className="h-5 w-5 text-[var(--color-ink)]" />
      )}
    </button>
  );
});
