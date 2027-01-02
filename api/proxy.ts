import type { IncomingMessage, ServerResponse } from 'node:http';

const DEFAULT_UPSTREAM = 'https://news-ai-d115c798.fastapicloud.dev';
const MAX_BODY_BYTES = 1_048_576; // 1 MB
const MAX_MULTIPART_BODY_BYTES = 10_485_760; // 10 MB for profile photo uploads

export const config = {
  api: {
    bodyParser: false,
  },
};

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
];

type VercelRequest = IncomingMessage & {
  body?: unknown;
  query?: Record<string, string | string[] | undefined>;
};

function sendJson(res: ServerResponse, statusCode: number, payload: Record<string, unknown>): void {
  res.statusCode = statusCode;
  res.setHeader('Content-Type', 'application/json; charset=utf-8');
  res.end(JSON.stringify(payload));
}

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

function isAllowedRelativePath(relPath: string, allowedPrefixes: string[]): boolean {
  if (!relPath.startsWith('/') || relPath.startsWith('//') || relPath.includes('..') || relPath.includes('\\')) {
    return false;
  }
  return allowedPrefixes.some((prefix) => relPath.startsWith(prefix));
}

function isPublicCacheablePath(relPath: string): boolean {
  const normalized = relPath.length > 1 ? relPath.replace(/\/+$/, '') : relPath;
  if (normalized === '/ads') return true;
  if (normalized === '/articles' || normalized.startsWith('/articles/')) return true;
  if (normalized === '/recommendations' || normalized.startsWith('/recommendations/')) return true;
  if (normalized === '/partners' || normalized.startsWith('/partners/')) return true;
  if (normalized === '/settings' || normalized.startsWith('/settings/')) return true;
  return false;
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
    if (secondOctet >= 16 && secondOctet <= 31) {
      return true;
    }
  }
  return false;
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
  if (isBlockedHost(parsed.hostname)) {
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

async function readRequestBody(req: VercelRequest, maxBytes: number): Promise<Buffer | null> {
  if (req.body !== undefined && req.body !== null) {
    if (Buffer.isBuffer(req.body)) {
      if (req.body.length > maxBytes) throw new Error('PAYLOAD_TOO_LARGE');
      return req.body;
    }
    if (typeof req.body === 'string') {
      const buf = Buffer.from(req.body, 'utf8');
      if (buf.length > maxBytes) throw new Error('PAYLOAD_TOO_LARGE');
      return buf;
    }
    const buf = Buffer.from(JSON.stringify(req.body), 'utf8');
    if (buf.length > maxBytes) throw new Error('PAYLOAD_TOO_LARGE');
    return buf;
  }

  const chunks: Buffer[] = [];
  let total = 0;
  for await (const chunk of req) {
    const buf = Buffer.isBuffer(chunk) ? chunk : Buffer.from(chunk);
    total += buf.length;
    if (total > maxBytes) {
      throw new Error('PAYLOAD_TOO_LARGE');
    }
    chunks.push(buf);
  }
  return chunks.length > 0 ? Buffer.concat(chunks) : null;
}

function extractUpstreamPath(req: VercelRequest, parsedReqUrl: URL): string {
  const fromSearch = parsedReqUrl.searchParams.get('__path');
  parsedReqUrl.searchParams.delete('__path');

  let rawPath = fromSearch?.trim() || '';

  if (!rawPath && req.query?.__path) {
    rawPath = Array.isArray(req.query.__path)
      ? req.query.__path.join('/')
      : String(req.query.__path);
  }

  if (!rawPath && parsedReqUrl.pathname.startsWith('/api/')) {
    const sub = parsedReqUrl.pathname.slice('/api/'.length);
    if (sub && sub !== 'proxy') {
      rawPath = sub;
    }
  }

  const originalUrlHeader =
    req.headers['x-vercel-original-url'] || req.headers['x-invoke-path'];
  const originalUrlStr = Array.isArray(originalUrlHeader)
    ? originalUrlHeader[0]
    : originalUrlHeader;

  if (!rawPath && typeof originalUrlStr === 'string' && originalUrlStr.length > 0) {
    try {
      const origParsed = new URL(originalUrlStr, 'http://localhost');
      if (origParsed.pathname.startsWith('/api/')) {
        const sub = origParsed.pathname.slice('/api/'.length);
        if (sub && sub !== 'proxy') {
          rawPath = sub;
        }
      }
    } catch {
      // Ignore malformed header
    }
  }

  // Preserve trailing slash when the original browser request had one (e.g. /api/recommendations/)
  if (rawPath && !rawPath.endsWith('/') && typeof originalUrlStr === 'string') {
    try {
      const origParsed = new URL(originalUrlStr, 'http://localhost');
      if (origParsed.pathname.endsWith('/')) {
        rawPath = `${rawPath}/`;
      }
    } catch {
      // Ignore malformed header
    }
  }

  return rawPath.replace(/^\/+/, '');
}

export default async function handler(req: VercelRequest, res: ServerResponse): Promise<void> {
  const method = (req.method || 'GET').toUpperCase();
  if (method !== 'GET' && method !== 'POST' && method !== 'PUT' && method !== 'DELETE') {
    sendJson(res, 405, { detail: 'Method not allowed.' });
    return;
  }

  const parsedReqUrl = new URL(req.url || '/', 'http://localhost');
  const trimmedPath = extractUpstreamPath(req, parsedReqUrl);
  if (!trimmedPath) {
    sendJson(res, 404, { detail: 'API route not found.' });
    return;
  }

  if (trimmedPath === '__proxy_health') {
    sendJson(res, 200, { status: 'ok' });
    return;
  }

  if (trimmedPath.includes('..') || trimmedPath.includes('\\')) {
    sendJson(res, 403, { detail: 'Forbidden proxy path.' });
    return;
  }

  let upstreamBase: URL;
  try {
    upstreamBase = resolveUpstreamBase();
  } catch {
    sendJson(res, 500, { detail: 'API proxy configuration error.' });
    return;
  }

  const allowedPrefixes = getAllowedPrefixes();
  const basePath = upstreamBase.pathname.replace(/\/+$/, '');
  const relativePath = `/${trimmedPath}`;
  const forwardQuery = parsedReqUrl.searchParams.toString();
  const targetUrl = new URL(
    `${basePath}${relativePath}${forwardQuery ? `?${forwardQuery}` : ''}`,
    upstreamBase.origin,
  );

  const resolvedRelPath =
    basePath && targetUrl.pathname.startsWith(basePath)
      ? targetUrl.pathname.slice(basePath.length) || '/'
      : targetUrl.pathname;

  if (targetUrl.origin !== upstreamBase.origin || !isAllowedRelativePath(resolvedRelPath, allowedPrefixes)) {
    sendJson(res, 403, { detail: 'Forbidden proxy path.' });
    return;
  }
  if (method === 'GET' && resolvedRelPath.replace(/\/+$/, '') === '/auth/telegram/login') {
    sendJson(res, 405, { detail: 'Use POST /auth/telegram/login with Telegram Login Widget payload.' });
    return;
  }

  const headers: Record<string, string> = {
    Accept: 'application/json',
  };

  const authHeader = req.headers.authorization;
  if (typeof authHeader === 'string' && authHeader.length > 0) {
    headers['Authorization'] = authHeader;
  }

  const userIdHeader = req.headers['x-user-id'];
  if (typeof userIdHeader === 'string' && userIdHeader.length > 0) {
    headers['X-User-Id'] = userIdHeader;
  }

  const rawAcceptLanguage = req.headers['accept-language'];
  const acceptLanguage = (
    Array.isArray(rawAcceptLanguage) ? rawAcceptLanguage[0] : rawAcceptLanguage || ''
  )
    .trim()
    .toLowerCase();
  if (acceptLanguage.startsWith('km')) {
    headers['Accept-Language'] = 'km';
  } else if (acceptLanguage.startsWith('en')) {
    headers['Accept-Language'] = 'en';
  }

  const hasBodyMethod = method === 'POST' || method === 'PUT';
  const requestContentType = resolveForwardContentType(req.headers['content-type']);
  const maxAllowedBodyBytes = requestContentType.toLowerCase().startsWith('multipart/form-data')
    ? MAX_MULTIPART_BODY_BYTES
    : MAX_BODY_BYTES;
  let bodyBuffer: Buffer | null = null;
  if (hasBodyMethod) {
    try {
      bodyBuffer = await readRequestBody(req, maxAllowedBodyBytes);
    } catch (err) {
      if (err instanceof Error && err.message === 'PAYLOAD_TOO_LARGE') {
        sendJson(res, 413, { detail: 'Request payload too large.' });
        return;
      }
      sendJson(res, 400, { detail: 'Invalid request stream.' });
      return;
    }
    if (bodyBuffer && bodyBuffer.length > 0) {
      headers['Content-Type'] = requestContentType;
    }
  }

  const timeoutMs = resolveTimeoutMs();
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);

  try {
    const fetchInit: RequestInit = {
      method,
      headers,
      body: hasBodyMethod && bodyBuffer && bodyBuffer.length > 0 ? new Uint8Array(bodyBuffer) : undefined,
      signal: controller.signal,
      redirect: 'manual',
    };

    let upstreamRes = await fetch(targetUrl.toString(), fetchInit);

    // Follow at most one same-origin redirect (e.g. FastAPI trailing-slash normalization)
    // or forward external HTTPS Location headers on /auth/ OAuth redirect=true calls
    if (
      upstreamRes.status === 301 ||
      upstreamRes.status === 302 ||
      upstreamRes.status === 307 ||
      upstreamRes.status === 308
    ) {
      const loc = upstreamRes.headers.get('location');
      if (loc) {
        try {
          const redirectUrl = new URL(loc, targetUrl);
          const redirectRelPath =
            basePath && redirectUrl.pathname.startsWith(basePath)
              ? redirectUrl.pathname.slice(basePath.length) || '/'
              : redirectUrl.pathname;
          if (
            redirectUrl.origin === upstreamBase.origin &&
            isAllowedRelativePath(redirectRelPath, allowedPrefixes) &&
            !resolvedRelPath.startsWith('/auth/')
          ) {
            upstreamRes = await fetch(redirectUrl.toString(), fetchInit);
          } else if (
            resolvedRelPath.startsWith('/auth/') &&
            redirectUrl.protocol === 'https:' &&
            !isBlockedHost(redirectUrl.hostname)
          ) {
            res.statusCode = upstreamRes.status;
            res.setHeader('Location', redirectUrl.toString());
            res.setHeader('Cache-Control', 'private, no-store');
            res.setHeader('Vercel-CDN-Cache-Control', 'private, no-store');
            res.end();
            return;
          }
        } catch {
          // Ignore malformed redirect URL
        }
      }
    }

    res.statusCode = upstreamRes.status;
    const contentType = upstreamRes.headers.get('content-type');
    if (contentType) {
      res.setHeader('Content-Type', contentType);
    }
    const hasAuthHeaders = Boolean(headers['Authorization'] || headers['X-User-Id']);
    const isPrivateUserRoute =
      resolvedRelPath.startsWith('/auth/') ||
      resolvedRelPath === '/memory' ||
      resolvedRelPath.startsWith('/memory/') ||
      resolvedRelPath === '/user-prompts' ||
      resolvedRelPath.startsWith('/user-prompts/');

    const isUnauthenticatedPublicGet =
      method === 'GET' &&
      !hasAuthHeaders &&
      upstreamRes.status === 200 &&
      isPublicCacheablePath(resolvedRelPath);

    if (method !== 'GET' || hasAuthHeaders || isPrivateUserRoute) {
      res.setHeader('Cache-Control', 'private, no-store');
      res.setHeader('Vercel-CDN-Cache-Control', 'private, no-store');
    } else if (isUnauthenticatedPublicGet) {
      res.setHeader('Cache-Control', 'public, max-age=30');
      res.setHeader(
        'Vercel-CDN-Cache-Control',
        'public, s-maxage=120, stale-while-revalidate=600, stale-if-error=1800',
      );
      res.setHeader('Vary', 'Accept-Encoding, Accept-Language');
    } else {
      const cacheControl = upstreamRes.headers.get('cache-control');
      if (cacheControl) {
        res.setHeader('Cache-Control', cacheControl);
      }
    }

    const responseBuffer = Buffer.from(await upstreamRes.arrayBuffer());
    res.end(responseBuffer);
  } catch (err) {
    if (!res.headersSent) {
      const isAbort = err instanceof Error && err.name === 'AbortError';
      sendJson(res, isAbort ? 504 : 502, {
        detail: isAbort ? 'Upstream request timed out.' : 'Upstream service unavailable.',
      });
    }
  } finally {
    clearTimeout(timer);
  }
}
