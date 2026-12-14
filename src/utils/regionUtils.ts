import type { LanguageCode } from '../core/translations';

export interface RegionInfo {
  countryCode: string | null;
  isCambodia: boolean;
  defaultLanguage: LanguageCode;
  source: 'header' | 'query' | 'fallback';
}

const REGION_HEADER_KEYS = [
  'x-vercel-ip-country',
  'cf-ipcountry',
  'cloudfront-viewer-country',
  'x-appengine-country',
  'x-country-code',
  'x-geo-country',
] as const;

const INVALID_COUNTRY_CODES = new Set(['XX', 'T1', 'ZZ', 'UNKNOWN', 'NONE', 'N/A']);

export function normalizeCountryCode(raw: unknown): string | null {
  if (typeof raw !== 'string') return null;
  const trimmed = raw.trim().toUpperCase();
  if (!/^[A-Z]{2}$/.test(trimmed)) return null;
  if (INVALID_COUNTRY_CODES.has(trimmed)) return null;
  return trimmed;
}

export function isCambodiaCountry(countryCode: string | null | undefined): boolean {
  return normalizeCountryCode(countryCode) === 'KH';
}

export function languageForCountry(countryCode: string | null | undefined): LanguageCode {
  return isCambodiaCountry(countryCode) ? 'km' : 'en';
}

export function resolveRegionFromHeaders(
  headers: Record<string, string | string[] | undefined>,
  queryCountry?: unknown,
): RegionInfo {
  const override = normalizeCountryCode(queryCountry);
  if (override) {
    const isCambodia = override === 'KH';
    return {
      countryCode: override,
      isCambodia,
      defaultLanguage: isCambodia ? 'km' : 'en',
      source: 'query',
    };
  }

  for (const key of REGION_HEADER_KEYS) {
    const rawVal = headers[key];
    const first = Array.isArray(rawVal) ? rawVal[0] : rawVal;
    const code = normalizeCountryCode(first);
    if (code) {
      const isCambodia = code === 'KH';
      return {
        countryCode: code,
        isCambodia,
        defaultLanguage: isCambodia ? 'km' : 'en',
        source: 'header',
      };
    }
  }

  return {
    countryCode: null,
    isCambodia: false,
    defaultLanguage: 'en',
    source: 'fallback',
  };
}

export function detectBrowserRegionLanguage(options?: {
  timeZone?: string | null;
  locales?: ReadonlyArray<string> | null;
}): LanguageCode {
  let tz = options?.timeZone;
  if (tz === undefined) {
    try {
      tz = Intl.DateTimeFormat().resolvedOptions().timeZone;
    } catch {
      tz = null;
    }
  }
  if (typeof tz === 'string' && tz.trim().toLowerCase() === 'asia/phnom_penh') {
    return 'km';
  }

  let locales = options?.locales;
  if (locales === undefined && typeof navigator !== 'undefined') {
    locales =
      Array.isArray(navigator.languages) && navigator.languages.length > 0
        ? navigator.languages
        : navigator.language
          ? [navigator.language]
          : [];
  }

  if (locales && locales.length > 0) {
    const primary = (locales[0] ?? '').trim().toLowerCase();
    if (primary === 'km' || primary.startsWith('km-') || primary.endsWith('-kh')) {
      return 'km';
    }
  }

  return 'en';
}

export function parseRegionResponse(raw: unknown): RegionInfo | null {
  if (!raw || typeof raw !== 'object') return null;
  const obj = raw as Record<string, unknown>;
  const countryCode = normalizeCountryCode(obj.countryCode ?? obj.country_code);
  const isCambodia =
    typeof obj.isCambodia === 'boolean'
      ? obj.isCambodia
      : typeof obj.is_cambodia === 'boolean'
        ? obj.is_cambodia
        : countryCode === 'KH';
  const rawLang = obj.defaultLanguage ?? obj.default_language;
  const defaultLanguage: LanguageCode =
    rawLang === 'km' || rawLang === 'en' ? rawLang : isCambodia ? 'km' : 'en';
  const rawSource = obj.source;
  const source: RegionInfo['source'] =
    rawSource === 'header' || rawSource === 'query' || rawSource === 'fallback'
      ? rawSource
      : countryCode
        ? 'header'
        : 'fallback';

  return {
    countryCode,
    isCambodia,
    defaultLanguage,
    source,
  };
}
