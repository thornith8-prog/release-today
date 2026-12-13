import { useEffect, useMemo, useRef, useState } from 'react';
import { useLocation } from 'react-router-dom';
import { useApp } from '../context/AppContext';
import type { PublicAdSlot } from '../types/models';
import { isAdEligibleRoute, isSupportedAdSenseLanguage } from '../utils/adPolicyUtils';
import {
  type AdPlacementArea,
  ensureAdSenseScriptLoaded,
  getSlotByKey,
  getSlotsForPlacement,
  resolveSlotRenderSpec,
} from '../utils/adsUtils';

declare global {
  interface Window {
    adsbygoogle?: unknown[];
  }
}

export function DisplayAdSlot({
  slot,
  className = '',
  fullWidth = true,
  eligible = true,
}: {
  slot: PublicAdSlot;
  className?: string;
  fullWidth?: boolean;
  eligible?: boolean;
}) {
  const { adsConfig, language, isOnline, t } = useApp();
  const { pathname } = useLocation();
  const insRef = useRef<HTMLModElement | null>(null);
  const pushedRef = useRef(false);
  const [adStatus, setAdStatus] = useState<'pending' | 'filled' | 'unfilled'>('pending');

  const spec = useMemo(() => resolveSlotRenderSpec(adsConfig, slot), [adsConfig, slot]);
  const policyAllowed =
    eligible &&
    isOnline &&
    Boolean(adsConfig?.adsEnabled) &&
    isSupportedAdSenseLanguage(language) &&
    isAdEligibleRoute(pathname) &&
    Boolean(spec.slotId);

  useEffect(() => {
    pushedRef.current = false;
    setAdStatus('pending');
    if (!policyAllowed) return;

    ensureAdSenseScriptLoaded(spec.clientId);

    const ins = insRef.current;
    if (!ins) return;

    const syncStatus = () => {
      const status = ins.getAttribute('data-ad-status');
      if (status === 'unfilled') {
        setAdStatus('unfilled');
      } else if (status === 'filled') {
        setAdStatus('filled');
      }
    };

    syncStatus();

    const mutationObserver =
      typeof MutationObserver !== 'undefined' ? new MutationObserver(syncStatus) : null;
    mutationObserver?.observe(ins, {
      attributes: true,
      attributeFilter: ['data-ad-status'],
    });

    const tryPush = (): boolean => {
      if (pushedRef.current) return true;
      if (ins.getAttribute('data-adsbygoogle-status')) {
        pushedRef.current = true;
        return true;
      }
      if (ins.offsetWidth === 0) return false;

      pushedRef.current = true;
      try {
        (window.adsbygoogle = window.adsbygoogle || []).push({});
      } catch {
        // Ignore AdSense runtime errors (e.g., ad blockers or offline dev environments)
      }
      return true;
    };

    let rafId: number | null = null;
    let resizeObserver: ResizeObserver | null = null;
    let intersectionObserver: IntersectionObserver | null = null;

    const schedulePush = () => {
      if (pushedRef.current) return;
      if (rafId !== null) window.cancelAnimationFrame(rafId);
      rafId = window.requestAnimationFrame(() => {
        rafId = null;
        if (tryPush()) return;
        if (typeof ResizeObserver !== 'undefined' && !resizeObserver) {
          resizeObserver = new ResizeObserver(() => {
            if (tryPush()) {
              resizeObserver?.disconnect();
              resizeObserver = null;
            }
          });
          resizeObserver.observe(ins);
        }
      });
    };

    if (typeof IntersectionObserver !== 'undefined') {
      intersectionObserver = new IntersectionObserver(
        (entries) => {
          if (entries.some((entry) => entry.isIntersecting)) {
            intersectionObserver?.disconnect();
            intersectionObserver = null;
            schedulePush();
          }
        },
        { rootMargin: '300px 240px' },
      );
      intersectionObserver.observe(ins);
    } else {
      schedulePush();
    }

    return () => {
      if (rafId !== null) window.cancelAnimationFrame(rafId);
      intersectionObserver?.disconnect();
      resizeObserver?.disconnect();
      mutationObserver?.disconnect();
    };
  }, [policyAllowed, spec.clientId, spec.slotId, spec.format, spec.layout, spec.layoutKey, slot.id]);

  if (!policyAllowed) {
    return null;
  }

  return (
    <div
      data-ad-slot-container={slot.slotKey}
      data-ad-placement={slot.placement}
      aria-label={slot.name || t('advertisement')}
      className={
        adStatus === 'unfilled'
          ? 'hidden'
          : `min-w-0 ${fullWidth ? 'w-full' : ''} overflow-hidden ${className}`.trim()
      }
    >
      {adStatus === 'filled' && (
        <div className="mb-1 flex items-center justify-between text-[11px] text-[var(--color-muted)]">
          <span>{t('advertisement')}</span>
        </div>
      )}
      <ins
        ref={insRef}
        className="adsbygoogle block w-full"
        style={{ display: 'block', textAlign: spec.layout === 'in-article' ? 'center' : undefined }}
        data-ad-client={spec.clientId}
        data-ad-slot={spec.slotId ?? undefined}
        data-ad-format={spec.format}
        data-ad-layout={spec.layout}
        data-ad-layout-key={spec.layoutKey}
        data-full-width-responsive={spec.fullWidthResponsive}
        data-slot-key={slot.slotKey}
      />
    </div>
  );
}

export function AdPlacementArea({
  placement,
  slotKey,
  occurrenceIndex,
  maxSlots,
  className = '',
  slotClassName = '',
  fullWidth = true,
  eligible = true,
}: {
  placement: AdPlacementArea;
  slotKey?: string;
  occurrenceIndex?: number;
  maxSlots?: number;
  className?: string;
  slotClassName?: string;
  fullWidth?: boolean;
  eligible?: boolean;
}) {
  const { adsConfig, language, isOnline } = useApp();
  const { pathname } = useLocation();

  const slots = useMemo(() => {
    if (slotKey) {
      const matched = getSlotByKey(adsConfig, slotKey);
      return matched ? [matched] : [];
    }
    return getSlotsForPlacement(adsConfig, placement);
  }, [adsConfig, placement, slotKey]);

  const policyAllowed =
    eligible &&
    isOnline &&
    Boolean(adsConfig?.adsEnabled) &&
    isSupportedAdSenseLanguage(language) &&
    isAdEligibleRoute(pathname);

  if (!policyAllowed || slots.length === 0) {
    return null;
  }

  let visibleSlots: PublicAdSlot[];
  if (typeof occurrenceIndex === 'number') {
    const selected = slots[occurrenceIndex % slots.length];
    visibleSlots = selected ? [selected] : [];
  } else if (typeof maxSlots === 'number' && maxSlots > 0) {
    visibleSlots = slots.slice(0, maxSlots);
  } else {
    visibleSlots = slots;
  }

  if (visibleSlots.length === 0) return null;

  return (
    <div
      data-ad-placement-area={placement}
      className={className || undefined}
    >
      {visibleSlots.map((slot) => (
        <DisplayAdSlot
          key={`${placement}-${slot.id}-${slot.slotKey}-${occurrenceIndex ?? 0}`}
          slot={slot}
          className={slotClassName}
          fullWidth={fullWidth}
          eligible={eligible}
        />
      ))}
    </div>
  );
}
