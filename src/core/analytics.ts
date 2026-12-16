import { Env } from './env';

type GtagCommand = 'js' | 'config' | 'event' | 'set';

declare global {
  interface Window {
    dataLayer?: unknown[];
    gtag?: (command: GtagCommand, ...args: unknown[]) => void;
  }
}

const GA4_ID_PATTERN = /^G-[A-Z0-9]{6,15}$/i;
const GA_SCRIPT_ID = 'release-today-ga4-script';

let initializedId: string | null = null;

function getValidMeasurementId(): string | null {
  const raw = Env.gaMeasurementId.trim();
  if (!raw || !GA4_ID_PATTERN.test(raw)) {
    return null;
  }
  return raw.toUpperCase();
}

export function initAnalytics(): boolean {
  if (typeof window === 'undefined' || typeof document === 'undefined') {
    return false;
  }

  const measurementId = getValidMeasurementId();
  if (!measurementId) {
    return false;
  }

  if (initializedId === measurementId) {
    return true;
  }

  window.dataLayer = window.dataLayer || [];
  if (typeof window.gtag !== 'function') {
    window.gtag = function gtag() {
      // gtag.js requires the Arguments object (not a plain Array) to replay queued commands
      // eslint-disable-next-line prefer-rest-params
      window.dataLayer?.push(arguments);
    };
  }

  const encodedId = encodeURIComponent(measurementId);
  const existingGtagScript =
    document.getElementById(GA_SCRIPT_ID) ||
    document.querySelector<HTMLScriptElement>(
      'script[src*="googletagmanager.com/gtag/js"]',
    );

  if (!existingGtagScript) {
    const script = document.createElement('script');
    script.id = GA_SCRIPT_ID;
    script.async = true;
    script.src = `https://www.googletagmanager.com/gtag/js?id=${encodedId}`;
    document.head.appendChild(script);

    window.gtag('js', new Date());
    window.gtag('config', measurementId, {
      send_page_view: false,
      cookie_flags:
        window.location.protocol === 'https:'
          ? 'SameSite=None;Secure'
          : 'SameSite=Lax',
    });
  } else if (measurementId !== 'G-TR6NPLTXQV') {
    window.gtag('config', measurementId, {
      send_page_view: false,
      cookie_flags:
        window.location.protocol === 'https:'
          ? 'SameSite=None;Secure'
          : 'SameSite=Lax',
    });
  }

  initializedId = measurementId;
  return true;
}

export function trackPageView(pagePath: string, pageTitle?: string): void {
  const measurementId = getValidMeasurementId();
  if (!measurementId) return;
  if (!initializedId) {
    initAnalytics();
  }
  if (typeof window.gtag !== 'function') return;

  window.gtag('event', 'page_view', {
    send_to: measurementId,
    page_path: pagePath,
    page_location: window.location.href,
    page_title: pageTitle || document.title,
  });
}

function trackEvent(
  eventName: string,
  params?: Record<string, string | number | boolean | undefined>,
): void {
  const measurementId = getValidMeasurementId();
  if (!measurementId) return;
  if (!initializedId) {
    initAnalytics();
  }
  if (typeof window.gtag !== 'function') return;

  const cleanParams: Record<string, string | number | boolean> = {};
  if (params) {
    for (const [key, value] of Object.entries(params)) {
      if (value !== undefined) {
        cleanParams[key] = value;
      }
    }
  }

  window.gtag('event', eventName, {
    send_to: measurementId,
    ...cleanParams,
  });
}

export function trackSearch(searchTerm: string): void {
  const trimmed = searchTerm.trim();
  if (!trimmed) return;
  trackEvent('search', {
    search_term: trimmed.slice(0, 120),
  });
}

export function trackArticleShare(
  method: string,
  articleId?: number,
  source?: string,
): void {
  trackEvent('share', {
    method,
    content_type: 'article',
    item_id: articleId !== undefined ? String(articleId) : undefined,
    source: source?.trim() || undefined,
  });
}

export function trackOutboundArticle(
  articleId?: number,
  source?: string,
  url?: string,
): void {
  let destinationHost: string | undefined;
  if (url) {
    try {
      destinationHost = new URL(url).hostname;
    } catch {
      destinationHost = undefined;
    }
  }
  trackEvent('article_open', {
    item_id: articleId !== undefined ? String(articleId) : undefined,
    source: source?.trim() || undefined,
    destination_host: destinationHost,
  });
}
