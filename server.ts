import dns from 'node:dns';
import fs from 'node:fs';
import http from 'node:http';
import https from 'node:https';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import zlib from 'node:zlib';
import express, { type Request, type Response } from 'express';
import { isPublicCacheableApiPath } from './src/utils/cacheUtils.ts';
import {
  appendVaryValue,
  isNegotiablePagePath,
  prefersMarkdown,
} from './src/utils/markdownNegotiation.ts';
import { isAllowedAuthRedirectUrl } from './src/utils/oauthUtils.ts';

dns.setDefaultResultOrder('ipv4first');

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const PORT = 3000;
const HOST = '0.0.0.0';
const DEFAULT_UPSTREAM = 'https://news-ai-d115c798.fastapicloud.dev';
const MAX_BODY_BYTES = 1_048_576; // 1 MB
const MAX_MULTIPART_BODY_BYTES = 10_485_760; // 10 MB for profile photo uploads

function resolveForwardContentType(rawHeader: string | string[] | undefined): string {
  const raw = Array.isArray(rawHeader) ? rawHeader[0] : rawHeader;
  const trimmed = typeof raw === 'string' ? raw.trim() : '';
  const lower = trimmed.toLowerCase();
  if (lower.startsWith('multipart/form-data') && /boundary=/.test(lower)) {
    return trimmed;
  }
  if (lower.startsWith('application/json') || lower.startsWith('application/x-www-form-urlencoded')) {
    return trimmed;
  }
  return 'application/json';
}

function loadLocalEnvFiles(): void {
  for (const filename of ['.env.local', '.env']) {
    const filePath = path.join(__dirname, filename);
    if (!fs.existsSync(filePath)) continue;
    try {
      const content = fs.readFileSync(filePath, 'utf8');
      for (const rawLine of content.split(/\r?\n/)) {
        const line = rawLine.trim();
        if (!line || line.startsWith('#')) continue;
        const eqIdx = line.indexOf('=');
        if (eqIdx <= 0) continue;
        const key = line.slice(0, eqIdx).trim();
        let val = line.slice(eqIdx + 1).trim();
        if (
          (val.startsWith('"') && val.endsWith('"')) ||
          (val.startsWith("'") && val.endsWith("'"))
        ) {
          val = val.slice(1, -1);
        }
        if (key && !(key in process.env)) {
          process.env[key] = val;
        }
      }
    } catch {
      // Ignore unreadable local env files
    }
  }
}

loadLocalEnvFiles();

const DEFAULT_ALLOWED_PREFIXES = [
  '/articles',
  '/search',
  '/health',
  '/recommendations',
  '/partners',
  '/settings',
  '/auth/',
  '/search-topic/',
  '/profile',
  '/contact-us',
  '/ads',
  '/memory',
  '/user-prompts',
  '/gold',
  '/crypto',
  '/exchange-rates',
];

const PATH_ENV_KEYS = [
  'NEWS_API_LATEST_PATH',
  'VITE_NEWS_API_LATEST_PATH',
  'NEWS_API_PARTNERS_PATH',
  'VITE_NEWS_API_PARTNERS_PATH',
  'NEWS_API_SEARCH_PATH',
  'VITE_NEWS_API_SEARCH_PATH',
  'NEWS_API_REGISTER_PATH',
  'VITE_NEWS_API_REGISTER_PATH',
  'NEWS_API_VERIFY_EMAIL_PATH',
  'VITE_NEWS_API_VERIFY_EMAIL_PATH',
  'NEWS_API_RESEND_OTP_PATH',
  'VITE_NEWS_API_RESEND_OTP_PATH',
  'NEWS_API_LOGIN_PATH',
  'VITE_NEWS_API_LOGIN_PATH',
  'NEWS_API_REFRESH_PATH',
  'VITE_NEWS_API_REFRESH_PATH',
  'NEWS_API_AUTH_ME_PATH',
  'VITE_NEWS_API_AUTH_ME_PATH',
  'NEWS_API_AUTH_ACCOUNT_PATH',
  'VITE_NEWS_API_AUTH_ACCOUNT_PATH',
  'NEWS_API_SET_NEW_PASSWORD_PATH',
  'VITE_NEWS_API_SET_NEW_PASSWORD_PATH',
  'NEWS_API_TOPICS_PATH',
  'VITE_NEWS_API_TOPICS_PATH',
  'NEWS_API_SETTINGS_PATH',
  'VITE_NEWS_API_SETTINGS_PATH',
  'NEWS_API_PROFILE_PATH',
  'VITE_NEWS_API_PROFILE_PATH',
  'NEWS_API_CONTACT_US_PATH',
  'VITE_NEWS_API_CONTACT_US_PATH',
  'NEWS_API_ADS_PATH',
  'VITE_NEWS_API_ADS_PATH',
  'NEWS_API_MEMORY_PATH',
  'VITE_NEWS_API_MEMORY_PATH',
  'NEWS_API_ARTICLES_PATH',
  'VITE_NEWS_API_ARTICLES_PATH',
  'NEWS_API_USER_PROMPTS_PATH',
  'VITE_NEWS_API_USER_PROMPTS_PATH',
  'NEWS_API_GOLD_PATH',
  'VITE_NEWS_API_GOLD_PATH',
  'NEWS_API_CRYPTO_PATH',
  'VITE_NEWS_API_CRYPTO_PATH',
  'NEWS_API_EXCHANGE_RATES_PATH',
  'VITE_NEWS_API_EXCHANGE_RATES_PATH',
  'NEWS_API_GOOGLE_LOGIN_PATH',
  'VITE_NEWS_API_GOOGLE_LOGIN_PATH',
  'NEWS_API_TELEGRAM_LOGIN_PATH',
  'VITE_NEWS_API_TELEGRAM_LOGIN_PATH',
];

function getAllowedPrefixes(): string[] {
  const prefixes = new Set<string>(DEFAULT_ALLOWED_PREFIXES);
  for (const key of PATH_ENV_KEYS) {
    const raw = process.env[key]?.trim();
    if (!raw || !raw.startsWith('/') || raw.includes('..') || raw.includes('\\') || raw.startsWith('//')) {
      continue;
    }
    const normalized = raw.length > 1 ? raw.replace(/\/+$/, '') : raw;
    prefixes.add(normalized);
  }
  return Array.from(prefixes);
}

function resolveUpstreamBase(): URL {
  const raw = (
    process.env.NEWS_API_URL ||
    process.env.VITE_NEWS_API_URL ||
    DEFAULT_UPSTREAM
  )
    .trim()
    .replace(/\/+$/, '');

  const parsed = new URL(raw);
  if (parsed.protocol !== 'https:' && parsed.protocol !== 'http:') {
    throw new Error('Unsupported upstream protocol');
  }
  const host = parsed.hostname.toLowerCase();
  if (host === '169.254.169.254' || host.startsWith('169.254.') || host === 'metadata.google.internal') {
    throw new Error('Blocked upstream host');
  }
  return parsed;
}

function resolveTimeoutMs(): number {
  const raw = process.env.NEWS_API_TIMEOUT || process.env.VITE_NEWS_API_TIMEOUT || '30';
  const sec = parseInt(raw.trim(), 10);
  if (!Number.isFinite(sec) || sec <= 0) return 30_000;
  return Math.min(Math.max(sec, 5), 55) * 1000;
}

const UPSTREAM_BASE = resolveUpstreamBase();
const UPSTREAM_BASE_PATH = UPSTREAM_BASE.pathname.replace(/\/+$/, '');
const ALLOWED_PREFIXES = getAllowedPrefixes();
const PROXY_TIMEOUT_MS = resolveTimeoutMs();

const HTTP_AGENT = new http.Agent({ keepAlive: true, maxSockets: 16 });
const HTTPS_AGENT = new https.Agent({ keepAlive: true, maxSockets: 16 });

const PUBLIC_CACHE_FRESH_MS = 60_000;
const PUBLIC_CACHE_STALE_MS = 30 * 60_000;
const PUBLIC_CACHE_MAX_ENTRIES = 64;
const PUBLIC_CACHE_MAX_BODY_BYTES = 524_288; // 512 KB
const GZIP_MIN_BYTES = 1024;

interface CachedPublicResponse {
  body: Buffer;
  gzipBody?: Buffer;
  contentType: string;
  updatedAt: number;
}

const publicSwrCache = new Map<string, CachedPublicResponse>();
const inFlightPublicRefreshes = new Set<string>();

function acceptsGzip(req: Request): boolean {
  const header = req.headers['accept-encoding'];
  const raw = Array.isArray(header) ? header.join(',') : header || '';
  return /\bgzip\b/i.test(raw);
}

function isCompressibleContentType(contentType: string | string[] | undefined): boolean {
  const raw = (Array.isArray(contentType) ? contentType[0] : contentType || '').toLowerCase();
  return (
    raw.includes('application/json') ||
    raw.includes('text/') ||
    raw.includes('application/javascript') ||
    raw.includes('application/xml') ||
    raw.includes('image/svg+xml')
  );
}

function createCachedEntry(body: Buffer, contentType: string): CachedPublicResponse {
  const gzipBody =
    body.length >= GZIP_MIN_BYTES && isCompressibleContentType(contentType)
      ? zlib.gzipSync(body, { level: 6 })
      : undefined;
  return {
    body,
    gzipBody,
    contentType,
    updatedAt: Date.now(),
  };
}

function putPublicCache(key: string, entry: CachedPublicResponse): void {
  if (publicSwrCache.has(key)) {
    publicSwrCache.delete(key);
  } else if (publicSwrCache.size >= PUBLIC_CACHE_MAX_ENTRIES) {
    const oldestKey = publicSwrCache.keys().next().value;
    if (oldestKey !== undefined) {
      publicSwrCache.delete(oldestKey);
    }
  }
  publicSwrCache.set(key, entry);
}

function resolveAcceptLanguageHeader(
  rawHeader: string | string[] | undefined,
): 'en' | 'km' | undefined {
  const raw = (Array.isArray(rawHeader) ? rawHeader[0] : rawHeader || '')
    .trim()
    .toLowerCase();
  if (raw.startsWith('km')) return 'km';
  if (raw.startsWith('en')) return 'en';
  return undefined;
}

function refreshPublicCacheInBackground(
  cacheKey: string,
  targetUrl: URL,
  acceptLanguage?: 'en' | 'km',
): void {
  if (inFlightPublicRefreshes.has(cacheKey)) return;
  inFlightPublicRefreshes.add(cacheKey);

  const isHttps = targetUrl.protocol === 'https:';
  const transport = isHttps ? https : http;
  const agent = isHttps ? HTTPS_AGENT : HTTP_AGENT;
  const reqHeaders: Record<string, string> = {
    Accept: 'application/json',
  };
  if (acceptLanguage) {
    reqHeaders['Accept-Language'] = acceptLanguage;
  }

  const bgReq = transport.request(
    {
      hostname: targetUrl.hostname,
      port: targetUrl.port || (isHttps ? 443 : 80),
      path: `${targetUrl.pathname}${targetUrl.search}`,
      method: 'GET',
      headers: reqHeaders,
      family: 4,
      agent,
      timeout: PROXY_TIMEOUT_MS,
    },
    (upstreamRes) => {
      if (upstreamRes.statusCode !== 200) {
        upstreamRes.resume();
        inFlightPublicRefreshes.delete(cacheKey);
        return;
      }
      const chunks: Buffer[] = [];
      let total = 0;
      let tooBig = false;
      upstreamRes.on('data', (chunk: Buffer) => {
        total += chunk.length;
        if (total > PUBLIC_CACHE_MAX_BODY_BYTES) {
          tooBig = true;
          return;
        }
        chunks.push(chunk);
      });
      upstreamRes.on('end', () => {
        inFlightPublicRefreshes.delete(cacheKey);
        if (!tooBig && chunks.length > 0) {
          const ctHeader = upstreamRes.headers['content-type'];
          const contentType = Array.isArray(ctHeader)
            ? ctHeader[0] || 'application/json'
            : ctHeader || 'application/json';
          putPublicCache(cacheKey, createCachedEntry(Buffer.concat(chunks), contentType));
        }
      });
      upstreamRes.on('error', () => {
        inFlightPublicRefreshes.delete(cacheKey);
      });
    },
  );

  bgReq.on('timeout', () => {
    bgReq.destroy(new Error('Background refresh timeout'));
  });
  bgReq.on('error', () => {
    inFlightPublicRefreshes.delete(cacheKey);
  });
  bgReq.end();
}

const STARTUP_WARM_PATHS: Array<{ path: string; acceptLanguage?: 'en' | 'km' }> = [
  { path: '/recommendations/?page=1&limit=12&explain=true', acceptLanguage: 'en' },
  { path: '/recommendations/?page=1&limit=12&explain=true', acceptLanguage: 'km' },
  { path: '/recommendations/?page=1&limit=10&explain=true', acceptLanguage: 'en' },
  { path: '/recommendations/?page=1&limit=10&explain=true', acceptLanguage: 'km' },
  { path: '/partners?page=1&limit=6' },
  { path: '/settings' },
  { path: '/ads' },
];

function warmPublicCaches(): void {
  for (const item of STARTUP_WARM_PATHS) {
    const targetUrl = new URL(`${UPSTREAM_BASE_PATH}${item.path}`, UPSTREAM_BASE.origin);
    const cacheKey = `${targetUrl.pathname}${targetUrl.search}|lang=${item.acceptLanguage ?? 'default'}`;
    refreshPublicCacheInBackground(cacheKey, targetUrl, item.acceptLanguage);
  }
}

function isAllowedPath(reqPath: string): boolean {
  if (!reqPath.startsWith('/') || reqPath.startsWith('//') || reqPath.includes('..') || reqPath.includes('\\')) {
    return false;
  }
  return ALLOWED_PREFIXES.some((prefix) => reqPath.startsWith(prefix));
}

function proxyRequest(req: Request, res: Response, upstreamPathAndQuery: string): void {
  const [rawPathOnly = '/', rawQuery = ''] = upstreamPathAndQuery.split('?');
  if (!isAllowedPath(rawPathOnly)) {
    res.status(403).json({ detail: 'Forbidden proxy path.' });
    return;
  }

  const method = req.method.toUpperCase();
  if (method !== 'GET' && method !== 'POST' && method !== 'PUT' && method !== 'DELETE') {
    res.status(405).json({ detail: 'Method not allowed.' });
    return;
  }

  const targetUrl = new URL(
    `${UPSTREAM_BASE_PATH}${rawPathOnly}${rawQuery ? `?${rawQuery}` : ''}`,
    UPSTREAM_BASE.origin,
  );

  const resolvedRelPath =
    UPSTREAM_BASE_PATH && targetUrl.pathname.startsWith(UPSTREAM_BASE_PATH)
      ? targetUrl.pathname.slice(UPSTREAM_BASE_PATH.length) || '/'
      : targetUrl.pathname;

  if (targetUrl.origin !== UPSTREAM_BASE.origin || !isAllowedPath(resolvedRelPath)) {
    res.status(403).json({ detail: 'Forbidden proxy path.' });
    return;
  }
  if (method === 'GET' && resolvedRelPath.replace(/\/+$/, '') === '/auth/telegram/login') {
    res.status(405).json({ detail: 'Use POST /auth/telegram/login with Telegram Login Widget payload.' });
    return;
  }

  const isHttps = targetUrl.protocol === 'https:';
  const transport = isHttps ? https : http;
  const agent = isHttps ? HTTPS_AGENT : HTTP_AGENT;

  const headers: Record<string, string> = {
    Accept: 'application/json',
  };

  const authHeader = req.headers.authorization;
  const hasAuthHeader = typeof authHeader === 'string' && authHeader.length > 0;
  if (hasAuthHeader) {
    headers['Authorization'] = authHeader;
  }

  const userIdHeader = req.headers['x-user-id'];
  const hasUserIdHeader = typeof userIdHeader === 'string' && userIdHeader.length > 0;
  if (hasUserIdHeader) {
    headers['X-User-Id'] = userIdHeader;
  }

  const acceptLanguage = resolveAcceptLanguageHeader(req.headers['accept-language']);
  if (acceptLanguage) {
    headers['Accept-Language'] = acceptLanguage;
  }

  const isCacheablePublicGet =
    method === 'GET' &&
    !hasAuthHeader &&
    !hasUserIdHeader &&
    isPublicCacheableApiPath(resolvedRelPath);
  const cacheKey = `${targetUrl.pathname}${targetUrl.search}|lang=${acceptLanguage ?? 'default'}`;

  if (isCacheablePublicGet) {
    const cached = publicSwrCache.get(cacheKey);
    if (cached) {
      const age = Date.now() - cached.updatedAt;
      if (age <= PUBLIC_CACHE_STALE_MS) {
        res.status(200);
        res.setHeader('Content-Type', cached.contentType);
        res.setHeader('Cache-Control', 'public, max-age=20, stale-while-revalidate=120');
        res.setHeader('Vary', 'Accept-Encoding, Accept-Language');
        res.setHeader('X-Cache', age < PUBLIC_CACHE_FRESH_MS ? 'HIT' : 'STALE');
        if (cached.gzipBody && acceptsGzip(req)) {
          res.setHeader('Content-Encoding', 'gzip');
          res.setHeader('Content-Length', String(cached.gzipBody.length));
          res.end(cached.gzipBody);
        } else {
          res.setHeader('Content-Length', String(cached.body.length));
          res.end(cached.body);
        }
        if (age >= PUBLIC_CACHE_FRESH_MS) {
          refreshPublicCacheInBackground(cacheKey, targetUrl, acceptLanguage);
        }
        return;
      }
      publicSwrCache.delete(cacheKey);
    }
  }

  const requestContentType = resolveForwardContentType(req.headers['content-type']);
  const maxAllowedBodyBytes = requestContentType.toLowerCase().startsWith('multipart/form-data')
    ? MAX_MULTIPART_BODY_BYTES
    : MAX_BODY_BYTES;

  const bodyChunks: Buffer[] = [];
  let totalBytes = 0;
  let bodyTooLarge = false;

  req.on('data', (chunk: Buffer) => {
    totalBytes += chunk.length;
    if (totalBytes > maxAllowedBodyBytes) {
      bodyTooLarge = true;
      return;
    }
    bodyChunks.push(chunk);
  });

  req.on('error', () => {
    if (!res.headersSent) {
      res.status(400).json({ detail: 'Invalid request stream.' });
    }
  });

  req.on('end', () => {
    if (bodyTooLarge) {
      if (!res.headersSent) {
        res.status(413).json({ detail: 'Request payload too large.' });
      }
      return;
    }

    const hasBodyMethod = method === 'POST' || method === 'PUT';
    const bodyBuffer = Buffer.concat(bodyChunks);
    if (hasBodyMethod && bodyBuffer.length > 0) {
      headers['Content-Type'] = requestContentType;
      headers['Content-Length'] = String(bodyBuffer.length);
    }

    const upstreamReq = transport.request(
      {
        hostname: targetUrl.hostname,
        port: targetUrl.port || (isHttps ? 443 : 80),
        path: `${targetUrl.pathname}${targetUrl.search}`,
        method,
        headers,
        family: 4,
        agent,
        timeout: PROXY_TIMEOUT_MS,
      },
      (upstreamRes) => {
        const statusCode = upstreamRes.statusCode || 502;
        if (
          statusCode >= 300 &&
          statusCode < 400 &&
          resolvedRelPath.startsWith('/auth/')
        ) {
          const rawLocation = upstreamRes.headers['location'];
          const loc = Array.isArray(rawLocation) ? rawLocation[0] : rawLocation;
          if (loc) {
            try {
              const redirectUrl = new URL(loc, targetUrl).toString();
              if (isAllowedAuthRedirectUrl(redirectUrl)) {
                res.status(statusCode);
                res.setHeader('Location', redirectUrl);
                res.setHeader('Cache-Control', 'private, no-store');
                upstreamRes.resume();
                res.end();
                return;
              }
            } catch {
              // Reject malformed redirect header
            }
          }
          upstreamRes.resume();
          res.status(502).json({ detail: 'Invalid authentication redirect target.' });
          return;
        }

        res.status(statusCode);
        const ct = upstreamRes.headers['content-type'];
        if (ct) {
          res.setHeader('Content-Type', ct);
        }

        if (isCacheablePublicGet && statusCode === 200) {
          res.setHeader('Cache-Control', 'public, max-age=20, stale-while-revalidate=120');
          res.setHeader('Vary', 'Accept-Encoding, Accept-Language');
          res.setHeader('X-Cache', 'MISS');
          const resChunks: Buffer[] = [];
          let resSize = 0;
          let cacheOverflow = false;
          upstreamRes.on('data', (chunk: Buffer) => {
            if (!cacheOverflow) {
              resSize += chunk.length;
              if (resSize > PUBLIC_CACHE_MAX_BODY_BYTES) {
                cacheOverflow = true;
                resChunks.length = 0;
              } else {
                resChunks.push(chunk);
              }
            }
          });
          upstreamRes.on('end', () => {
            if (!cacheOverflow && resChunks.length > 0) {
              const contentType = Array.isArray(ct)
                ? ct[0] || 'application/json'
                : ct || 'application/json';
              putPublicCache(cacheKey, createCachedEntry(Buffer.concat(resChunks), contentType));
            }
          });
        }

        if (
          method !== 'GET' ||
          hasAuthHeader ||
          hasUserIdHeader ||
          resolvedRelPath.startsWith('/auth/') ||
          resolvedRelPath === '/memory' ||
          resolvedRelPath.startsWith('/memory/') ||
          resolvedRelPath === '/user-prompts' ||
          resolvedRelPath.startsWith('/user-prompts/')
        ) {
          res.setHeader('Cache-Control', 'private, no-store');
        }

        const upstreamEncoding = upstreamRes.headers['content-encoding'];
        const shouldGzipStream =
          !upstreamEncoding && acceptsGzip(req) && isCompressibleContentType(ct);
        if (shouldGzipStream) {
          res.setHeader('Content-Encoding', 'gzip');
          res.setHeader(
            'Vary',
            isCacheablePublicGet ? 'Accept-Encoding, Accept-Language' : 'Accept-Encoding',
          );
          const gzip = zlib.createGzip({ level: 6 });
          upstreamRes.pipe(gzip).pipe(res);
        } else {
          upstreamRes.pipe(res);
        }
      },
    );

    res.on('close', () => {
      if (!res.writableEnded) {
        upstreamReq.destroy();
      }
    });

    upstreamReq.on('timeout', () => {
      upstreamReq.destroy(new Error('Upstream timeout'));
    });

    upstreamReq.on('error', () => {
      if (!res.headersSent) {
        res.status(502).json({ detail: 'Upstream service unavailable.' });
      }
    });

    if (hasBodyMethod && bodyBuffer.length > 0) {
      upstreamReq.write(bodyBuffer);
    }
    upstreamReq.end();
  });
}

type RouteHandler = (req: Request, res: Response) => unknown;

function createLazyHandler(loader: () => Promise<{ default: RouteHandler }>): RouteHandler {
  let pending: Promise<RouteHandler> | null = null;
  return (req, res) => {
    if (!pending) {
      pending = loader().then((mod) => mod.default);
    }
    void pending
      .then((handler) => handler(req, res))
      .catch(() => {
        pending = null;
        if (!res.headersSent) {
          res.status(500).json({ detail: 'Route handler unavailable.' });
        }
      });
  };
}

const STATIC_COMPRESSIBLE_MIME: Record<string, string> = {
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.html': 'text/html; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.json': 'application/json; charset=utf-8',
  '.webmanifest': 'application/manifest+json; charset=utf-8',
  '.txt': 'text/plain; charset=utf-8',
  '.xml': 'application/xml; charset=utf-8',
};

async function startServer(): Promise<void> {
  const app = express();
  app.set('trust proxy', 1);
  app.disable('x-powered-by');

  const sitemapHandler = createLazyHandler(() => import('./api/sitemap.ts'));
  const shareHandler = createLazyHandler(() => import('./api/share.ts'));
  const markdownHandler = createLazyHandler(() => import('./api/markdown.ts'));
  const imageHandler = createLazyHandler(() => import('./api/image.ts'));
  const khmerTtsHandler = createLazyHandler(() => import('./api/khmer-tts.ts'));
  const meetingHandler = createLazyHandler(() => import('./api/meeting.ts'));
  const meetingSummaryHandler = createLazyHandler(() => import('./api/meeting-summary.ts'));
  const botHandler = createLazyHandler(() => import('./api/bot.ts'));
  const regionHandler = createLazyHandler(() => import('./api/region.ts'));

  app.get('/sitemap.xml', sitemapHandler);
  app.get('/s/:id', shareHandler);
  app.all('/api/markdown', markdownHandler);

  app.get('/api/__proxy_health', (_req, res) => {
    res.json({ status: 'ok' });
  });

  app.get('/api/region', regionHandler);
  app.get('/api/image', imageHandler);
  app.all('/api/khmer-tts', khmerTtsHandler);
  app.all('/api/meeting', meetingHandler);
  app.all(['/api/meeting-summary', '/api/meeting/summary'], meetingSummaryHandler);
  app.all(
    ['/api/v1/status', '/api/v1/join', '/api/v1/leave', '/api/bot', '/api/bot/:action'],
    botHandler,
  );

  app.all(['/auth/linkedin/login', '/auth/linkedin/login/'], (req, res) => {
    proxyRequest(req, res, req.originalUrl || req.url || '/auth/linkedin/login');
  });

  app.use('/api', (req, res) => {
    proxyRequest(req, res, req.url || '/');
  });

  // Markdown for Agents content negotiation: serve clean Markdown when Accept prefers text/markdown
  app.use((req, res, next) => {
    const method = req.method.toUpperCase();
    if ((method === 'GET' || method === 'HEAD') && isNegotiablePagePath(req.path)) {
      res.setHeader('Vary', appendVaryValue(res.getHeader('Vary'), 'Accept'));
      if (prefersMarkdown(req.headers.accept)) {
        markdownHandler(req, res);
        return;
      }
    }
    next();
  });

  let viteServer: { close: () => Promise<void> } | null = null;
  const isProd = process.env.NODE_ENV === 'production';

  if (!isProd) {
    const viteReadyPromise = import('vite').then(({ createServer }) =>
      createServer({
        server: {
          middlewareMode: true,
          hmr: false,
          ws: false,
        },
        appType: 'spa',
      }),
    );
    viteReadyPromise
      .then((vite) => {
        viteServer = vite;
      })
      .catch((err) => {
        console.error('Failed to initialize Vite dev middleware:', err);
        process.exit(1);
      });

    app.use((req, res, next) => {
      void viteReadyPromise
        .then((vite) => {
          vite.middlewares(req, res, next);
        })
        .catch(next);
    });
  } else {
    const distDir = path.join(__dirname, 'dist');
    const distPrefix = `${distDir}${path.sep}`;

    app.use((req, res, next) => {
      if ((req.method !== 'GET' && req.method !== 'HEAD') || req.headers.range || !acceptsGzip(req)) {
        next();
        return;
      }
      const ext = path.extname(req.path).toLowerCase();
      const mime = STATIC_COMPRESSIBLE_MIME[ext];
      if (!mime) {
        next();
        return;
      }
      let decodedPath: string;
      try {
        decodedPath = decodeURIComponent(req.path);
      } catch {
        next();
        return;
      }
      const candidate = path.resolve(distDir, `.${decodedPath}`);
      if (!candidate.startsWith(distPrefix)) {
        next();
        return;
      }
      fs.stat(candidate, (err, stats) => {
        if (err || !stats.isFile() || stats.size < GZIP_MIN_BYTES) {
          next();
          return;
        }
        const etag = `W/"${stats.size.toString(16)}-${Math.floor(stats.mtimeMs).toString(16)}"`;
        if (req.headers['if-none-match'] === etag) {
          res.status(304).end();
          return;
        }
        const rel = path.relative(distDir, candidate).split(path.sep).join('/');
        if (rel.startsWith('assets/') || rel.startsWith('fonts/')) {
          res.setHeader('Cache-Control', 'public, max-age=31536000, immutable');
        }
        res.setHeader('Content-Type', mime);
        res.setHeader('Content-Encoding', 'gzip');
        res.setHeader('Vary', appendVaryValue(res.getHeader('Vary'), 'Accept-Encoding'));
        res.setHeader('ETag', etag);
        if (req.method === 'HEAD') {
          res.status(200).end();
          return;
        }
        const stream = fs.createReadStream(candidate);
        stream.on('error', () => {
          if (!res.headersSent) next();
        });
        stream.pipe(zlib.createGzip({ level: 6 })).pipe(res);
      });
    });

    app.use(
      express.static(distDir, {
        setHeaders(res, filePath) {
          const rel = path.relative(distDir, filePath).split(path.sep).join('/');
          if (rel.startsWith('assets/') || rel.startsWith('fonts/')) {
            res.setHeader('Cache-Control', 'public, max-age=31536000, immutable');
          }
        },
      }),
    );
    const spaEntryPath = fs.existsSync(path.join(distDir, 'index.html'))
      ? path.join(distDir, 'index.html')
      : path.join(distDir, '_app.html');
    app.get('*', (_req, res) => {
      res.sendFile(spaEntryPath);
    });
  }

  const httpServer = app.listen(PORT, HOST, () => {
    console.log(`Release Today server listening on http://${HOST}:${PORT}`);
    setTimeout(warmPublicCaches, 150);
  });

  const shutdown = () => {
    httpServer.close(() => {
      void viteServer?.close().finally(() => process.exit(0));
    });
    setTimeout(() => process.exit(0), 2000).unref();
  };
  process.once('SIGTERM', shutdown);
  process.once('SIGINT', shutdown);
}

startServer().catch((err) => {
  console.error('Failed to start Release Today server:', err);
  process.exit(1);
});
