import dns from 'node:dns';
import http from 'node:http';
import https from 'node:https';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import express, { type Request, type Response } from 'express';

dns.setDefaultResultOrder('ipv4first');

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const PORT = 3000;
const HOST = '0.0.0.0';
const UPSTREAM_BASE = (
  process.env.NEWS_API_URL || 'https://news-ai-d115c798.fastapicloud.dev'
).replace(/\/+$/, '');

const ALLOWED_PREFIXES = [
  '/articles',
  '/search',
  '/health',
  '/recommendations',
  '/partners',
  '/settings',
  '/auth/',
  '/search-topic/',
];

function isAllowedPath(reqPath: string): boolean {
  return ALLOWED_PREFIXES.some((prefix) => reqPath.startsWith(prefix));
}

function proxyRequest(req: Request, res: Response, upstreamPathAndQuery: string): void {
  const pathOnly = upstreamPathAndQuery.split('?')[0] || '/';
  if (!isAllowedPath(pathOnly)) {
    res.status(403).json({ detail: 'Forbidden proxy path.' });
    return;
  }

  const method = req.method.toUpperCase();
  if (method !== 'GET' && method !== 'POST' && method !== 'DELETE') {
    res.status(405).json({ detail: 'Method not allowed.' });
    return;
  }

  const targetUrl = new URL(upstreamPathAndQuery, UPSTREAM_BASE);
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
  req.on('data', (chunk: Buffer) => {
    bodyChunks.push(chunk);
  });

  req.on('error', () => {
    if (!res.headersSent) {
      res.status(400).json({ detail: 'Invalid request stream.' });
    }
  });

  req.on('end', () => {
    const bodyBuffer = Buffer.concat(bodyChunks);
    if (method === 'POST' && bodyBuffer.length > 0) {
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
        timeout: 30000,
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

    if (method === 'POST' && bodyBuffer.length > 0) {
      upstreamReq.write(bodyBuffer);
    }
    upstreamReq.end();
  });
}

async function startServer(): Promise<void> {
  const app = express();

  app.get('/api/__proxy_health', (_req, res) => {
    res.json({ status: 'ok' });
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
