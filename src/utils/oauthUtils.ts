export type OAuthProvider = 'google' | 'telegram';

export interface PendingOAuthRequest {
  provider: OAuthProvider;
  state: string;
  redirectUri: string;
  createdAt: number;
}

const PENDING_OAUTH_TTL_MS = 15 * 60_000;

function randomHex(byteLength = 16): string {
  const bytes = new Uint8Array(byteLength);
  if (typeof globalThis.crypto !== 'undefined' && typeof globalThis.crypto.getRandomValues === 'function') {
    globalThis.crypto.getRandomValues(bytes);
  } else {
    for (let i = 0; i < byteLength; i += 1) {
      bytes[i] = Math.floor(Math.random() * 256);
    }
  }
  return Array.from(bytes, (b) => b.toString(16).padStart(2, '0')).join('');
}

export function createClientOAuthState(provider: OAuthProvider): string {
  const prefix = provider === 'telegram' ? 'rt_telegram_' : 'rt_google_';
  return `${prefix}${randomHex(16)}`;
}

export function parseOAuthProviderFromState(state?: string | null): OAuthProvider | null {
  if (!state || typeof state !== 'string') return null;
  if (state.startsWith('rt_google_')) return 'google';
  if (state.startsWith('rt_telegram_')) return 'telegram';
  return null;
}

export function isAllowedAuthRedirectUrl(rawUrl: string): boolean {
  if (!rawUrl || typeof rawUrl !== 'string') return false;
  try {
    const parsed = new URL(rawUrl.trim());
    if (parsed.protocol !== 'https:') return false;
    const host = parsed.hostname.toLowerCase();
    if (
      host === 'localhost' ||
      host === '127.0.0.1' ||
      host.startsWith('10.') ||
      host.startsWith('192.168.') ||
      host.startsWith('169.254.')
    ) {
      return false;
    }
    return true;
  } catch {
    return false;
  }
}

export function isPendingOAuthFresh(
  pending: PendingOAuthRequest | null | undefined,
  nowMs: number = Date.now(),
  ttlMs: number = PENDING_OAUTH_TTL_MS,
): boolean {
  if (!pending) return false;
  if (pending.provider !== 'google' && pending.provider !== 'telegram') return false;
  if (!pending.state || !pending.redirectUri) return false;
  if (!Number.isFinite(pending.createdAt)) return false;
  const age = nowMs - pending.createdAt;
  return age >= 0 && age <= ttlMs;
}

export function validateOAuthCallbackInput(params: {
  code?: string | null;
  state?: string | null;
  error?: string | null;
  errorDescription?: string | null;
  pending: PendingOAuthRequest | null | undefined;
  nowMs?: number;
}):
  | { ok: true; provider: OAuthProvider; code: string; redirectUri: string }
  | { ok: false; error: string } {
  const err = params.error?.trim();
  const errDesc = params.errorDescription?.trim();
  if (err) {
    return {
      ok: false,
      error:
        err === 'access_denied'
          ? 'Sign-in was cancelled before completion.'
          : errDesc || err,
    };
  }

  const code = params.code?.trim() || '';
  const state = params.state?.trim() || '';
  if (!code || !state) {
    return { ok: false, error: 'Missing authorization code or state parameter.' };
  }

  if (!isPendingOAuthFresh(params.pending, params.nowMs)) {
    return { ok: false, error: 'Authentication session expired. Please try again.' };
  }

  if (params.pending!.state !== state) {
    return { ok: false, error: 'OAuth state mismatch. Please retry signing in.' };
  }

  return {
    ok: true,
    provider: params.pending!.provider,
    code,
    redirectUri: params.pending!.redirectUri,
  };
}

export function buildOAuthLoginRedirectUrl(params: {
  apiBase: string;
  path: string;
  redirectUri: string;
  state: string;
  prompt?: string;
  origin?: string;
}): string {
  const normalizedBase = params.apiBase.trim().replace(/\/+$/, '');
  const normalizedPath = params.path.startsWith('/') ? params.path : `/${params.path}`;
  const isAbsolute = /^https?:\/\//i.test(normalizedBase);
  const url = isAbsolute
    ? new URL(`${normalizedBase}${normalizedPath}`)
    : new URL(
        `${normalizedBase}${normalizedPath}`,
        params.origin || (typeof window !== 'undefined' ? window.location.origin : 'https://www.releasetoday.online'),
      );

  if (!isAllowedAuthRedirectUrl(url.toString())) {
    throw new Error('Invalid OAuth endpoint URL.');
  }

  url.searchParams.set('redirect_uri', params.redirectUri);
  url.searchParams.set('state', params.state);
  url.searchParams.set('redirect', 'true');
  if (params.prompt && params.prompt.trim().length > 0) {
    url.searchParams.set('prompt', params.prompt.trim());
  }
  return url.toString();
}

export function isEmbeddedInIframe(): boolean {
  if (typeof window === 'undefined') return false;
  try {
    return window.self !== window.top;
  } catch {
    return true;
  }
}
