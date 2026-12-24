import type { IncomingMessage, ServerResponse } from 'node:http';

const DEFAULT_BOT_UPSTREAM = 'https://bot.releasetoday.online';
const REQUEST_TIMEOUT_MS = 15_000;

const ACTION_TO_PATH: Record<'status' | 'join' | 'leave', string> = {
  status: '/v1/status',
  join: '/v1/join',
  leave: '/v1/leave',
};

const ALLOWED_REDIRECT_HOSTS = new Set([
  't.me',
  'telegram.me',
  'telegram.dog',
  'bot.releasetoday.online',
]);

type BotAction = keyof typeof ACTION_TO_PATH;

type NodeRequest = IncomingMessage & {
  query?: Record<string, unknown>;
  params?: Record<string, unknown>;
};

function setNoStoreHeaders(res: ServerResponse): void {
  res.setHeader('Cache-Control', 'no-store');
  res.setHeader('Pragma', 'no-cache');
}

function sendJson(
  res: ServerResponse,
  statusCode: number,
  payload: Record<string, unknown>,
): void {
  setNoStoreHeaders(res);
  res.statusCode = statusCode;
  res.setHeader('Content-Type', 'application/json; charset=utf-8');
  res.end(JSON.stringify(payload));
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

function resolveBotUpstreamBase(): { origin: string; hostname: string; basePath: string } {
  const envVal = (process.env.VITE_TELEGRAM_BOT_URL || process.env.TELEGRAM_BOT_URL || '')
    .trim()
    .replace(/^['"]|['"]$/g, '')
    .trim();
  let candidate = envVal || DEFAULT_BOT_UPSTREAM;

  if (!/^https?:\/\//i.test(candidate)) {
    if (/^[a-z0-9.-]+\.[a-z]{2,}(?:\/.*)?$/i.test(candidate)) {
      candidate = `https://${candidate}`;
    } else {
      candidate = DEFAULT_BOT_UPSTREAM;
    }
  }

  let parsed: URL;
  try {
    parsed = new URL(candidate.replace(/\/+$/, ''));
  } catch {
    parsed = new URL(DEFAULT_BOT_UPSTREAM);
  }

  if (parsed.protocol !== 'https:' && parsed.protocol !== 'http:') {
    throw new Error('Unsupported bot upstream protocol');
  }
  if (isBlockedHost(parsed.hostname)) {
    throw new Error('Blocked bot upstream host');
  }

  // Strip trailing /v1/*, /api/bot/*, or /bot/* so all /v1/* endpoints resolve cleanly
  const cleanPath = parsed.pathname
    .replace(/\/+$/, '')
    .replace(/\/v1(?:\/(?:join|status|leave))?$/i, '')
    .replace(/\/api\/bot(?:\/(?:join|status|leave))?$/i, '')
    .replace(/\/bot(?:\/(?:join|status|leave))?$/i, '');

  return {
    origin: parsed.origin,
    hostname: parsed.hostname,
    basePath: cleanPath,
  };
}

function readStringParam(val: unknown): string {
  if (typeof val === 'string') return val.trim().toLowerCase();
  if (Array.isArray(val) && typeof val[0] === 'string') return val[0].trim().toLowerCase();
  return '';
}

function parseBotAction(req: NodeRequest): BotAction | null {
  const fromParams = readStringParam(req.params?.action);
  if (fromParams === 'status' || fromParams === 'join' || fromParams === 'leave') {
    return fromParams;
  }

  const fromQuery = readStringParam(req.query?.action);
  if (fromQuery === 'status' || fromQuery === 'join' || fromQuery === 'leave') {
    return fromQuery;
  }

  try {
    const parsed = new URL(req.url || '/', 'http://localhost');
    const qsAction = parsed.searchParams.get('action')?.trim().toLowerCase();
    if (qsAction === 'status' || qsAction === 'join' || qsAction === 'leave') {
      return qsAction;
    }
    const cleanPath = parsed.pathname.replace(/\/+$/, '');
    const segment = cleanPath.split('/').pop()?.toLowerCase();
    if (segment === 'status' || segment === 'join' || segment === 'leave') {
      return segment;
    }
  } catch {
    return null;
  }

  return null;
}

function validateRedirectTarget(rawLocation: string, upstreamHost: string): string | null {
  try {
    const parsed = new URL(rawLocation);
    if (parsed.protocol !== 'https:') return null;
    const host = parsed.hostname.toLowerCase();
    if (ALLOWED_REDIRECT_HOSTS.has(host) || host === upstreamHost.toLowerCase()) {
      return parsed.toString();
    }
    return null;
  } catch {
    return null;
  }
}

export default async function handler(
  req: NodeRequest,
  res: ServerResponse,
): Promise<void> {
  setNoStoreHeaders(res);

  const method = (req.method || 'GET').toUpperCase();
  if (method === 'OPTIONS') {
    res.setHeader('Allow', 'GET, OPTIONS');
    res.statusCode = 204;
    res.end();
    return;
  }
  if (method !== 'GET') {
    res.setHeader('Allow', 'GET, OPTIONS');
    sendJson(res, 405, { detail: 'Method not allowed.' });
    return;
  }

  const action = parseBotAction(req);
  if (!action) {
    sendJson(res, 400, { detail: 'Invalid bot action.' });
    return;
  }

  const rawAuth = req.headers.authorization;
  const authHeader = (Array.isArray(rawAuth) ? rawAuth[0] : rawAuth)?.trim() || '';
  const bearerMatch = /^Bearer\s+(\S+)$/i.exec(authHeader);
  if (!bearerMatch) {
    sendJson(res, 401, { detail: 'Invalid or missing bearer token.' });
    return;
  }
  const normalizedAuthHeader = `Bearer ${bearerMatch[1]}`;

  const rawUserId = req.headers['x-user-id'];
  const userIdHeader = (Array.isArray(rawUserId) ? rawUserId[0] : rawUserId)?.trim() || '';

  let upstreamBase: { origin: string; hostname: string; basePath: string };
  try {
    upstreamBase = resolveBotUpstreamBase();
  } catch {
    sendJson(res, 500, { detail: 'Bot proxy upstream is not configured safely.' });
    return;
  }

  const upstreamPath = ACTION_TO_PATH[action];
  const targetUrl = new URL(`${upstreamBase.basePath}${upstreamPath}`, upstreamBase.origin);

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), REQUEST_TIMEOUT_MS);

  const upstreamHeaders: Record<string, string> = {
    Authorization: normalizedAuthHeader,
    Accept: 'application/json',
  };
  if (userIdHeader && userIdHeader.length <= 128) {
    upstreamHeaders['X-User-Id'] = userIdHeader;
  }
  const rawLang = req.headers['accept-language'];
  const langHeader = (Array.isArray(rawLang) ? rawLang[0] : rawLang)?.trim().toLowerCase() || '';
  if (langHeader.startsWith('km') || langHeader.startsWith('en')) {
    upstreamHeaders['Accept-Language'] = langHeader.startsWith('km') ? 'km' : 'en';
  }

  try {
    const upstreamRes = await fetch(targetUrl.toString(), {
      method: 'GET',
      headers: upstreamHeaders,
      redirect: 'manual',
      signal: controller.signal,
    });

    const redirectHeader = upstreamRes.headers.get('x-redirect-url')?.trim() || '';

    if (action === 'join' && upstreamRes.status >= 300 && upstreamRes.status < 400) {
      const location = upstreamRes.headers.get('location')?.trim() || redirectHeader;
      const safeRedirect = location
        ? validateRedirectTarget(location, upstreamBase.hostname)
        : null;
      if (!safeRedirect) {
        sendJson(res, 502, { detail: 'Bot returned an unsupported redirect target.' });
        return;
      }
      res.setHeader('X-Redirect-Url', safeRedirect);
      sendJson(res, 200, {
        ok: true,
        redirect_url: safeRedirect,
      });
      return;
    }

    if (upstreamRes.status === 204) {
      res.statusCode = 204;
      res.end();
      return;
    }

    const bodyText = await upstreamRes.text();
    const contentType =
      upstreamRes.headers.get('content-type') || 'application/json; charset=utf-8';

    if (action === 'join' && upstreamRes.ok && redirectHeader) {
      const safeRedirect = validateRedirectTarget(redirectHeader, upstreamBase.hostname);
      if (safeRedirect) {
        res.setHeader('X-Redirect-Url', safeRedirect);
        let parsed: Record<string, unknown> | null = null;
        if (bodyText.trim().length > 0 && contentType.toLowerCase().includes('json')) {
          try {
            const candidate = JSON.parse(bodyText) as unknown;
            if (candidate && typeof candidate === 'object' && !Array.isArray(candidate)) {
              parsed = candidate as Record<string, unknown>;
            }
          } catch {
            parsed = null;
          }
        }
        if (parsed) {
          const dataObj =
            parsed.data && typeof parsed.data === 'object' && !Array.isArray(parsed.data)
              ? (parsed.data as Record<string, unknown>)
              : null;
          const hasUrl =
            Boolean(parsed.redirect_url || parsed.redirectUrl || parsed.url) ||
            Boolean(dataObj && (dataObj.redirect_url || dataObj.redirectUrl || dataObj.url));
          if (!hasUrl) {
            parsed.redirect_url = safeRedirect;
          }
          sendJson(res, upstreamRes.status, parsed);
          return;
        }
        if (bodyText.trim().length === 0) {
          sendJson(res, upstreamRes.status, { ok: true, redirect_url: safeRedirect });
          return;
        }
      }
    }

    res.statusCode = upstreamRes.status || 502;
    res.setHeader('Content-Type', contentType);
    res.end(bodyText);
  } catch (err) {
    const isAbort = err instanceof Error && err.name === 'AbortError';
    sendJson(res, isAbort ? 504 : 502, {
      detail: isAbort
        ? 'Telegram bot service timed out.'
        : 'Telegram bot service unavailable.',
    });
  } finally {
    clearTimeout(timer);
  }
}
