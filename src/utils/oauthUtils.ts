export type OAuthProvider = 'google' | 'linkedin' | 'telegram';
export type OAuthCodeProvider = 'google' | 'linkedin';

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
  const prefix =
    provider === 'telegram'
      ? 'rt_telegram_'
      : provider === 'linkedin'
        ? 'rt_linkedin_'
        : 'rt_google_';
  return `${prefix}${randomHex(16)}`;
}

export function parseOAuthProviderFromState(state?: string | null): OAuthProvider | null {
  if (!state || typeof state !== 'string') return null;
  if (state.startsWith('rt_google_')) return 'google';
  if (state.startsWith('rt_linkedin_')) return 'linkedin';
  if (state.startsWith('rt_telegram_')) return 'telegram';
  return null;
}

export const MOBILE_APP_AUTH_SCHEME = 'releasetoday';

export function isMobileAppOAuthState(state?: string | null): boolean {
  if (!state || typeof state !== 'string') return false;
  return (
    state.startsWith('rt_google_app_') ||
    state.startsWith('rt_linkedin_app_') ||
    state.startsWith('rt_telegram_app_')
  );
}

function normalizeMobileCallbackQuery(params: {
  isTelegram?: boolean;
  search?: string;
  hash?: string;
}): string {
  const rawSearch = params.search
    ? params.search.startsWith('?')
      ? params.search.slice(1)
      : params.search
    : '';
  const query = new URLSearchParams(rawSearch);

  // Promote Telegram's #tgAuthResult fragment into query params so Android
  // custom-scheme intents and ASWebAuthenticationSession never drop it.
  if (params.isTelegram && params.hash) {
    const cleanHash = params.hash.startsWith('#')
      ? params.hash.slice(1)
      : params.hash;
    const hashParams = new URLSearchParams(cleanHash);
    const tgAuthResult = hashParams.get('tgAuthResult');
    if (tgAuthResult && !query.has('tgAuthResult')) {
      query.set('tgAuthResult', tgAuthResult);
    }
  }

  return query.toString();
}

export function buildMobileAppAuthDeepLink(params: {
  isTelegram?: boolean;
  search?: string;
  hash?: string;
}): string {
  const path = params.isTelegram ? 'auth/telegram/callback' : 'auth/callback';
  const qs = normalizeMobileCallbackQuery(params);
  return `${MOBILE_APP_AUTH_SCHEME}://${path}${qs ? `?${qs}` : ''}`;
}

export function buildMobileAppAuthIntentLink(params: {
  isTelegram?: boolean;
  search?: string;
  hash?: string;
}): string {
  const path = params.isTelegram ? 'auth/telegram/callback' : 'auth/callback';
  const qs = normalizeMobileCallbackQuery(params);
  return `intent://${path}${qs ? `?${qs}` : ''}#Intent;scheme=${MOBILE_APP_AUTH_SCHEME};end`;
}

export function buildOAuthRedirectEndpointUrl(params: {
  baseUrl: string;
  path: string;
  redirectUri: string;
  state: string;
}): string {
  const cleanBase = params.baseUrl.replace(/\/+$/, '');
  const cleanPath = params.path.startsWith('/') ? params.path : `/${params.path}`;
  const url = new URL(`${cleanBase}${cleanPath}`);
  url.searchParams.set('redirect', 'true');
  url.searchParams.set('redirect_uri', params.redirectUri);
  url.searchParams.set('state', params.state);
  return url.toString();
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
  if (
    pending.provider !== 'google' &&
    pending.provider !== 'linkedin' &&
    pending.provider !== 'telegram'
  ) {
    return false;
  }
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
  | { ok: true; provider: OAuthCodeProvider; code: string; redirectUri: string }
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

  const rawCode = typeof params.code === 'string' ? params.code : '';
  const state = params.state?.trim() || '';
  if (!rawCode.trim() || !state) {
    return { ok: false, error: 'Missing authorization code or state parameter.' };
  }

  if (!isPendingOAuthFresh(params.pending, params.nowMs)) {
    return { ok: false, error: 'Authentication session expired. Please try again.' };
  }

  const pendingProvider = params.pending!.provider;
  if (pendingProvider !== 'google' && pendingProvider !== 'linkedin') {
    return { ok: false, error: 'Invalid OAuth provider for authorization code login.' };
  }

  if (params.pending!.state !== state) {
    return { ok: false, error: 'OAuth state mismatch. Please retry signing in.' };
  }

  return {
    ok: true,
    provider: pendingProvider,
    code: rawCode,
    redirectUri: params.pending!.redirectUri,
  };
}

export function stripOAuthCallbackParamsFromUrl(rawUrl: string): string {
  if (!rawUrl || typeof rawUrl !== 'string') return '/';
  try {
    const parsed = new URL(rawUrl, 'https://www.releasetoday.online');
    for (const key of ['code', 'state', 'session_state', 'iss', 'error', 'error_description']) {
      parsed.searchParams.delete(key);
    }
    const qs = parsed.searchParams.toString();
    return `${parsed.pathname}${qs ? `?${qs}` : ''}`;
  } catch {
    return rawUrl.split('?')[0] || '/';
  }
}

export interface TelegramWidgetUser {
  id: number;
  first_name?: string;
  last_name?: string;
  username?: string;
  photo_url?: string;
  auth_date: number;
  hash: string;
}

function readOptionalText(val: unknown): string | undefined {
  if (typeof val !== 'string') return undefined;
  return val.length > 0 ? val : undefined;
}

export function normalizeTelegramWidgetPayload(raw: unknown): TelegramWidgetUser | null {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return null;
  const map = raw as Record<string, unknown>;

  const rawId = map.id;
  const id = typeof rawId === 'number' ? rawId : Number(rawId);
  if (!Number.isSafeInteger(id) || id <= 0) return null;

  const rawAuthDate = map.auth_date;
  const authDate = typeof rawAuthDate === 'number' ? rawAuthDate : Number(rawAuthDate);
  if (!Number.isSafeInteger(authDate) || authDate <= 0) return null;

  const hash = typeof map.hash === 'string' ? map.hash.trim() : '';
  if (!hash) return null;

  const payload: TelegramWidgetUser = {
    id,
    auth_date: authDate,
    hash,
  };

  const firstName = readOptionalText(map.first_name);
  if (firstName) payload.first_name = firstName;

  const lastName = readOptionalText(map.last_name);
  if (lastName) payload.last_name = lastName;

  const username = readOptionalText(map.username);
  if (username) payload.username = username;

  const photoUrl = readOptionalText(map.photo_url);
  if (photoUrl) payload.photo_url = photoUrl;

  return payload;
}

export function parseTelegramWidgetFromSearchParams(
  search: URLSearchParams,
): TelegramWidgetUser | null {
  const id = search.get('id');
  const authDate = search.get('auth_date');
  const hash = search.get('hash');
  if (!id || !authDate || !hash) return null;
  return normalizeTelegramWidgetPayload({
    id,
    first_name: search.get('first_name') ?? undefined,
    last_name: search.get('last_name') ?? undefined,
    username: search.get('username') ?? undefined,
    photo_url: search.get('photo_url') ?? undefined,
    auth_date: authDate,
    hash,
  });
}

function decodeBase64UrlUtf8(raw: string): string {
  const base64 = raw.replace(/-/g, '+').replace(/_/g, '/');
  const padLen = (4 - (base64.length % 4)) % 4;
  const padded = `${base64}${'='.repeat(padLen)}`;
  if (typeof globalThis.atob === 'function') {
    const binary = globalThis.atob(padded);
    const bytes = Uint8Array.from(binary, (c) => c.charCodeAt(0));
    return new TextDecoder().decode(bytes);
  }
  return Buffer.from(padded, 'base64').toString('utf8');
}

export function parseTelegramAuthResultFromUrl(
  rawUrlOrHash: string,
): TelegramWidgetUser | null {
  if (!rawUrlOrHash || typeof rawUrlOrHash !== 'string') return null;

  let token: string | null = null;
  try {
    const parsed = new URL(rawUrlOrHash, 'https://www.releasetoday.online');
    token = parsed.searchParams.get('tgAuthResult');
    if (!token && parsed.hash) {
      const cleanHash = parsed.hash.startsWith('#')
        ? parsed.hash.slice(1)
        : parsed.hash;
      token = new URLSearchParams(cleanHash).get('tgAuthResult');
    }
  } catch {
    // Fall back to regex parsing below
  }

  if (!token) {
    const match = /[#?&]tgAuthResult=([A-Za-z0-9\-_=%+/]+)/.exec(rawUrlOrHash);
    if (match && match[1]) {
      try {
        token = decodeURIComponent(match[1]);
      } catch {
        token = match[1];
      }
    }
  }

  if (!token) return null;
  try {
    const normalized = token.replace(/\s+/g, '').replace(/\+/g, '-').replace(/\//g, '_');
    const jsonText = decodeBase64UrlUtf8(normalized);
    const parsed: unknown = JSON.parse(jsonText);
    return normalizeTelegramWidgetPayload(parsed);
  } catch {
    return null;
  }
}

export function stripTelegramAuthResultFromUrl(rawUrl: string): string {
  if (!rawUrl || typeof rawUrl !== 'string') return rawUrl;
  return rawUrl
    .replace(/([?&])tgAuthResult=[A-Za-z0-9\-_=]+&?/g, '$1')
    .replace(/[?&]+$/g, '')
    .replace(/#tgAuthResult=[A-Za-z0-9\-_=]+$/g, '');
}

export function buildTelegramWidgetAuthUrl(params: {
  botId: string;
  origin: string;
  returnTo: string;
  lang?: string;
}): string {
  const url = new URL('https://oauth.telegram.org/auth');
  url.searchParams.set('bot_id', params.botId.trim());
  url.searchParams.set('origin', params.origin.trim());
  url.searchParams.set('request_access', 'write');
  const lang = params.lang?.trim();
  if (lang) {
    url.searchParams.set('lang', lang);
  }
  url.searchParams.set('return_to', params.returnTo.trim());
  return url.toString();
}

export type ParsedTelegramPostMessage =
  | { status: 'auth'; user: TelegramWidgetUser }
  | { status: 'cancelled' }
  | { status: 'ignore' };

export function parseTelegramOAuthPostMessage(
  origin: string,
  rawData: unknown,
  expectedAppOrigin?: string,
): ParsedTelegramPostMessage {
  let payload: unknown = rawData;
  if (typeof payload === 'string') {
    const trimmed = payload.trim();
    if (!trimmed.startsWith('{')) {
      return { status: 'ignore' };
    }
    try {
      payload = JSON.parse(trimmed);
    } catch {
      return { status: 'ignore' };
    }
  }

  if (!payload || typeof payload !== 'object' || Array.isArray(payload)) {
    return { status: 'ignore' };
  }

  const map = payload as Record<string, unknown>;

  if (origin === 'https://oauth.telegram.org') {
    if (map.event !== 'auth_result') {
      return { status: 'ignore' };
    }
    if (!map.result) {
      return { status: 'cancelled' };
    }
    const user = normalizeTelegramWidgetPayload(map.result);
    return user ? { status: 'auth', user } : { status: 'cancelled' };
  }

  if (expectedAppOrigin && origin === expectedAppOrigin) {
    if (map.type === 'TELEGRAM_WIDGET_CALLBACK') {
      const user = normalizeTelegramWidgetPayload(map.user);
      if (user) {
        return { status: 'auth', user };
      }
    }
  }

  return { status: 'ignore' };
}

export function isEmbeddedInIframe(): boolean {
  if (typeof window === 'undefined') return false;
  try {
    return window.self !== window.top;
  } catch {
    return true;
  }
}
