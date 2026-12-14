import type { IncomingMessage, ServerResponse } from 'node:http';

const REGION_HEADER_KEYS = [
  'x-vercel-ip-country',
  'cf-ipcountry',
  'cloudfront-viewer-country',
  'x-appengine-country',
  'x-country-code',
  'x-geo-country',
] as const;

const INVALID_CODES = new Set(['XX', 'T1', 'ZZ', 'UNKNOWN', 'NONE', 'N/A']);

function normalizeCountryCode(raw: unknown): string | null {
  if (typeof raw !== 'string') return null;
  const trimmed = raw.trim().toUpperCase();
  if (!/^[A-Z]{2}$/.test(trimmed)) return null;
  if (INVALID_CODES.has(trimmed)) return null;
  return trimmed;
}

export default function handler(
  req: IncomingMessage & { query?: Record<string, unknown> },
  res: ServerResponse,
): void {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, HEAD, OPTIONS');
  res.setHeader(
    'Access-Control-Allow-Headers',
    'Content-Type, Accept, X-Country-Code',
  );
  res.setHeader('Cache-Control', 'private, no-store, max-age=0');
  res.setHeader(
    'Vary',
    'x-vercel-ip-country, cf-ipcountry, cloudfront-viewer-country, x-country-code',
  );

  if ((req.method || 'GET').toUpperCase() === 'OPTIONS') {
    res.statusCode = 204;
    res.end();
    return;
  }

  let queryCountry: string | null = null;
  const rawQueryCountry = req.query?.country ?? req.query?.region;
  if (typeof rawQueryCountry === 'string') {
    queryCountry = normalizeCountryCode(rawQueryCountry);
  } else if (req.url) {
    try {
      const parsed = new URL(req.url, 'https://www.releasetoday.online');
      queryCountry = normalizeCountryCode(
        parsed.searchParams.get('country') ?? parsed.searchParams.get('region'),
      );
    } catch {
      // Ignore malformed query string
    }
  }

  if (queryCountry) {
    const isCambodia = queryCountry === 'KH';
    res.statusCode = 200;
    res.setHeader('Content-Type', 'application/json; charset=utf-8');
    res.end(
      JSON.stringify({
        countryCode: queryCountry,
        isCambodia,
        defaultLanguage: isCambodia ? 'km' : 'en',
        source: 'query',
      }),
    );
    return;
  }

  let detectedCountry: string | null = null;
  for (const key of REGION_HEADER_KEYS) {
    const rawHeader = req.headers[key];
    const first = Array.isArray(rawHeader) ? rawHeader[0] : rawHeader;
    const code = normalizeCountryCode(first);
    if (code) {
      detectedCountry = code;
      break;
    }
  }

  const isCambodia = detectedCountry === 'KH';
  res.statusCode = 200;
  res.setHeader('Content-Type', 'application/json; charset=utf-8');
  res.end(
    JSON.stringify({
      countryCode: detectedCountry,
      isCambodia,
      defaultLanguage: isCambodia ? 'km' : 'en',
      source: detectedCountry ? 'header' : 'fallback',
    }),
  );
}
