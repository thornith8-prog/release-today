import type { IncomingMessage, ServerResponse } from 'node:http';

const MOBILE_APP_AUTH_SCHEME = 'releasetoday';
const ALLOWED_MOBILE_STATE_RE = /^rt_(google|linkedin)_app_[A-Za-z0-9]{16,128}$/;
const ALLOWED_QUERY_KEYS = [
  'code',
  'state',
  'error',
  'error_description',
  'session_state',
  'iss',
] as const;

function escapeHtml(value: string): string {
  return value
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

function safeJsonString(value: string): string {
  return JSON.stringify(value).replace(/</g, '\\u003c').replace(/>/g, '\\u003e');
}

function isAndroidUserAgent(userAgent: string): boolean {
  return /android/i.test(userAgent);
}

export default function handler(
  req: IncomingMessage & { query?: Record<string, unknown> },
  res: ServerResponse,
): void {
  res.setHeader('Cache-Control', 'private, no-store, max-age=0');
  res.setHeader('X-Robots-Tag', 'noindex, nofollow');
  res.setHeader('Referrer-Policy', 'no-referrer');

  const rawUrl = req.url || '/auth/callback';
  let parsed: URL;
  try {
    parsed = new URL(rawUrl, 'https://www.releasetoday.online');
  } catch {
    res.statusCode = 400;
    res.setHeader('Content-Type', 'text/plain; charset=utf-8');
    res.end('Invalid callback URL.');
    return;
  }

  const flow = parsed.searchParams.get('__flow');
  const isTelegramStart = flow === 'telegram-start';
  const isTelegram =
    flow === 'telegram' ||
    (parsed.pathname.includes('/telegram/callback') &&
      parsed.searchParams.get('app') === '1');

  const uaHeader = req.headers['user-agent'];
  const userAgent = Array.isArray(uaHeader) ? uaHeader[0] || '' : uaHeader || '';
  const isAndroid = isAndroidUserAgent(userAgent);

  if (isTelegramStart) {
    const botUsernameRaw = (parsed.searchParams.get('bot') || 'releasetoday_bot').trim();
    const botUsername = /^[A-Za-z0-9_]{3,64}$/.test(botUsernameRaw)
      ? botUsernameRaw
      : 'releasetoday_bot';
    const authUrl = 'https://www.releasetoday.online/auth/telegram/callback?app=1';
    const html = `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <title>Sign in with Telegram — Release Today</title>
  <style>
    body{margin:0;min-height:100vh;display:flex;align-items:center;justify-content:center;padding:16px;font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,sans-serif;background:#fcfbf8;color:#111827}
    @media(prefers-color-scheme:dark){body{background:#060a12;color:#f3f4f6}.card{background:#0d1421;border-color:#1f2937}}
    .card{width:100%;max-width:380px;border:1px solid #e5e7eb;border-radius:20px;background:#fff;padding:28px;text-align:center;box-shadow:0 12px 32px rgba(0,0,0,.08)}
    h1{margin:0 0 8px;font-size:19px;font-weight:700}
    p{margin:0 0 22px;font-size:14px;line-height:1.45;opacity:.72}
    .widget{display:flex;justify-content:center;min-height:44px}
    .back{display:inline-block;margin-top:20px;font-size:13px;color:inherit;opacity:.6;text-decoration:none}
  </style>
</head>
<body>
  <div class="card">
    <h1>Continue with Telegram</h1>
    <p>Tap the button below to sign in and return automatically to the Release Today app.</p>
    <div class="widget">
      <script
        async
        src="https://telegram.org/js/telegram-widget.js?22"
        data-telegram-login="${escapeHtml(botUsername)}"
        data-size="large"
        data-radius="99"
        data-auth-url="${escapeHtml(authUrl)}"
        data-request-access="write"></script>
    </div>
    <a class="back" href="${MOBILE_APP_AUTH_SCHEME}://">Back to Release Today App</a>
  </div>
</body>
</html>`;

    res.statusCode = 200;
    res.setHeader('Content-Type', 'text/html; charset=utf-8');
    res.end(html);
    return;
  }

  if (isTelegram) {
    const html = `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <title>Returning to Release Today...</title>
  <style>
    body{margin:0;min-height:100vh;display:flex;align-items:center;justify-content:center;padding:16px;font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,sans-serif;background:#fcfbf8;color:#111827}
    @media(prefers-color-scheme:dark){body{background:#060a12;color:#f3f4f6}.card{background:#0d1421;border-color:#1f2937}.btn{background:#f3f4f6;color:#060a12}}
    .card{width:100%;max-width:380px;border:1px solid #e5e7eb;border-radius:20px;background:#fff;padding:28px;text-align:center;box-shadow:0 12px 32px rgba(0,0,0,.08)}
    h1{margin:0 0 8px;font-size:18px;font-weight:700}
    p{margin:0 0 20px;font-size:14px;line-height:1.45;opacity:.72}
    .btn{display:inline-flex;width:100%;box-sizing:border-box;align-items:center;justify-content:center;padding:12px 20px;border-radius:999px;background:#111827;color:#fff;font-size:14px;font-weight:600;text-decoration:none}
  </style>
</head>
<body>
  <div class="card">
    <h1>Returning to Release Today</h1>
    <p>Tap below if the app does not open automatically.</p>
    <a id="open-app-btn" class="btn" href="${MOBILE_APP_AUTH_SCHEME}://auth/telegram/callback">Open Release Today App</a>
  </div>
  <script>
    (function(){
      var q = new URLSearchParams(window.location.search);
      q.delete('__flow');
      var h = window.location.hash ? window.location.hash.slice(1) : '';
      if (h) {
        var hp = new URLSearchParams(h);
        var tg = hp.get('tgAuthResult');
        if (tg && !q.has('tgAuthResult')) {
          q.set('tgAuthResult', tg);
        }
      }
      var qs = q.toString();
      var deepLink = ${safeJsonString(`${MOBILE_APP_AUTH_SCHEME}://auth/telegram/callback`)} + (qs ? '?' + qs : '');
      var intentLink = 'intent://auth/telegram/callback' + (qs ? '?' + qs : '') + '#Intent;scheme=' + ${safeJsonString(MOBILE_APP_AUTH_SCHEME)} + ';end';
      var isAndroid = ${isAndroid ? 'true' : 'false'};
      var btn = document.getElementById('open-app-btn');
      if (btn) btn.href = isAndroid ? intentLink : deepLink;
      try { window.location.replace(deepLink); } catch (e) {}
      if (isAndroid) {
        window.setTimeout(function(){
          if (document.visibilityState === 'visible') {
            try { window.location.replace(intentLink); } catch (e) {}
          }
        }, 800);
      }
    })();
  </script>
</body>
</html>`;

    res.statusCode = 200;
    res.setHeader('Content-Type', 'text/html; charset=utf-8');
    res.end(html);
    return;
  }

  const state = (parsed.searchParams.get('state') || '').trim();
  if (!ALLOWED_MOBILE_STATE_RE.test(state)) {
    res.statusCode = 302;
    res.setHeader('Location', '/');
    res.end();
    return;
  }

  const outParams = new URLSearchParams();
  for (const key of ALLOWED_QUERY_KEYS) {
    const val = parsed.searchParams.get(key);
    if (val !== null && val.length > 0 && val.length <= 2048) {
      outParams.set(key, val);
    }
  }

  const qs = outParams.toString();
  const deepLink = `${MOBILE_APP_AUTH_SCHEME}://auth/callback${qs ? `?${qs}` : ''}`;
  const intentLink = `intent://auth/callback${qs ? `?${qs}` : ''}#Intent;scheme=${MOBILE_APP_AUTH_SCHEME};end`;
  const buttonHref = isAndroid ? intentLink : deepLink;

  const html = `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <meta http-equiv="refresh" content="0;url=${escapeHtml(deepLink)}" />
  <title>Returning to Release Today...</title>
  <style>
    body{margin:0;min-height:100vh;display:flex;align-items:center;justify-content:center;padding:16px;font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,sans-serif;background:#fcfbf8;color:#111827}
    @media(prefers-color-scheme:dark){body{background:#060a12;color:#f3f4f6}.card{background:#0d1421;border-color:#1f2937}.btn{background:#f3f4f6;color:#060a12}}
    .card{width:100%;max-width:380px;border:1px solid #e5e7eb;border-radius:20px;background:#fff;padding:28px;text-align:center;box-shadow:0 12px 32px rgba(0,0,0,.08)}
    h1{margin:0 0 8px;font-size:18px;font-weight:700}
    p{margin:0 0 20px;font-size:14px;line-height:1.45;opacity:.72}
    .btn{display:inline-flex;width:100%;box-sizing:border-box;align-items:center;justify-content:center;padding:12px 20px;border-radius:999px;background:#111827;color:#fff;font-size:14px;font-weight:600;text-decoration:none}
  </style>
</head>
<body>
  <div class="card">
    <h1>Returning to Release Today</h1>
    <p>Tap below if the app does not open automatically.</p>
    <a class="btn" href="${escapeHtml(buttonHref)}">Open Release Today App</a>
  </div>
  <script>
    (function(){
      var deepLink = ${safeJsonString(deepLink)};
      var intentLink = ${safeJsonString(intentLink)};
      var isAndroid = ${isAndroid ? 'true' : 'false'};
      try { window.location.replace(deepLink); } catch (e) {}
      if (isAndroid) {
        window.setTimeout(function(){
          if (document.visibilityState === 'visible') {
            try { window.location.replace(intentLink); } catch (e) {}
          }
        }, 1200);
      }
    })();
  </script>
</body>
</html>`;

  res.statusCode = 200;
  res.setHeader('Content-Type', 'text/html; charset=utf-8');
  res.end(html);
}
