import assert from 'node:assert/strict';
import test from 'node:test';
import {
  createClientOAuthState,
  isAllowedAuthRedirectUrl,
  isPendingOAuthFresh,
  parseOAuthProviderFromState,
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
});
