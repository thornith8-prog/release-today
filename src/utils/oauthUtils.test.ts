import assert from 'node:assert/strict';
import test from 'node:test';
import {
  buildMobileAppAuthDeepLink,
  buildMobileAppAuthIntentLink,
  buildOAuthRedirectEndpointUrl,
  buildTelegramWidgetAuthUrl,
  createClientOAuthState,
  isAllowedAuthRedirectUrl,
  isMobileAppOAuthState,
  isPendingOAuthFresh,
  normalizeTelegramWidgetPayload,
  parseOAuthProviderFromState,
  parseTelegramAuthResultFromUrl,
  parseTelegramOAuthPostMessage,
  parseTelegramWidgetFromSearchParams,
  stripOAuthCallbackParamsFromUrl,
  stripTelegramAuthResultFromUrl,
  validateOAuthCallbackInput,
} from './oauthUtils.ts';

test('createClientOAuthState encodes provider prefix and unique entropy', () => {
  const g1 = createClientOAuthState('google');
  const g2 = createClientOAuthState('google');
  const l1 = createClientOAuthState('linkedin');
  const t1 = createClientOAuthState('telegram');

  assert.notEqual(g1, g2);
  assert.equal(parseOAuthProviderFromState(g1), 'google');
  assert.equal(parseOAuthProviderFromState(l1), 'linkedin');
  assert.equal(parseOAuthProviderFromState(t1), 'telegram');
  assert.equal(parseOAuthProviderFromState('unknown_123'), null);

  const redirectUrl = new URL(
    buildOAuthRedirectEndpointUrl({
      baseUrl: 'https://www.releasetoday.online',
      path: '/auth/linkedin/login',
      redirectUri: 'https://www.releasetoday.online/auth/callback',
      state: l1,
    }),
  );
  assert.equal(redirectUrl.origin, 'https://www.releasetoday.online');
  assert.equal(redirectUrl.pathname, '/auth/linkedin/login');
  assert.equal(redirectUrl.searchParams.get('redirect'), 'true');
  assert.equal(
    redirectUrl.searchParams.get('redirect_uri'),
    'https://www.releasetoday.online/auth/callback',
  );
  assert.equal(redirectUrl.searchParams.get('state'), l1);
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

  const linkedinState = createClientOAuthState('linkedin');
  const linkedinOk = validateOAuthCallbackInput({
    code: 'linkedin-code-456',
    state: linkedinState,
    pending: {
      provider: 'linkedin',
      state: linkedinState,
      redirectUri: 'https://www.releasetoday.online/auth/callback',
      createdAt: now - 3_000,
    },
    nowMs: now,
  });
  assert.deepEqual(linkedinOk, {
    ok: true,
    provider: 'linkedin',
    code: 'linkedin-code-456',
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

test('buildTelegramWidgetAuthUrl builds oauth.telegram.org authorize URL and parses postMessage results', () => {
  const authUrl = new URL(
    buildTelegramWidgetAuthUrl({
      botId: '9114263737',
      origin: 'https://www.releasetoday.online',
      returnTo: 'https://www.releasetoday.online/auth/telegram/callback',
      lang: 'km',
    }),
  );

  assert.equal(authUrl.origin, 'https://oauth.telegram.org');
  assert.equal(authUrl.pathname, '/auth');
  assert.equal(authUrl.searchParams.get('bot_id'), '9114263737');
  assert.equal(authUrl.searchParams.get('origin'), 'https://www.releasetoday.online');
  assert.equal(authUrl.searchParams.get('request_access'), 'write');
  assert.equal(authUrl.searchParams.get('lang'), 'km');
  assert.equal(
    authUrl.searchParams.get('return_to'),
    'https://www.releasetoday.online/auth/telegram/callback',
  );

  const expectedUser = {
    id: 778899,
    first_name: 'Nara',
    username: 'nara_kh',
    auth_date: 1760000300,
    hash: 'cafebabe99',
  };
  assert.deepEqual(
    parseTelegramOAuthPostMessage(
      'https://oauth.telegram.org',
      JSON.stringify({ event: 'auth_result', result: expectedUser }),
    ),
    { status: 'auth', user: expectedUser },
  );
  assert.deepEqual(
    parseTelegramOAuthPostMessage(
      'https://oauth.telegram.org',
      JSON.stringify({ event: 'auth_result', result: false }),
    ),
    { status: 'cancelled' },
  );
  assert.deepEqual(
    parseTelegramOAuthPostMessage(
      'https://www.releasetoday.online',
      { type: 'TELEGRAM_WIDGET_CALLBACK', user: expectedUser },
      'https://www.releasetoday.online',
    ),
    { status: 'auth', user: expectedUser },
  );
  assert.deepEqual(
    parseTelegramOAuthPostMessage(
      'https://evil.example',
      JSON.stringify({ event: 'auth_result', result: expectedUser }),
      'https://www.releasetoday.online',
    ),
    { status: 'ignore' },
  );
});

test('mobile app handoff promotes Telegram tgAuthResult to query params and builds Android intent URLs', () => {
  assert.equal(isMobileAppOAuthState('rt_google_app_abcdef1234567890'), true);
  assert.equal(isMobileAppOAuthState('rt_linkedin_app_abcdef1234567890'), true);
  assert.equal(isMobileAppOAuthState('rt_telegram_app_abcdef1234567890'), true);
  assert.equal(isMobileAppOAuthState('rt_google_abcdef1234567890'), false);

  const googleDeepLink = buildMobileAppAuthDeepLink({
    isTelegram: false,
    search: '?code=abc123&state=rt_google_app_abcdef1234567890',
  });
  assert.equal(
    googleDeepLink,
    'releasetoday://auth/callback?code=abc123&state=rt_google_app_abcdef1234567890',
  );

  const googleIntent = buildMobileAppAuthIntentLink({
    isTelegram: false,
    search: '?code=abc123&state=rt_google_app_abcdef1234567890',
  });
  assert.equal(
    googleIntent,
    'intent://auth/callback?code=abc123&state=rt_google_app_abcdef1234567890#Intent;scheme=releasetoday;end',
  );

  const encoded = Buffer.from(
    JSON.stringify({ id: 42, auth_date: 1760000400, hash: 'deadbeef' }),
    'utf8',
  ).toString('base64url');
  const tgDeepLink = buildMobileAppAuthDeepLink({
    isTelegram: true,
    search: '?app=1',
    hash: `#tgAuthResult=${encoded}`,
  });
  assert.equal(
    tgDeepLink,
    `releasetoday://auth/telegram/callback?app=1&tgAuthResult=${encoded}`,
  );
  assert.deepEqual(parseTelegramAuthResultFromUrl(tgDeepLink), {
    id: 42,
    auth_date: 1760000400,
    hash: 'deadbeef',
  });

  const tgIntent = buildMobileAppAuthIntentLink({
    isTelegram: true,
    search: '?app=1',
    hash: `#tgAuthResult=${encoded}`,
  });
  assert.equal(
    tgIntent,
    `intent://auth/telegram/callback?app=1&tgAuthResult=${encoded}#Intent;scheme=releasetoday;end`,
  );

  // Verify URL-encoded base64 padding (%3D) decodes properly
  const paddedPayload = { id: 7, auth_date: 1760000401, hash: 'a' };
  const paddedB64 = Buffer.from(JSON.stringify(paddedPayload), 'utf8').toString('base64');
  assert.deepEqual(
    parseTelegramAuthResultFromUrl(
      `releasetoday://auth/telegram/callback?app=1&tgAuthResult=${encodeURIComponent(paddedB64)}`,
    ),
    paddedPayload,
  );
});

