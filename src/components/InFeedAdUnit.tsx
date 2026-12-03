import { useEffect, useRef, useState } from 'react';

declare global {
  interface Window {
    adsbygoogle?: unknown[];
  }
}

export const ADSENSE_CLIENT = 'ca-pub-3094525193493279';
export const ADSENSE_SLOT = '2744518067';
export const ADSENSE_LAYOUT_KEY = '-fb+5w+4e-db+86';
export const ADSENSE_SCRIPT_SRC = `https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js?client=${ADSENSE_CLIENT}`;

function ensureAdSenseScript(): void {
  if (typeof document === 'undefined') return;
  const existing = document.querySelector<HTMLScriptElement>(
    `script[src^="https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js"]`,
  );
  if (existing) return;
  const script = document.createElement('script');
  script.async = true;
  script.src = ADSENSE_SCRIPT_SRC;
  script.crossOrigin = 'anonymous';
  document.head.appendChild(script);
}

export function InFeedAdUnit() {
  const insRef = useRef<HTMLModElement | null>(null);
  const pushedRef = useRef(false);
  const [unfilled, setUnfilled] = useState(false);

  useEffect(() => {
    ensureAdSenseScript();

    const ins = insRef.current;
    if (!ins) return;

    const syncStatus = () => {
      const status = ins.getAttribute('data-ad-status');
      if (status === 'unfilled') {
        setUnfilled(true);
      } else if (status === 'filled') {
        setUnfilled(false);
      }
    };

    syncStatus();

    const mutationObserver =
      typeof MutationObserver !== 'undefined'
        ? new MutationObserver(syncStatus)
        : null;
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
      // Wait until the ad container has been laid out with a non-zero width
      if (ins.offsetWidth === 0) return false;

      pushedRef.current = true;
      try {
        (window.adsbygoogle = window.adsbygoogle || []).push({});
      } catch {
        // Ignore AdSense errors (e.g., ad blockers or offline dev environments)
      }
      return true;
    };

    let rafId: number | null = null;
    let resizeObserver: ResizeObserver | null = null;

    rafId = window.requestAnimationFrame(() => {
      if (tryPush()) return;
      if (typeof ResizeObserver !== 'undefined') {
        resizeObserver = new ResizeObserver(() => {
          if (tryPush()) {
            resizeObserver?.disconnect();
            resizeObserver = null;
          }
        });
        resizeObserver.observe(ins);
      }
    });

    return () => {
      if (rafId !== null) window.cancelAnimationFrame(rafId);
      resizeObserver?.disconnect();
      mutationObserver?.disconnect();
    };
  }, []);

  return (
    <div
      className={unfilled ? 'hidden' : 'w-full px-2.5 py-2 sm:px-3'}
      aria-label="Advertisement"
    >
      <ins
        ref={insRef}
        className="adsbygoogle block w-full"
        style={{ display: 'block' }}
        data-ad-format="fluid"
        data-ad-layout-key={ADSENSE_LAYOUT_KEY}
        data-ad-client={ADSENSE_CLIENT}
        data-ad-slot={ADSENSE_SLOT}
      />
    </div>
  );
}
