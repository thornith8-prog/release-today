export const CONTENT_SIGNAL_HEADER = 'ai-train=no, search=yes, ai-input=yes';

interface MediaRange {
  type: string;
  q: number;
  order: number;
}

function parseQuality(rawParams: string[]): number {
  for (const param of rawParams) {
    const eq = param.indexOf('=');
    if (eq <= 0) continue;
    const key = param.slice(0, eq).trim().toLowerCase();
    if (key !== 'q') continue;
    const val = Number(param.slice(eq + 1).trim());
    if (!Number.isFinite(val)) return 0;
    return Math.min(Math.max(val, 0), 1);
  }
  return 1;
}

function parseAcceptHeader(acceptHeader: string | string[] | undefined): MediaRange[] {
  const raw = Array.isArray(acceptHeader) ? acceptHeader.join(',') : acceptHeader || '';
  if (!raw.trim()) return [];

  const ranges: MediaRange[] = [];
  const parts = raw.split(',');
  for (let i = 0; i < parts.length; i += 1) {
    const segment = parts[i]?.trim();
    if (!segment) continue;
    const [rawType, ...params] = segment.split(';');
    const type = (rawType || '').trim().toLowerCase();
    if (!type) continue;
    ranges.push({
      type,
      q: parseQuality(params),
      order: i,
    });
  }
  return ranges;
}

/**
 * Returns true when the HTTP Accept header explicitly requests `text/markdown`
 * (or `text/x-markdown`) with a quality factor greater than 0 and at least as
 * high as any explicit `text/html` / `application/xhtml+xml` preference.
 *
 * Browsers (which send `text/html, ...` or `* / *`) always receive HTML.
 */
export function prefersMarkdown(acceptHeader: string | string[] | undefined): boolean {
  const ranges = parseAcceptHeader(acceptHeader);
  if (ranges.length === 0) return false;

  let markdownQ = -1;
  let htmlQ = -1;

  for (const range of ranges) {
    if (range.type === 'text/markdown' || range.type === 'text/x-markdown') {
      markdownQ = Math.max(markdownQ, range.q);
    } else if (range.type === 'text/html' || range.type === 'application/xhtml+xml') {
      htmlQ = Math.max(htmlQ, range.q);
    }
  }

  if (markdownQ <= 0) return false;
  if (htmlQ < 0) return true;
  return markdownQ >= htmlQ;
}

const EXCLUDED_PATH_PREFIXES = [
  '/api/',
  '/assets/',
  '/fonts/',
  '/favicons/',
  '/_vercel/',
  '/@',
  '/src/',
  '/node_modules/',
  '/s/',
];

/**
 * Returns true when a request pathname represents a public document route
 * eligible for HTML <-> Markdown content negotiation.
 */
export function isNegotiablePagePath(rawPathname: string): boolean {
  if (!rawPathname || !rawPathname.startsWith('/')) return false;
  const pathname = rawPathname.split('?')[0].split('#')[0];
  if (pathname.includes('..') || pathname.includes('\\') || pathname.startsWith('//')) {
    return false;
  }
  if (pathname === '/api' || pathname === '/s') return false;
  for (const prefix of EXCLUDED_PATH_PREFIXES) {
    if (pathname.startsWith(prefix)) return false;
  }

  // Exclude concrete static files (e.g. /robots.txt, /sitemap.xml, /og-preview.jpg, /main.js)
  const lastSegment = pathname.slice(pathname.lastIndexOf('/') + 1);
  if (lastSegment.includes('.') && !lastSegment.toLowerCase().endsWith('.html')) {
    return false;
  }

  return true;
}

/**
 * Normalizes a requested page pathname into a canonical clean path.
 */
export function normalizeMarkdownPath(rawPath: string | undefined): string {
  if (!rawPath || typeof rawPath !== 'string') return '/';
  const withoutQuery = rawPath
    .split('?')[0]
    .split('#')[0]
    .replace(/[\x00-\x1f\x7f`]/g, '')
    .trim();
  if (!withoutQuery || withoutQuery === '/index.html') return '/';
  if (withoutQuery.includes('..') || withoutQuery.includes('\\')) return '/';
  const collapsed = `/${withoutQuery}`.replace(/\/{2,}/g, '/');
  if (collapsed.length > 1 && collapsed.endsWith('/')) {
    return collapsed.slice(0, -1);
  }
  return collapsed.slice(0, 128);
}

/**
 * Estimates LLM token count for the `x-markdown-tokens` header.
 * Uses a conservative character/word hybrid estimate suitable for English & Khmer UTF-8 text.
 */
export function estimateMarkdownTokens(markdown: string): number {
  const trimmed = markdown.trim();
  if (!trimmed) return 1;
  const approxByChars = Math.ceil(trimmed.length / 4);
  return Math.max(1, approxByChars);
}

/**
 * Sanitizes untrusted text for safe inline Markdown rendering.
 */
export function sanitizeMarkdownText(raw: string | undefined | null, maxLen = 500): string {
  if (!raw || typeof raw !== 'string') return '';
  return raw
    .replace(/[\r\n\t]+/g, ' ')
    .replace(/\s{2,}/g, ' ')
    .trim()
    .slice(0, maxLen);
}

/**
 * Escapes characters that could break a Markdown link label `[label](url)`.
 */
export function escapeMarkdownLinkLabel(raw: string): string {
  return sanitizeMarkdownText(raw, 240).replace(/([\\[\]])/g, '\\$1');
}

/**
 * Appends a header token to an existing comma-separated `Vary` header without duplicates.
 */
export function appendVaryValue(existing: string | number | string[] | undefined, value: string): string {
  const raw = Array.isArray(existing)
    ? existing.join(', ')
    : typeof existing === 'number'
      ? String(existing)
      : existing || '';
  const parts = raw
    .split(',')
    .map((p) => p.trim())
    .filter(Boolean);
  const lower = new Set(parts.map((p) => p.toLowerCase()));
  if (!lower.has(value.toLowerCase())) {
    parts.push(value);
  }
  return parts.join(', ');
}
