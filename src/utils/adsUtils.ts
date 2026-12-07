import type { PublicAdSlot, PublicAdsConfig } from '../types/models';

export const DEFAULT_ADSENSE_CLIENT = 'ca-pub-3094525193493279';
export const DEFAULT_FEED_AD_SLOT = '2744518067';
export const DEFAULT_FEED_LAYOUT_KEY = '-fb+5w+4e-db+86';

const ADSENSE_SCRIPT_HOST = 'pagead2.googlesyndication.com';
const ADSENSE_SCRIPT_PATH = '/pagead/js/adsbygoogle.js';
const CLIENT_ID_RE = /^ca-pub-\d{8,20}$/;
const SLOT_ID_RE = /^\d{5,20}$/;
const LAYOUT_KEY_RE = /^[A-Za-z0-9+_-]{4,40}$/;

const ALLOWED_FORMATS = new Set([
  'auto',
  'fluid',
  'horizontal',
  'vertical',
  'rectangle',
  'autorelaxed',
]);

const ALLOWED_LAYOUTS = new Set(['in-article']);

export type AdPlacementArea = 'header' | 'feed' | 'sidebar' | 'in_article' | 'footer';

const PLACEMENT_ALIASES: Record<AdPlacementArea, Set<string>> = {
  header: new Set(['header', 'top', 'top_banner', 'home_top', 'banner_top']),
  feed: new Set(['feed', 'in_feed', 'in-feed', 'news_feed', 'feed_inline', 'results', 'home_feed']),
  sidebar: new Set(['sidebar', 'side', 'left_sidebar', 'right_sidebar', 'rail']),
  in_article: new Set(['in_article', 'in-article', 'article', 'article_inline', 'article_bottom', 'detail']),
  footer: new Set(['footer', 'bottom', 'bottom_banner', 'home_bottom']),
};

export interface SafeAdSlotRenderSpec {
  clientId: string;
  slotId: string | null;
  format: string;
  layout?: string;
  layoutKey?: string;
  fullWidthResponsive?: 'true' | 'false';
  scriptSrc: string;
}

export function normalizeAdClientId(raw?: string | null): string | null {
  if (!raw || typeof raw !== 'string') return null;
  const trimmed = raw.trim();
  if (CLIENT_ID_RE.test(trimmed)) return trimmed;
  if (/^pub-\d{8,20}$/.test(trimmed)) return `ca-${trimmed}`;
  return null;
}

export function normalizeAdSlotId(raw?: string | null): string | null {
  if (!raw || typeof raw !== 'string') return null;
  const trimmed = raw.trim();
  return SLOT_ID_RE.test(trimmed) ? trimmed : null;
}

export function buildAdSenseScriptSrc(clientId: string): string {
  const safeClient = normalizeAdClientId(clientId) ?? DEFAULT_ADSENSE_CLIENT;
  return `https://${ADSENSE_SCRIPT_HOST}${ADSENSE_SCRIPT_PATH}?client=${encodeURIComponent(safeClient)}`;
}

/**
 * Safely extracts a verified Google AdSense publisher client ID from an HTML snippet
 * without executing scripts or parsing untrusted markup into the DOM.
 */
export function extractSafeClientFromSnippet(snippet?: string | null): string | null {
  if (!snippet || typeof snippet !== 'string') return null;

  // 1. Check data-ad-client="..." on an <ins> tag
  const dataClientMatch = /data-ad-client\s*=\s*["']([^"']+)["']/i.exec(snippet);
  if (dataClientMatch) {
    const valid = normalizeAdClientId(dataClientMatch[1]);
    if (valid) return valid;
  }

  // 2. Check <script src="https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js?client=...">
  const scriptSrcMatches = snippet.matchAll(/<script\b[^>]*\bsrc\s*=\s*["']([^"']+)["']/gi);
  for (const match of scriptSrcMatches) {
    const rawUrl = match[1]?.trim();
    if (!rawUrl) continue;
    try {
      const parsed = new URL(rawUrl);
      if (
        parsed.protocol === 'https:' &&
        parsed.hostname.toLowerCase() === ADSENSE_SCRIPT_HOST &&
        parsed.pathname === ADSENSE_SCRIPT_PATH
      ) {
        const clientParam = parsed.searchParams.get('client');
        const valid = normalizeAdClientId(clientParam);
        if (valid) return valid;
      }
    } catch {
      // Ignore malformed URLs
    }
  }

  return null;
}

function extractAttr(snippet: string, attrName: string): string | null {
  const escaped = attrName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const re = new RegExp(`\\b${escaped}\\s*=\\s*["']([^"']+)["']`, 'i');
  const match = re.exec(snippet);
  return match?.[1]?.trim() || null;
}

export function resolveEffectiveAdClient(
  config: PublicAdsConfig | null | undefined,
  slot?: PublicAdSlot | null,
): string {
  const candidates = [
    extractSafeClientFromSnippet(slot?.adCode),
    normalizeAdClientId(config?.publisherId),
    extractSafeClientFromSnippet(config?.headScriptCode),
    ...(config?.slots ?? []).map((s) => extractSafeClientFromSnippet(s.adCode)),
    DEFAULT_ADSENSE_CLIENT,
  ];
  for (const candidate of candidates) {
    if (candidate) return candidate;
  }
  return DEFAULT_ADSENSE_CLIENT;
}

export function normalizeAdPlacement(rawPlacement?: string | null): AdPlacementArea | null {
  if (!rawPlacement || typeof rawPlacement !== 'string') return null;
  const normalized = rawPlacement.trim().toLowerCase().replace(/\s+/g, '_');
  for (const [area, aliases] of Object.entries(PLACEMENT_ALIASES) as Array<
    [AdPlacementArea, Set<string>]
  >) {
    if (aliases.has(normalized)) return area;
  }
  return null;
}

export function getSlotsForPlacement(
  config: PublicAdsConfig | null | undefined,
  area: AdPlacementArea,
): PublicAdSlot[] {
  if (
    !config ||
    !config.adsEnabled ||
    !config.globalAdsEnabled ||
    !config.userAdsEnabled ||
    config.adminAdsDisabled
  ) {
    return [];
  }
  return config.slots
    .filter((slot) => {
      const byPlacement = normalizeAdPlacement(slot.placement);
      if (byPlacement === area) return true;
      const byKey = normalizeAdPlacement(slot.slotKey);
      return byPlacement === null && byKey === area;
    })
    .sort((a, b) => a.displayOrder - b.displayOrder || a.id - b.id);
}

export function getSlotByKey(
  config: PublicAdsConfig | null | undefined,
  slotKey: string,
): PublicAdSlot | null {
  if (
    !config ||
    !config.adsEnabled ||
    !config.globalAdsEnabled ||
    !config.userAdsEnabled ||
    config.adminAdsDisabled
  ) {
    return null;
  }
  const target = slotKey.trim().toLowerCase();
  if (!target) return null;
  return (
    config.slots.find((slot) => slot.slotKey.trim().toLowerCase() === target) ?? null
  );
}

/**
 * Resolves strictly allowlisted AdSense <ins> attributes for a PublicAdSlot.
 * Falls back to safe allowlisted attributes in config.headScriptCode when a slot
 * only specifies a script tag or omits ad_unit_id. Never returns raw HTML.
 */
export function resolveSlotRenderSpec(
  config: PublicAdsConfig | null | undefined,
  slot: PublicAdSlot,
): SafeAdSlotRenderSpec {
  const clientId = resolveEffectiveAdClient(config, slot);
  const snippet = slot.adCode || '';
  const headSnippet = config?.headScriptCode || '';

  const snippetSlotId = normalizeAdSlotId(extractAttr(snippet, 'data-ad-slot'));
  const headSlotId = normalizeAdSlotId(extractAttr(headSnippet, 'data-ad-slot'));
  const configuredSlotId = normalizeAdSlotId(slot.adUnitId);
  const placementArea =
    normalizeAdPlacement(slot.placement) ?? normalizeAdPlacement(slot.slotKey);

  const snippetFormat = extractAttr(snippet, 'data-ad-format')?.toLowerCase() ?? '';
  const configuredFormat = (slot.adFormat || '').trim().toLowerCase();
  const headFormat = extractAttr(headSnippet, 'data-ad-format')?.toLowerCase() ?? '';
  const format = ALLOWED_FORMATS.has(snippetFormat)
    ? snippetFormat
    : ALLOWED_FORMATS.has(configuredFormat)
      ? configuredFormat
      : ALLOWED_FORMATS.has(headFormat)
        ? headFormat
        : 'auto';

  let slotId = configuredSlotId ?? snippetSlotId ?? headSlotId;
  if (!slotId && (placementArea === 'feed' || slot.slotKey === 'feed_inline')) {
    slotId = DEFAULT_FEED_AD_SLOT;
  }

  const snippetLayout = extractAttr(snippet, 'data-ad-layout')?.toLowerCase() ?? '';
  const headLayout = extractAttr(headSnippet, 'data-ad-layout')?.toLowerCase() ?? '';
  const layout = ALLOWED_LAYOUTS.has(snippetLayout)
    ? snippetLayout
    : ALLOWED_LAYOUTS.has(headLayout)
      ? headLayout
      : placementArea === 'in_article' && format === 'fluid'
        ? 'in-article'
        : undefined;

  const snippetLayoutKey = extractAttr(snippet, 'data-ad-layout-key') ?? '';
  const headLayoutKey = extractAttr(headSnippet, 'data-ad-layout-key') ?? '';
  let layoutKey = LAYOUT_KEY_RE.test(snippetLayoutKey)
    ? snippetLayoutKey
    : LAYOUT_KEY_RE.test(headLayoutKey) && format === 'fluid' && !layout
      ? headLayoutKey
      : undefined;
  if (!layoutKey && format === 'fluid' && !layout && slotId === DEFAULT_FEED_AD_SLOT) {
    layoutKey = DEFAULT_FEED_LAYOUT_KEY;
  }

  const rawFullWidth = (
    extractAttr(snippet, 'data-full-width-responsive') ??
    extractAttr(headSnippet, 'data-full-width-responsive')
  )?.toLowerCase();
  const fullWidthResponsive: 'true' | 'false' | undefined =
    rawFullWidth === 'true' || rawFullWidth === 'false'
      ? rawFullWidth
      : format !== 'fluid'
        ? 'true'
        : undefined;

  return {
    clientId,
    slotId,
    format,
    layout,
    layoutKey,
    fullWidthResponsive,
    scriptSrc: buildAdSenseScriptSrc(clientId),
  };
}

export function ensureAdSenseScriptLoaded(clientId?: string | null): string {
  const src = buildAdSenseScriptSrc(clientId || DEFAULT_ADSENSE_CLIENT);
  if (typeof document === 'undefined') return src;

  const existing = document.querySelector<HTMLScriptElement>(
    `script[src^="https://${ADSENSE_SCRIPT_HOST}${ADSENSE_SCRIPT_PATH}"]`,
  );
  if (existing) return existing.src;

  const script = document.createElement('script');
  script.async = true;
  script.src = src;
  script.crossOrigin = 'anonymous';
  document.head.appendChild(script);
  return src;
}
