import assert from 'node:assert/strict';
import test from 'node:test';
import {
  buildOAuthLoginRedirectUrl,
  createClientOAuthState,
  isAllowedAuthRedirectUrl,
  isPendingOAuthFresh,
  normalizeTelegramWidgetPayload,
  parseOAuthProviderFromState,
  parseTelegramAuthResultFromUrl,
  parseTelegramWidgetFromSearchParams,
  stripOAuthCallbackParamsFromUrl,
  stripTelegramAuthResultFromUrl,
  validateOAuthCallbackInput,
} from './oauthUtils.ts';

test('createClientOAuthState encodes provider prefix and unique entropy', () => {
  const g1 = createClientOAuthState('google');
  const g2 = createClientOAuthState('google');
  const t1 = createClientOAuthState('telegram');

  assert.notEqual(g1, g2);
  assert.equal(parseOAuthProviderFromState(g1), 'google');
  assert.equal(parseOAuthProviderFromState(t1), 'telegram');
  assert.equal(parseOAuthProviderFromState('unknown_123'), null);
});

test('isAllowedAuthRedirectUrl accepts HTTPS public URLs and rejects unsafe schemes/hosts', () => {
  assert.equal(
    isAllowedAuthRedirectUrl('https://auth.mephtah.com/realms/news-ai/protocol/openid-connect/auth?client_id=news-ai'),
    true,
  );
  assert.equal(isAllowedAuthRedirectUrl('http://auth.mephtah.com/login'), false);
  assert.equal(isAllowedAuthRedirectUrl('javascript:alert(1)'), false);
  assert.equal(isAllowedAuthRedirectUrl('https://127.0.0.1/callback'), false);
  assert.equal(isAllowedAuthRedirectUrl('https://169.254.169.254/latest'), false);
});

test('validateOAuthCallbackInput validates state, expiry, and errors cleanly', () => {
  const now = 1_700_000_000_000;
  const state = createClientOAuthState('google');
  const pending = {
    provider: 'google' as const,
    state,
    redirectUri: 'https://www.releasetoday.online/auth/callback',
    createdAt: now - 5_000,
  };

  assert.equal(isPendingOAuthFresh(pending, now), true);
  const ok = validateOAuthCallbackInput({
    code: 'auth-code-123',
    state,
    pending,
    nowMs: now,
  });
  assert.deepEqual(ok, {
    ok: true,
    provider: 'google',
    code: 'auth-code-123',
    redirectUri: 'https://www.releasetoday.online/auth/callback',
  });

  const mismatch = validateOAuthCallbackInput({
    code: 'auth-code-123',
    state: 'wrong-state',
    pending,
    nowMs: now,
  });
  assert.equal(mismatch.ok, false);

  const expired = validateOAuthCallbackInput({
    code: 'auth-code-123',
    state,
    pending: { ...pending, createdAt: now - 20 * 60_000 },
    nowMs: now,
  });
  assert.equal(expired.ok, false);

  const denied = validateOAuthCallbackInput({
    error: 'access_denied',
    pending,
    nowMs: now,
  });
  assert.equal(denied.ok, false);

  const telegramCodeRejected = validateOAuthCallbackInput({
    code: 'auth-code-123',
    state,
    pending: { ...pending, provider: 'telegram' },
    nowMs: now,
  });
  assert.equal(telegramCodeRejected.ok, false);

  assert.equal(
    stripOAuthCallbackParamsFromUrl(
      'https://www.releasetoday.online/auth/callback?state=abc&session_state=123&iss=https%3A%2F%2Fauth.mephtah.com&code=uuid.code.1&keep=1',
    ),
    '/auth/callback?keep=1',
  );
  assert.equal(
    stripOAuthCallbackParamsFromUrl('https://www.releasetoday.online/auth/callback?code=uuid.code.1&state=abc'),
    '/auth/callback',
  );
});

test('buildOAuthLoginRedirectUrl constructs redirect=true URLs for direct API and proxy paths', () => {
  const directGoogle = buildOAuthLoginRedirectUrl({
    apiBase: 'https://news-ai-d115c798.fastapicloud.dev',
    path: '/auth/google/login',
    redirectUri: 'https://www.releasetoday.online/auth/callback',
    state: 'rt_google_abc',
    prompt: 'select_account',
  });
  const gUrl = new URL(directGoogle);
  assert.equal(gUrl.origin, 'https://news-ai-d115c798.fastapicloud.dev');
  assert.equal(gUrl.pathname, '/auth/google/login');
  assert.equal(gUrl.searchParams.get('redirect'), 'true');
  assert.equal(gUrl.searchParams.get('redirect_uri'), 'https://www.releasetoday.online/auth/callback');
  assert.equal(gUrl.searchParams.get('state'), 'rt_google_abc');
  assert.equal(gUrl.searchParams.get('prompt'), 'select_account');

  const proxyTelegram = buildOAuthLoginRedirectUrl({
    apiBase: '/api',
    path: '/auth/telegram/login',
    redirectUri: 'https://www.releasetoday.online/auth/callback',
    state: 'rt_telegram_xyz',
    origin: 'https://www.releasetoday.online',
  });
  const tUrl = new URL(proxyTelegram);
  assert.equal(tUrl.origin, 'https://www.releasetoday.online');
  assert.equal(tUrl.pathname, '/api/auth/telegram/login');
  assert.equal(tUrl.searchParams.get('redirect'), 'true');
  assert.equal(tUrl.searchParams.get('prompt'), null);
});

test('normalizeTelegramWidgetPayload and parseTelegramWidgetFromSearchParams validate Telegram callback objects', () => {
  const normalized = normalizeTelegramWidgetPayload({
    id: 987654321,
    first_name: 'Sora',
    last_name: '',
    username: 'sora_news',
    photo_url: 'https://t.me/i/userpic/320/sora.jpg',
    auth_date: 1734360000,
    hash: 'abcdef123456',
  });
  assert.deepEqual(normalized, {
    id: 987654321,
    first_name: 'Sora',
    username: 'sora_news',
    photo_url: 'https://t.me/i/userpic/320/sora.jpg',
    auth_date: 1734360000,
    hash: 'abcdef123456',
  });

  const fromSearch = parseTelegramWidgetFromSearchParams(
    new URLSearchParams(
      'id=12345&first_name=Dara&last_name=Chan&username=dara&auth_date=1734360001&hash=xyz999',
    ),
  );
  assert.deepEqual(fromSearch, {
    id: 12345,
    first_name: 'Dara',
    last_name: 'Chan',
    username: 'dara',
    auth_date: 1734360001,
    hash: 'xyz999',
  });

  assert.equal(normalizeTelegramWidgetPayload({ id: 12345, auth_date: 1734360000 }), null);
  assert.equal(
    parseTelegramWidgetFromSearchParams(new URLSearchParams('id=abc&auth_date=123&hash=h')),
    null,
  );
});

test('parseTelegramAuthResultFromUrl decodes base64url tgAuthResult hash and strips it cleanly', () => {
  const payload = {
    id: 555666,
    first_name: 'Rith',
    username: 'rith_kh',
    auth_date: 1760000200,
    hash: 'deadbeef1234',
  };
  const encoded = Buffer.from(JSON.stringify(payload), 'utf8').toString('base64url');
  const url = `https://www.releasetoday.online/auth/telegram/callback#tgAuthResult=${encoded}`;

  assert.deepEqual(parseTelegramAuthResultFromUrl(url), payload);
  assert.equal(
    stripTelegramAuthResultFromUrl('/auth/telegram/callback#tgAuthResult=' + encoded),
    '/auth/telegram/callback',
  );
  assert.equal(parseTelegramAuthResultFromUrl('https://www.releasetoday.online/#tgAuthResult=invalid!!!'), null);
});
