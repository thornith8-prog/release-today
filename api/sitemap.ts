import type { IncomingMessage, ServerResponse } from 'node:http';

const DEFAULT_UPSTREAM = 'https://news-ai-d115c798.fastapicloud.dev';
const DEFAULT_SITE_ORIGIN = 'https://www.releasetoday.online';
const CACHE_FRESH_MS = 10 * 60_000; // 10 minutes
const UPSTREAM_BLOCKING_TIMEOUT_MS = 2_200; // Keep cold-start sitemap responses well under crawler timeouts
const UPSTREAM_BG_TIMEOUT_MS = 8_000;

interface SitemapArticle {
  id?: number;
  title?: string;
  image_url?: string;
  published_at?: string;
}

let cachedArticles: { items: SitemapArticle[]; fetchedAt: number } | null = null;
let bgRefreshInFlight: Promise<void> | null = null;

function escapeXml(value: string): string {
  return value
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&apos;');
}

function isBlockedHost(hostname: string): boolean {
  const host = hostname.toLowerCase().replace(/^\[|\]$/g, '');
  if (
    host === 'localhost' ||
    host === '127.0.0.1' ||
    host === '::1' ||
    host === '0.0.0.0' ||
    host === 'metadata.google.internal' ||
    host.startsWith('127.') ||
    host.startsWith('10.') ||
    host.startsWith('192.168.') ||
    host.startsWith('169.254.') ||
    host.startsWith('fc') ||
    host.startsWith('fd') ||
    host.startsWith('fe80:')
  ) {
    return true;
  }
  const match172 = /^172\.(\d+)\./.exec(host);
  if (match172) {
    const secondOctet = Number(match172[1]);
    if (secondOctet >= 16 && secondOctet <= 31) return true;
  }
  return false;
}

function resolveSiteOrigin(req: IncomingMessage): string {
  const rawHost =
    (Array.isArray(req.headers['x-forwarded-host'])
      ? req.headers['x-forwarded-host'][0]
      : req.headers['x-forwarded-host']) ||
    (Array.isArray(req.headers.host) ? req.headers.host[0] : req.headers.host) ||
    '';

  const cleanHost = rawHost.split(',')[0].trim().toLowerCase();
  if (cleanHost === 'www.releasetoday.online' || cleanHost === 'releasetoday.online') {
    return `https://${cleanHost}`;
  }

  const configured = (
    process.env.SITE_CANONICAL_URL ||
    process.env.SHARE_BASE_URL ||
    ''
  )
    .trim()
    .replace(/\/+$/, '');

  if (configured) {
    try {
      const parsed = new URL(configured);
      if ((parsed.protocol === 'https:' || parsed.protocol === 'http:') && !isBlockedHost(parsed.hostname)) {
        return `${parsed.protocol}//${parsed.host}`;
      }
    } catch {
      // Fallback to default canonical origin
    }
  }

  return DEFAULT_SITE_ORIGIN;
}

function resolveUpstreamBase(): URL | null {
  try {
    const raw = (
      process.env.NEWS_API_URL ||
      process.env.VITE_NEWS_API_URL ||
      DEFAULT_UPSTREAM
    )
      .trim()
      .replace(/\/+$/, '');
    const parsed = new URL(raw);
    if ((parsed.protocol !== 'https:' && parsed.protocol !== 'http:') || isBlockedHost(parsed.hostname)) {
      return null;
    }
    return parsed;
  } catch {
    return null;
  }
}

function toSafeHttpUrl(raw?: string): string | null {
  if (!raw || typeof raw !== 'string') return null;
  try {
    const parsed = new URL(raw.trim());
    if ((parsed.protocol !== 'https:' && parsed.protocol !== 'http:') || isBlockedHost(parsed.hostname)) {
      return null;
    }
    return parsed.toString();
  } catch {
    return null;
  }
}

function toIsoDate(raw?: string): string | null {
  if (!raw) return null;
  const ms = Date.parse(raw);
  if (Number.isNaN(ms)) return null;
  return new Date(ms).toISOString();
}

async function fetchArticlesFromUpstream(timeoutMs: number): Promise<SitemapArticle[] | null> {
  const upstream = resolveUpstreamBase();
  if (!upstream) return null;

  const basePath = upstream.pathname.replace(/\/+$/, '');
  const articlesPath = (
    process.env.NEWS_API_ARTICLES_PATH ||
    process.env.VITE_NEWS_API_ARTICLES_PATH ||
    '/articles'
  ).trim();
  const cleanPath = articlesPath.startsWith('/') ? articlesPath : `/${articlesPath}`;
  const normalizedPath = cleanPath.endsWith('/') ? cleanPath : `${cleanPath}/`;
  const url = new URL(`${basePath}${normalizedPath}?limit=30`, upstream.origin);

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  try {
    const res = await fetch(url.toString(), {
      headers: { Accept: 'application/json' },
      signal: controller.signal,
    });
    if (!res.ok) return null;
    const json = (await res.json()) as { data?: unknown };
    return Array.isArray(json?.data) ? (json.data as SitemapArticle[]) : null;
  } catch {
    return null;
  } finally {
    clearTimeout(timer);
  }
}

function refreshArticlesInBackground(): void {
  if (bgRefreshInFlight) return;
  bgRefreshInFlight = fetchArticlesFromUpstream(UPSTREAM_BG_TIMEOUT_MS)
    .then((items) => {
      if (items && items.length > 0) {
        cachedArticles = { items, fetchedAt: Date.now() };
      }
    })
    .catch(() => {
      // Ignore background refresh errors
    })
    .finally(() => {
      bgRefreshInFlight = null;
    });
}

async function getLatestArticlesFast(): Promise<SitemapArticle[]> {
  if (cachedArticles) {
    const age = Date.now() - cachedArticles.fetchedAt;
    if (age >= CACHE_FRESH_MS) {
      refreshArticlesInBackground();
    }
    return cachedArticles.items;
  }

  const items = await fetchArticlesFromUpstream(UPSTREAM_BLOCKING_TIMEOUT_MS);
  if (items && items.length > 0) {
    cachedArticles = { items, fetchedAt: Date.now() };
    return items;
  }

  // Kick off a longer background warm-up if the first fast fetch timed out
  refreshArticlesInBackground();
  return [];
}

const STATIC_ROUTES: Array<{ path: string; changefreq: string; priority: string }> = [
  { path: '/', changefreq: 'hourly', priority: '1.0' },
  { path: '/markets', changefreq: 'hourly', priority: '0.9' },
  { path: '/more', changefreq: 'hourly', priority: '0.9' },
  { path: '/agent', changefreq: 'daily', priority: '0.9' },
  { path: '/for-fun', changefreq: 'weekly', priority: '0.9' },
  { path: '/about', changefreq: 'monthly', priority: '0.7' },
  { path: '/what-we-do', changefreq: 'monthly', priority: '0.7' },
  { path: '/terms', changefreq: 'yearly', priority: '0.4' },
  { path: '/privacy', changefreq: 'yearly', priority: '0.4' },
];

export default async function handler(req: IncomingMessage, res: ServerResponse): Promise<void> {
  const method = (req.method || 'GET').toUpperCase();
  if (method !== 'GET' && method !== 'HEAD') {
    res.statusCode = 405;
    res.setHeader('Content-Type', 'text/plain; charset=utf-8');
    res.end('Method Not Allowed');
    return;
  }

  const siteOrigin = resolveSiteOrigin(req);
  const nowIso = new Date().toISOString();
  const articles = await getLatestArticlesFast();

  const entries: string[] = [];

  for (const route of STATIC_ROUTES) {
    const loc = `${siteOrigin}${route.path}`;
    entries.push(`  <url>
    <loc>${escapeXml(loc)}</loc>
    <lastmod>${escapeXml(nowIso)}</lastmod>
    <changefreq>${route.changefreq}</changefreq>
    <priority>${route.priority}</priority>
    <xhtml:link rel="alternate" hreflang="km" href="${escapeXml(loc)}" />
    <xhtml:link rel="alternate" hreflang="en" href="${escapeXml(loc)}" />
    <xhtml:link rel="alternate" hreflang="x-default" href="${escapeXml(loc)}" />
  </url>`);
  }

  const seenIds = new Set<number>();
  for (const article of articles) {
    if (typeof article.id !== 'number' || !Number.isInteger(article.id) || article.id <= 0) {
      continue;
    }
    if (seenIds.has(article.id)) continue;
    seenIds.add(article.id);

    const loc = `${siteOrigin}/s/${article.id}`;
    const lastmod = toIsoDate(article.published_at) || nowIso;
    const safeImage = toSafeHttpUrl(article.image_url);
    const title = typeof article.title === 'string' ? article.title.trim() : '';

    const imageBlock = safeImage
      ? `\n    <image:image>\n      <image:loc>${escapeXml(safeImage)}</image:loc>${
          title ? `\n      <image:title>${escapeXml(title.slice(0, 160))}</image:title>` : ''
        }\n    </image:image>`
      : '';

    entries.push(`  <url>
    <loc>${escapeXml(loc)}</loc>
    <lastmod>${escapeXml(lastmod)}</lastmod>
    <changefreq>daily</changefreq>
    <priority>0.8</priority>${imageBlock}
  </url>`);
  }

  const xml = `<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"
        xmlns:xhtml="http://www.w3.org/1999/xhtml"
        xmlns:image="http://www.google.com/schemas/sitemap-image/1.1">
${entries.join('\n')}
</urlset>
`;

  res.statusCode = 200;
  res.setHeader('Content-Type', 'application/xml; charset=utf-8');
  res.setHeader('Cache-Control', 'public, max-age=300, s-maxage=900, stale-while-revalidate=3600');
  res.setHeader('CDN-Cache-Control', 'public, s-maxage=900, stale-while-revalidate=3600');
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.end(method === 'HEAD' ? undefined : xml);
}
