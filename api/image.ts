import dns from 'node:dns/promises';
import net from 'node:net';
import type { IncomingMessage, ServerResponse } from 'node:http';

const FETCH_TIMEOUT_MS = 6_000;
const MAX_IMAGE_BYTES = 5 * 1024 * 1024; // 5 MB
const MAX_REDIRECTS = 3;
const MAX_CACHE_ITEMS = 64;
const MAX_CACHE_BYTES = 12 * 1024 * 1024; // 12 MB
const CACHE_TTL_MS = 10 * 60 * 1000; // 10 minutes in-memory

const ALLOWED_IMAGE_MIME_TYPES = new Set([
  'image/jpeg',
  'image/jpg',
  'image/png',
  'image/webp',
  'image/gif',
  'image/avif',
  'image/bmp',
  'image/x-icon',
  'image/vnd.microsoft.icon',
]);

const FAILED_CACHE_TTL_MS = 5 * 60 * 1000; // 5 minutes negative cache
const MAX_FAILED_CACHE_ITEMS = 256;
const FALLBACK_ICON_PATH = '/assets/icons/ic_news.png';

class BlockedUrlError extends Error {
  statusCode: number;
  constructor(message: string, statusCode = 403) {
    super(message);
    this.name = 'BlockedUrlError';
    this.statusCode = statusCode;
  }
}

interface CachedImage {
  buffer: Buffer;
  contentType: string;
  cachedAt: number;
}

const memoryCache = new Map<string, CachedImage>();
const failedCache = new Map<string, number>();
let memoryCacheBytes = 0;

function recordFailedUrl(url: string): void {
  const now = Date.now();
  if (failedCache.size >= MAX_FAILED_CACHE_ITEMS) {
    const oldestKey = failedCache.keys().next().value;
    if (oldestKey) failedCache.delete(oldestKey);
  }
  failedCache.set(url, now);
}

function isRecentlyFailedUrl(url: string): boolean {
  const ts = failedCache.get(url);
  if (ts === undefined) return false;
  if (Date.now() - ts > FAILED_CACHE_TTL_MS) {
    failedCache.delete(url);
    return false;
  }
  return true;
}

function sendFallbackRedirect(res: ServerResponse): void {
  res.statusCode = 302;
  res.setHeader('Location', FALLBACK_ICON_PATH);
  res.setHeader('Cache-Control', 'public, max-age=300, stale-while-revalidate=600');
  res.setHeader('Cross-Origin-Resource-Policy', 'cross-origin');
  res.setHeader('X-Robots-Tag', 'noindex');
  res.end();
}

function evictCacheIfNeeded(incomingSize: number): void {
  const now = Date.now();
  for (const [key, entry] of memoryCache) {
    if (now - entry.cachedAt > CACHE_TTL_MS) {
      memoryCache.delete(key);
      memoryCacheBytes -= entry.buffer.length;
    }
  }
  while (
    (memoryCache.size >= MAX_CACHE_ITEMS || memoryCacheBytes + incomingSize > MAX_CACHE_BYTES) &&
    memoryCache.size > 0
  ) {
    const oldestKey = memoryCache.keys().next().value;
    if (!oldestKey) break;
    const oldest = memoryCache.get(oldestKey);
    memoryCache.delete(oldestKey);
    if (oldest) memoryCacheBytes -= oldest.buffer.length;
  }
}

export function isPrivateIpAddress(ip: string): boolean {
  const normalized = ip.trim().toLowerCase();
  if (!normalized) return true;

  // Handle IPv4-mapped IPv6 addresses such as ::ffff:127.0.0.1
  if (normalized.startsWith('::ffff:')) {
    const mapped = normalized.slice(7);
    if (net.isIPv4(mapped)) {
      return isPrivateIpAddress(mapped);
    }
  }

  if (net.isIPv4(normalized)) {
    const parts = normalized.split('.').map((p) => Number(p));
    if (parts.length !== 4 || parts.some((n) => !Number.isInteger(n) || n < 0 || n > 255)) {
      return true;
    }
    const [a, b] = parts;
    if (a === 0 || a === 10 || a === 127) return true;
    if (a === 169 && b === 254) return true;
    if (a === 172 && b >= 16 && b <= 31) return true;
    if (a === 192 && b === 168) return true;
    if (a === 100 && b >= 64 && b <= 127) return true;
    if (a >= 224) return true;
    return false;
  }

  if (net.isIPv6(normalized)) {
    if (normalized === '::' || normalized === '::1') return true;
    if (normalized.startsWith('fc') || normalized.startsWith('fd')) return true;
    if (
      normalized.startsWith('fe8') ||
      normalized.startsWith('fe9') ||
      normalized.startsWith('fea') ||
      normalized.startsWith('feb')
    ) {
      return true;
    }
    if (normalized.startsWith('ff')) return true;
    return false;
  }

  return true;
}

function isBlockedHostname(hostname: string): boolean {
  const host = hostname.toLowerCase().replace(/^\[|\]$/g, '');
  if (!host) return true;
  if (
    host === 'localhost' ||
    host.endsWith('.localhost') ||
    host.endsWith('.local') ||
    host.endsWith('.internal') ||
    host === 'metadata.google.internal'
  ) {
    return true;
  }
  if (net.isIP(host)) {
    return isPrivateIpAddress(host);
  }
  return false;
}

async function assertSafePublicUrl(raw: string): Promise<URL> {
  if (!raw || raw.length > 2048) {
    throw new BlockedUrlError('Invalid URL', 400);
  }
  let parsed: URL;
  try {
    parsed = new URL(raw);
  } catch {
    throw new BlockedUrlError('Invalid URL', 400);
  }
  if (parsed.protocol !== 'http:' && parsed.protocol !== 'https:') {
    throw new BlockedUrlError('Unsupported protocol', 400);
  }
  if (parsed.username || parsed.password) {
    throw new BlockedUrlError('Credentials in URL are not allowed', 403);
  }
  if (isBlockedHostname(parsed.hostname)) {
    throw new BlockedUrlError('Blocked host', 403);
  }

  const host = parsed.hostname.replace(/^\[|\]$/g, '');
  if (!net.isIP(host)) {
    const records = await dns.lookup(host, { all: true });
    if (!records || records.length === 0) {
      throw new Error('DNS lookup failed');
    }
    for (const rec of records) {
      if (isPrivateIpAddress(rec.address)) {
        throw new BlockedUrlError('Blocked private IP', 403);
      }
    }
  }

  return parsed;
}

async function fetchImageSafely(initialUrl: string): Promise<{ buffer: Buffer; contentType: string }> {
  let currentUrl = initialUrl;

  for (let hop = 0; hop <= MAX_REDIRECTS; hop += 1) {
    const safeUrl = await assertSafePublicUrl(currentUrl);
    const res = await fetch(safeUrl.toString(), {
      method: 'GET',
      redirect: 'manual',
      signal: AbortSignal.timeout(FETCH_TIMEOUT_MS),
      headers: {
        Accept: 'image/avif,image/webp,image/apng,image/png,image/jpeg,image/*,*/*;q=0.8',
        Referer: `${safeUrl.origin}/`,
        'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
      },
    });

    if (res.status >= 300 && res.status < 400) {
      const location = res.headers.get('location');
      if (!location || hop === MAX_REDIRECTS) {
        throw new Error('Too many redirects');
      }
      currentUrl = new URL(location, safeUrl).toString();
      continue;
    }

    if (!res.ok) {
      throw new Error(`Upstream status ${res.status}`);
    }

    const rawCt = (res.headers.get('content-type') || '').split(';')[0].trim().toLowerCase();
    if (!ALLOWED_IMAGE_MIME_TYPES.has(rawCt)) {
      throw new Error('Unsupported content type');
    }

    const declaredLen = Number(res.headers.get('content-length') || '0');
    if (Number.isFinite(declaredLen) && declaredLen > MAX_IMAGE_BYTES) {
      throw new Error('Image too large');
    }

    const reader = res.body?.getReader();
    if (!reader) {
      throw new Error('Empty image body');
    }

    const chunks: Uint8Array[] = [];
    let total = 0;
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      if (value) {
        total += value.byteLength;
        if (total > MAX_IMAGE_BYTES) {
          await reader.cancel().catch(() => {});
          throw new Error('Image exceeded size limit');
        }
        chunks.push(value);
      }
    }

    if (total === 0) {
      throw new Error('Empty image');
    }

    const contentType = rawCt === 'image/jpg' ? 'image/jpeg' : rawCt;
    return { buffer: Buffer.concat(chunks), contentType };
  }

  throw new Error('Redirect limit reached');
}

function sendImage(res: ServerResponse, buffer: Buffer, contentType: string, isHead: boolean): void {
  res.statusCode = 200;
  res.setHeader('Content-Type', contentType);
  res.setHeader('Content-Length', String(buffer.length));
  res.setHeader('Cache-Control', 'public, max-age=86400, s-maxage=604800, stale-while-revalidate=86400');
  res.setHeader('Cross-Origin-Resource-Policy', 'cross-origin');
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('X-Robots-Tag', 'noindex');
  if (isHead) {
    res.end();
  } else {
    res.end(buffer);
  }
}

export default async function handler(req: IncomingMessage, res: ServerResponse): Promise<void> {
  const method = (req.method || 'GET').toUpperCase();
  if (method !== 'GET' && method !== 'HEAD') {
    res.statusCode = 405;
    res.setHeader('Content-Type', 'text/plain; charset=utf-8');
    res.end('Method not allowed');
    return;
  }

  let targetUrl = '';
  try {
    const reqUrl = new URL(req.url || '/', 'http://localhost');
    targetUrl = (reqUrl.searchParams.get('url') || '').trim();
  } catch {
    res.statusCode = 400;
    res.end('Invalid request URL');
    return;
  }

  if (!targetUrl) {
    res.statusCode = 400;
    res.setHeader('Content-Type', 'text/plain; charset=utf-8');
    res.end('Missing url parameter');
    return;
  }

  const cached = memoryCache.get(targetUrl);
  if (cached && Date.now() - cached.cachedAt <= CACHE_TTL_MS) {
    sendImage(res, cached.buffer, cached.contentType, method === 'HEAD');
    return;
  }

  if (isRecentlyFailedUrl(targetUrl)) {
    sendFallbackRedirect(res);
    return;
  }

  try {
    const { buffer, contentType } = await fetchImageSafely(targetUrl);
    if (buffer.length <= 2 * 1024 * 1024) {
      evictCacheIfNeeded(buffer.length);
      memoryCache.set(targetUrl, { buffer, contentType, cachedAt: Date.now() });
      memoryCacheBytes += buffer.length;
    }
    sendImage(res, buffer, contentType, method === 'HEAD');
  } catch (err) {
    if (err instanceof BlockedUrlError) {
      res.statusCode = err.statusCode;
      res.setHeader('Content-Type', 'text/plain; charset=utf-8');
      res.end(err.message);
      return;
    }
    recordFailedUrl(targetUrl);
    sendFallbackRedirect(res);
  }
}
