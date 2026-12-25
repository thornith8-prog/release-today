import { useCallback, useEffect, useState } from 'react';

const SPLASH_TOTAL_MS = 2450;
const SPLASH_EXIT_START_MS = 1950;
const SPLASH_REDUCED_MS = 650;

const LOGO_LAYERS = {
  mark: '/assets/splash/logo_mark.png',
  r: '/assets/splash/logo_r.png',
  play: '/assets/splash/logo_play.png',
  left: '/assets/splash/logo_left.png',
  top: '/assets/splash/logo_top.png',
  bottom: '/assets/splash/logo_bottom.png',
} as const;

export function SplashScreen({ onFinished }: { onFinished?: () => void }) {
  const [exiting, setExiting] = useState(false);
  const [hidden, setHidden] = useState(false);

  const dismiss = useCallback(() => {
    setExiting((prev) => {
      if (prev) return prev;
      return true;
    });
  }, []);

  useEffect(() => {
    const prefersReduced =
      typeof window !== 'undefined' &&
      window.matchMedia('(prefers-reduced-motion: reduce)').matches;

    const exitDelay = prefersReduced ? 320 : SPLASH_EXIT_START_MS;
    const hideDelay = prefersReduced ? SPLASH_REDUCED_MS : SPLASH_TOTAL_MS;

    const exitTimer = window.setTimeout(() => setExiting(true), exitDelay);
    const hideTimer = window.setTimeout(() => {
      setHidden(true);
      onFinished?.();
    }, hideDelay);

    return () => {
      window.clearTimeout(exitTimer);
      window.clearTimeout(hideTimer);
    };
  }, [onFinished]);

  useEffect(() => {
    if (!exiting) return;
    const t = window.setTimeout(() => {
      setHidden(true);
      onFinished?.();
    }, 520);
    return () => window.clearTimeout(t);
  }, [exiting, onFinished]);

  if (hidden) return null;

  return (
    <div
      role="status"
      aria-label="Release Today loading"
      onClick={dismiss}
      className={`rt-splash-overlay fixed inset-0 z-[9999] flex cursor-pointer select-none flex-col items-center justify-center overflow-hidden ${
        exiting ? 'rt-splash-exiting' : ''
      }`}
    >
      {/* Ambient radial lighting backdrop */}
      <div aria-hidden="true" className="rt-splash-aura pointer-events-none absolute" />

      {/* Center logo assembly stage preserving every original logo signature */}
      <div className="rt-splash-stage relative flex flex-col items-center">
        <div className="rt-splash-emblem relative h-[156px] w-[156px] sm:h-[188px] sm:w-[188px]">
          {/* Shockwave orbital lock ring */}
          <div aria-hidden="true" className="rt-splash-ring pointer-events-none absolute inset-[-18px] rounded-full" />

          {/* Layer 1: Inner hollow double-line "R" monogram */}
          <img
            src={LOGO_LAYERS.r}
            alt=""
            draggable={false}
            decoding="sync"
            className="rt-splash-layer rt-splash-r pointer-events-none absolute inset-0 h-full w-full object-contain"
          />

          {/* Layer 2: Rounded hollow play triangle */}
          <img
            src={LOGO_LAYERS.play}
            alt=""
            draggable={false}
            decoding="sync"
            className="rt-splash-layer rt-splash-play pointer-events-none absolute inset-0 h-full w-full object-contain"
          />

          {/* Layer 3: Left segmented arc + vertical spine + upward flare */}
          <img
            src={LOGO_LAYERS.left}
            alt=""
            draggable={false}
            decoding="sync"
            className="rt-splash-layer rt-splash-left pointer-events-none absolute inset-0 h-full w-full object-contain"
          />

          {/* Layer 4: Top-right segmented orbital arc + flare swoop */}
          <img
            src={LOGO_LAYERS.top}
            alt=""
            draggable={false}
            decoding="sync"
            className="rt-splash-layer rt-splash-top pointer-events-none absolute inset-0 h-full w-full object-contain"
          />

          {/* Layer 5: Bottom-right segmented orbital arc + flare swoop */}
          <img
            src={LOGO_LAYERS.bottom}
            alt="Release Today"
            draggable={false}
            decoding="sync"
            className="rt-splash-layer rt-splash-bottom pointer-events-none absolute inset-0 h-full w-full object-contain"
          />

          {/* Specular sheen masked strictly to the original logo silhouette */}
          <div
            aria-hidden="true"
            style={{
              WebkitMaskImage: `url(${LOGO_LAYERS.mark})`,
              maskImage: `url(${LOGO_LAYERS.mark})`,
              WebkitMaskSize: 'contain',
              maskSize: 'contain',
              WebkitMaskRepeat: 'no-repeat',
              maskRepeat: 'no-repeat',
              WebkitMaskPosition: 'center',
              maskPosition: 'center',
            }}
            className="rt-splash-sheen-mask pointer-events-none absolute inset-0 overflow-hidden"
          >
            <div className="rt-splash-sheen-bar absolute -inset-y-6 w-1/2" />
          </div>
        </div>

        {/* Brand wordmark & progress bar */}
        <div className="rt-splash-wordmark mt-7 flex flex-col items-center gap-3">
          <div className="text-[19px] font-bold tracking-[0.22em] text-[var(--color-ink)] uppercase sm:text-[21px]">
            Release Today
          </div>
          <div className="h-[2.5px] w-28 overflow-hidden rounded-full bg-[var(--color-ink)]/12 sm:w-32">
            <div className="rt-splash-progress h-full w-full origin-left rounded-full" />
          </div>
        </div>
      </div>
    </div>
  );
}
