import dns from 'node:dns';
import fs from 'node:fs';
import http from 'node:http';
import https from 'node:https';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import express, { type Request, type Response } from 'express';

dns.setDefaultResultOrder('ipv4first');

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const PORT = 3000;
const HOST = '0.0.0.0';
const DEFAULT_UPSTREAM = 'https://news-ai-d115c798.fastapicloud.dev';
const MAX_BODY_BYTES = 1_048_576; // 1 MB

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
  'NEWS_API_TOPICS_PATH',
  'VITE_NEWS_API_TOPICS_PATH',
  'NEWS_API_SETTINGS_PATH',
  'VITE_NEWS_API_SETTINGS_PATH',
  'NEWS_API_PROFILE_PATH',
  'VITE_NEWS_API_PROFILE_PATH',
  'NEWS_API_CONTACT_US_PATH',
  'VITE_NEWS_API_CONTACT_US_PATH',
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

  const isHttps = targetUrl.protocol === 'https:';
  const transport = isHttps ? https : http;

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

  const bodyChunks: Buffer[] = [];
  let totalBytes = 0;
  let bodyTooLarge = false;

  req.on('data', (chunk: Buffer) => {
    totalBytes += chunk.length;
    if (totalBytes > MAX_BODY_BYTES) {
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
      headers['Content-Type'] = 'application/json';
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
        timeout: PROXY_TIMEOUT_MS,
      },
      (upstreamRes) => {
        res.status(upstreamRes.statusCode || 502);
        const ct = upstreamRes.headers['content-type'];
        if (ct) {
          res.setHeader('Content-Type', ct);
        }
        upstreamRes.pipe(res);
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

async function startServer(): Promise<void> {
  const app = express();
  const [
    { default: shareHandler },
    { default: sitemapHandler },
    { default: imageHandler },
  ] = await Promise.all([
    import('./api/share.ts'),
    import('./api/sitemap.ts'),
    import('./api/image.ts'),
  ]);

  app.get('/sitemap.xml', (req, res) => {
    void sitemapHandler(req, res);
  });

  app.get('/s/:id', (req, res) => {
    void shareHandler(req, res);
  });

  app.get('/api/__proxy_health', (_req, res) => {
    res.json({ status: 'ok' });
  });

  app.get('/api/image', (req, res) => {
    void imageHandler(req, res);
  });

  app.use('/api', (req, res) => {
    proxyRequest(req, res, req.url || '/');
  });

  const isProd = process.env.NODE_ENV === 'production';

  if (!isProd) {
    const { createServer } = await import('vite');
    const vite = await createServer({
      server: { middlewareMode: true },
      appType: 'spa',
    });
    app.use(vite.middlewares);
  } else {
    const distDir = path.join(__dirname, 'dist');
    app.use(express.static(distDir));
    app.get('*', (_req, res) => {
      res.sendFile(path.join(distDir, 'index.html'));
    });
  }

  app.listen(PORT, HOST, () => {
    console.log(`Release Today server listening on http://${HOST}:${PORT}`);
  });
}

startServer();
