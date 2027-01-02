import { Env } from '../core/env';
import { SettingsStorage } from '../core/storage';
import {
  type ArticleData,
  type ArticlesResponse,
  type AuthActionResult,
  type AuthMeResult,
  type AuthTokenResult,
  type BotJoinData,
  type BotLeaveData,
  type BotStatusData,
  type ContactMessageCreatePayload,
  type ContactMessageResult,
  type CryptoPriceItem,
  type CurrentUserPromptData,
  type ExchangeRateItem,
  type GoldMarketScope,
  type GoldPriceItem,
  type MarketNewsArticle,
  type MarketNewsLang,
  type MemoryProfile,
  type MemorySettings,
  type MemoryStats,
  type PartnerResponse,
  type PublicAdsConfig,
  type SetNewPasswordPayload,
  type SettingItem,
  type TimeOfDay,
  type TopicEntriesResponse,
  type TopicsResponse,
  type UserAdPreference,
  type UserProfile,
  type UserProfileUpdatePayload,
  type UserPromptItem,
  type UserPromptListData,
  type UserPromptSlotUpsertPayload,
  type UserPromptUpsertPayload,
  isTimeOfDay,
  parseArticlesResponse,
  parseAuthUserSummary,
  parseBotJoin,
  parseBotLeave,
  parseBotStatus,
  parseContactMessageResponse,
  parseCryptoPriceList,
  parseCurrentUserPrompt,
  parseExchangeRateList,
  parseGoldPriceList,
  parseMarketNewsList,
  parseMemoryProfile,
  parseMemorySettings,
  parseMemoryStats,
  parsePartnerResponse,
  parsePublicAdsConfig,
  parseSetting,
  parseSingleArticleResponse,
  parseTopicEntriesResponse,
  parseTopicsResponse,
  parseUserAdPreference,
  parseUserProfile,
  parseUserPromptItem,
  parseUserPromptList,
} from '../types/models';
import { extractMustChangePassword } from '../utils/authFlowUtils';
import { buildMemorySettingsRequest } from '../utils/memoryUtils';
import {
  type OAuthCodeProvider,
  type TelegramWidgetUser,
  buildOAuthRedirectEndpointUrl,
  isAllowedAuthRedirectUrl,
  normalizeTelegramWidgetPayload,
} from '../utils/oauthUtils';
import { apiClient, type ApiResponse } from './apiClient';

export class AuthApiException extends Error {
  statusCode: number | null;
  errorCode: string | null;
  constructor(
    message: string,
    statusCode: number | null = null,
    errorCode: string | null = null,
  ) {
    super(message);
    this.name = 'AuthApiException';
    this.statusCode = statusCode;
    this.errorCode = errorCode;
  }
}

export class ApiException extends Error {
  statusCode: number | null;
  constructor(message: string, statusCode: number | null = null) {
    super(message);
    this.name = 'ApiException';
    this.statusCode = statusCode;
  }
}

function asMap(val: unknown): Record<string, unknown> | null {
  return val !== null && typeof val === 'object' && !Array.isArray(val)
    ? (val as Record<string, unknown>)
    : null;
}

function extractAuthErrorCode(res: ApiResponse): string | null {
  const map = asMap(res.body);
  if (!map) return null;
  const detailMap = asMap(map.detail);
  const candidates = [
    map.error_code,
    map.error,
    typeof map.code === 'string' ? map.code : null,
    detailMap?.code,
    detailMap?.error_code,
    detailMap?.error,
  ];
  for (const c of candidates) {
    if (typeof c === 'string' && c.trim().length > 0) {
      return c.trim();
    }
  }
  return null;
}

function extractAuthError(res: ApiResponse, fallback: string): string {
  const map = asMap(res.body);
  if (map) {
    if (typeof map.message === 'string' && map.message.trim().length > 0) {
      return map.message.trim();
    }
    if (typeof map.detail === 'string' && map.detail.trim().length > 0) {
      return map.detail.trim();
    }
    const detailMap = asMap(map.detail);
    if (detailMap) {
      if (typeof detailMap.message === 'string' && detailMap.message.trim().length > 0) {
        return detailMap.message.trim();
      }
      if (typeof detailMap.detail === 'string' && detailMap.detail.trim().length > 0) {
        return detailMap.detail.trim();
      }
    }
    if (Array.isArray(map.detail) && map.detail.length > 0) {
      const msgs = map.detail
        .map((item) => {
          const r = asMap(item);
          return r && typeof r.msg === 'string' ? r.msg.trim() : '';
        })
        .filter((s) => s.length > 0);
      if (msgs.length > 0) return msgs.join('. ');
    }
  }
  if (res.status === null) {
    return 'Unable to reach server. Please check your connection and try again.';
  }
  if (res.status >= 500) {
    return `Authentication service error (${res.status}). Please try again shortly.`;
  }
  return fallback;
}

function unwrapAuthResponse(res: ApiResponse, fallbackError: string): Record<string, unknown> {
  const body = asMap(res.body);
  const errorCode = extractAuthErrorCode(res);
  if (!res.ok || !body) {
    throw new AuthApiException(extractAuthError(res, fallbackError), res.status, errorCode);
  }
  const status = typeof body.status === 'string' ? body.status.toLowerCase() : '';
  const code = typeof body.code === 'number' ? body.code : 0;
  if (status === 'error' || code >= 400) {
    throw new AuthApiException(extractAuthError(res, fallbackError), res.status, errorCode);
  }
  return body;
}

function parseTokenEnvelope(
  body: Record<string, unknown>,
  missingDataMessage: string,
): AuthTokenResult {
  const dataMap = asMap(body.data) ?? (typeof body.access_token === 'string' ? body : null);
  if (!dataMap) {
    throw new AuthApiException(missingDataMessage);
  }
  const accessToken = String(dataMap.access_token ?? '');
  if (!accessToken) {
    throw new AuthApiException('Authentication token missing from response.');
  }
  const mustChangePassword = extractMustChangePassword(body);
  const userMap = asMap(dataMap.user) ?? {};
  const parsedUser = parseAuthUserSummary(userMap);
  const user = {
    ...parsedUser,
    mustChangePassword: parsedUser.mustChangePassword || mustChangePassword,
  };
  const rawExpires = dataMap.expires_in ?? dataMap.expiresIn;
  const expiresIn =
    typeof rawExpires === 'number'
      ? rawExpires
      : parseInt(String(rawExpires ?? '300'), 10) || 300;

  return {
    accessToken,
    refreshToken:
      typeof dataMap.refresh_token === 'string' && dataMap.refresh_token.length > 0
        ? dataMap.refresh_token
        : undefined,
    tokenType: typeof dataMap.token_type === 'string' ? dataMap.token_type : 'Bearer',
    expiresIn,
    mustChangePassword,
    user,
    message: typeof body.message === 'string' ? body.message : '',
  };
}

function ensureOkJson(res: ApiResponse, fallbackPrefix: string): unknown {
  if (!res.ok || res.body === null) {
    const bodyMap = asMap(res.body);
    let bodyMsg =
      (typeof bodyMap?.detail === 'string' && bodyMap.detail.trim()) ||
      (typeof bodyMap?.message === 'string' && bodyMap.message.trim()) ||
      (typeof bodyMap?.error === 'string' && bodyMap.error.trim()) ||
      '';
    if (!bodyMsg && Array.isArray(bodyMap?.detail) && bodyMap.detail.length > 0) {
      bodyMsg = bodyMap.detail
        .map((item) => {
          const r = asMap(item);
          return r && typeof r.msg === 'string' ? r.msg.trim() : '';
        })
        .filter((s) => s.length > 0)
        .join('. ');
    }
    if (!bodyMsg && typeof res.body === 'string') {
      const trimmedText = res.body.trim();
      const looksLikeHtml = /^<!doctype\s+html|^<html\b/i.test(trimmedText);
      if (trimmedText && !looksLikeHtml) {
        bodyMsg = trimmedText.length > 240 ? `${trimmedText.slice(0, 240)}…` : trimmedText;
      }
    }
    const detail = bodyMsg || res.statusText.trim();
    throw new ApiException(
      detail ? detail : `${fallbackPrefix} (${res.status ?? 'network error'})`,
      res.status,
    );
  }
  if (typeof res.body === 'string') {
    try {
      return JSON.parse(res.body);
    } catch {
      throw new ApiException('Failed to parse response.', res.status);
    }
  }
  return res.body;
}

const inFlightOAuthCodeExchanges = new Map<string, Promise<AuthTokenResult>>();

export const AuthRepository = {
  async register(email: string, password: string): Promise<AuthActionResult> {
    const res = await apiClient.post(Env.registerPath, {
      email: email.trim(),
      password: password.trim(),
    });
    const body = unwrapAuthResponse(
      res,
      'Sign up failed. Please check your details and try again.',
    );
    const dataMap = asMap(body.data);
    const user = dataMap ? parseAuthUserSummary(dataMap) : undefined;
    const message =
      typeof body.message === 'string' && body.message.trim().length > 0
        ? body.message.trim()
        : 'Verification code sent to your email.';
    return { message, user };
  },

  async verifyEmail(email: string, otpCode: string): Promise<AuthActionResult> {
    const res = await apiClient.post(Env.verifyEmailPath, {
      email: email.trim(),
      otp_code: otpCode.trim(),
    });
    const body = unwrapAuthResponse(
      res,
      'Invalid or expired verification code. Please try again.',
    );
    const dataMap = asMap(body.data);
    const user = dataMap ? parseAuthUserSummary(dataMap) : undefined;
    const message =
      typeof body.message === 'string' && body.message.trim().length > 0
        ? body.message.trim()
        : 'Email verified successfully.';
    return { message, user };
  },

  async resendOtp(email: string): Promise<string> {
    const res = await apiClient.post(Env.resendOtpPath, {
      email: email.trim(),
    });
    const body = unwrapAuthResponse(
      res,
      'Could not resend verification code. Please try again.',
    );
    const dataMap = asMap(body.data);
    const dataMsg = typeof dataMap?.message === 'string' ? dataMap.message.trim() : '';
    const topMsg = typeof body.message === 'string' ? body.message.trim() : '';
    if (dataMsg) return dataMsg;
    if (topMsg) return topMsg;
    return 'A new 6-digit verification code has been sent to your email.';
  },

  async login(username: string, password: string): Promise<AuthTokenResult> {
    const res = await apiClient.post(Env.loginPath, {
      username: username.trim(),
      password: password.trim(),
    });
    const body = unwrapAuthResponse(res, 'Invalid email or password.');
    return parseTokenEnvelope(body, 'Unexpected login response from server.');
  },

  async me(): Promise<AuthMeResult> {
    const res = await apiClient.get(Env.authMePath);
    const body = unwrapAuthResponse(res, 'Unable to verify current session.');
    const dataMap = asMap(body.data) ?? body;
    const userMap = asMap(dataMap.user) ?? dataMap;
    const mustChangePassword = extractMustChangePassword(body);
    const parsedUser = parseAuthUserSummary(userMap);
    return {
      mustChangePassword,
      user: {
        ...parsedUser,
        mustChangePassword: parsedUser.mustChangePassword || mustChangePassword,
      },
    };
  },

  async setNewPassword(payload: SetNewPasswordPayload): Promise<AuthTokenResult> {
    const res = await apiClient.post(Env.setNewPasswordPath, {
      current_password: payload.current_password,
      new_password: payload.new_password,
      confirm_password: payload.confirm_password,
    });
    const body = unwrapAuthResponse(
      res,
      'Could not update password. Please verify your temporary password and try again.',
    );
    return parseTokenEnvelope(body, 'Unexpected password update response from server.');
  },

  async getOAuthAuthSession(
    provider: OAuthCodeProvider,
    options: {
      redirectUri: string;
      state: string;
      prompt?: string;
    },
  ): Promise<{ authUrl: string; redirectUri: string; state: string }> {
    const loginPath = provider === 'linkedin' ? Env.linkedinLoginPath : Env.googleLoginPath;
    const providerLabel = provider === 'linkedin' ? 'LinkedIn' : 'Google';
    const query: Record<string, string | boolean> = {
      redirect_uri: options.redirectUri,
      state: options.state,
    };
    if (options.prompt && options.prompt.trim().length > 0) {
      query.prompt = options.prompt.trim();
    }
    const res = await apiClient.get(loginPath, query);
    const body = unwrapAuthResponse(res, `Unable to start ${providerLabel} sign-in.`);
    const dataMap = asMap(body.data) ?? body;
    const authUrl = typeof dataMap.auth_url === 'string' ? dataMap.auth_url.trim() : '';
    if (!isAllowedAuthRedirectUrl(authUrl)) {
      throw new AuthApiException('Invalid authorization URL returned by auth server.', res.status);
    }
    const resolvedRedirectUri =
      typeof dataMap.redirect_uri === 'string' && dataMap.redirect_uri.trim().length > 0
        ? dataMap.redirect_uri.trim()
        : options.redirectUri;
    const resolvedState =
      typeof dataMap.state === 'string' && dataMap.state.trim().length > 0
        ? dataMap.state.trim()
        : options.state;
    return {
      authUrl,
      redirectUri: resolvedRedirectUri,
      state: resolvedState,
    };
  },

  async exchangeOAuthCode(
    provider: OAuthCodeProvider,
    options: {
      code: string;
      redirectUri: string;
    },
  ): Promise<AuthTokenResult> {
    const loginPath = provider === 'linkedin' ? Env.linkedinLoginPath : Env.googleLoginPath;
    const providerLabel = provider === 'linkedin' ? 'LinkedIn' : 'Google';
    const key = `${provider}::${options.redirectUri}::${options.code}`;
    const existing = inFlightOAuthCodeExchanges.get(key);
    if (existing) {
      return existing;
    }

    const request = (async () => {
      const res = await apiClient.post(loginPath, {
        code: options.code,
        redirect_uri: options.redirectUri,
      });
      const body = unwrapAuthResponse(res, `Could not complete ${providerLabel} sign-in.`);
      return parseTokenEnvelope(body, 'Unexpected OAuth authentication response from server.');
    })().finally(() => {
      inFlightOAuthCodeExchanges.delete(key);
    });

    inFlightOAuthCodeExchanges.set(key, request);
    return request;
  },

  async getGoogleAuthSession(options: {
    redirectUri: string;
    state: string;
    prompt?: string;
  }): Promise<{ authUrl: string; redirectUri: string; state: string }> {
    return this.getOAuthAuthSession('google', options);
  },

  async exchangeGoogleCode(options: {
    code: string;
    redirectUri: string;
  }): Promise<AuthTokenResult> {
    return this.exchangeOAuthCode('google', options);
  },

  getLinkedInRedirectUrl(options: {
    redirectUri: string;
    state: string;
  }): string {
    const baseUrl =
      Env.useProxy && typeof window !== 'undefined' && window.location?.origin
        ? window.location.origin
        : Env.apiUrl;
    return buildOAuthRedirectEndpointUrl({
      baseUrl,
      path: Env.linkedinLoginPath,
      redirectUri: options.redirectUri,
      state: options.state,
    });
  },

  async getLinkedInAuthSession(options: {
    redirectUri: string;
    state: string;
    prompt?: string;
  }): Promise<{ authUrl: string; redirectUri: string; state: string }> {
    return this.getOAuthAuthSession('linkedin', options);
  },

  async exchangeLinkedInCode(options: {
    code: string;
    redirectUri: string;
  }): Promise<AuthTokenResult> {
    return this.exchangeOAuthCode('linkedin', options);
  },

  async loginWithTelegramWidget(rawPayload: TelegramWidgetUser): Promise<AuthTokenResult> {
    const payload = normalizeTelegramWidgetPayload(rawPayload);
    if (!payload) {
      throw new AuthApiException('Invalid Telegram Login Widget response.');
    }
    const res = await apiClient.post(Env.telegramLoginPath, payload);
    const body = unwrapAuthResponse(
      res,
      'Could not complete Telegram sign-in.',
    );
    return parseTokenEnvelope(body, 'Unexpected Telegram authentication response from server.');
  },

  async deleteAccount(): Promise<string> {
    const res = await apiClient.delete(Env.deleteAccountPath);
    if (!res.ok) {
      throw new AuthApiException(
        extractAuthError(res, 'Failed to delete account. Please try again.'),
        res.status,
        extractAuthErrorCode(res),
      );
    }
    if (res.body === null || res.body === undefined || res.body === '') {
      return 'Your account has been deleted.';
    }
    const body = unwrapAuthResponse(
      res,
      'Failed to delete account. Please try again.',
    );
    const dataMap = asMap(body.data);
    const msg =
      (typeof body.message === 'string' && body.message.trim()) ||
      (dataMap && typeof dataMap.message === 'string' && dataMap.message.trim()) ||
      'Your account has been deleted.';
    return msg;
  },
};

export interface ArticleClickOptions {
  searchQuery?: string;
  dwellSeconds?: number;
  feedback?: 'thumbs_up' | 'thumbs_down' | 'not_relevant';
}

const ALLOWED_SHARE_PLATFORMS = new Set([
  'facebook',
  'telegram',
  'whatsapp',
  'twitter',
  'linkedin',
  'copy_link',
  'email',
  'other',
]);

const ALLOWED_CLICK_FEEDBACK = new Set([
  'thumbs_up',
  'thumbs_down',
  'not_relevant',
]);

function parsePositiveArticleId(articleId: number | string | undefined | null): number | null {
  if (typeof articleId === 'number') {
    return Number.isSafeInteger(articleId) && articleId > 0 ? articleId : null;
  }
  if (typeof articleId === 'string') {
    const trimmed = articleId.trim();
    if (!/^\d+$/.test(trimmed)) return null;
    const parsed = Number(trimmed);
    return Number.isSafeInteger(parsed) && parsed > 0 ? parsed : null;
  }
  return null;
}

function normalizeSharePlatform(platform?: string): string {
  const normalized = platform?.trim().toLowerCase() ?? '';
  if (normalized === 'x') return 'twitter';
  return ALLOWED_SHARE_PLATFORMS.has(normalized) ? normalized : 'other';
}

export const NewsRepository = {
  async latest(
    page = 1,
    limit = 10,
    explain = true,
    language?: 'en' | 'km',
  ): Promise<ArticlesResponse> {
    const safePage = Number.isFinite(page) && page >= 1 ? Math.trunc(page) : 1;
    const params: Record<string, number | boolean> = {
      page: safePage,
      limit,
      explain,
    };
    const res = await apiClient.get(
      Env.latestPath,
      params,
      language ? { language } : undefined,
    );
    const json = ensureOkJson(res, 'Failed to load articles');
    return parseArticlesResponse(json);
  },

  async latestFeed(limit = 50): Promise<ArticlesResponse> {
    const cleanBase = Env.articlesPath.replace(/\/+$/, '');
    const res = await apiClient.get(`${cleanBase}/`, { limit });
    const json = ensureOkJson(res, 'Failed to load news feed');
    return parseArticlesResponse(json);
  },

  async getById(articleId: number | string): Promise<ArticleData | null> {
    const cleanId = encodeURIComponent(String(articleId).trim());
    if (!cleanId) return null;
    const cleanBase = Env.articlesPath.replace(/\/+$/, '');
    const res = await apiClient.get(`${cleanBase}/${cleanId}`);
    const json = ensureOkJson(res, 'Failed to load article');
    return parseSingleArticleResponse(json);
  },

  async search(query: string, limit = 20, topicId?: number | null): Promise<ArticlesResponse> {
    const params: Record<string, string | number | undefined> = {
      [Env.searchParam]: query,
      limit,
    };
    if (topicId !== undefined && topicId !== null) {
      params.topicId = topicId;
    }
    const res = await apiClient.get(Env.searchPath, params);
    const json = ensureOkJson(res, 'Failed to search articles');
    return parseArticlesResponse(json);
  },

  async partners(page = 1, limit = 50): Promise<PartnerResponse> {
    const res = await apiClient.get(Env.partnersPath, { page, limit });
    const json = ensureOkJson(res, 'Failed to load partners');
    return parsePartnerResponse(json);
  },

  async trackClick(
    articleId: number | string | undefined | null,
    options?: ArticleClickOptions,
  ): Promise<void> {
    const id = parsePositiveArticleId(articleId);
    if (id === null) return;

    const query: Record<string, string | number | undefined> = {};
    const trimmedSearch = options?.searchQuery?.trim();
    if (trimmedSearch) {
      query.search_query = trimmedSearch.slice(0, 200);
    }
    if (
      typeof options?.dwellSeconds === 'number' &&
      Number.isFinite(options.dwellSeconds) &&
      options.dwellSeconds >= 0
    ) {
      query.dwell_seconds = Math.trunc(options.dwellSeconds);
    }
    if (options?.feedback && ALLOWED_CLICK_FEEDBACK.has(options.feedback)) {
      query.feedback = options.feedback;
    }

    try {
      await apiClient.post(
        `${Env.articlesPath}/${id}/click`,
        undefined,
        Object.keys(query).length > 0 ? query : undefined,
        { keepalive: true, silentNetworkError: true },
      );
    } catch {
      // Non-blocking telemetry trigger
    }
  },

  async trackShare(
    articleId: number | string | undefined | null,
    platform?: string,
  ): Promise<void> {
    const id = parsePositiveArticleId(articleId);
    if (id === null) return;

    const normalizedPlatform = normalizeSharePlatform(platform);
    try {
      await apiClient.post(
        `${Env.articlesPath}/${id}/share`,
        undefined,
        { platform: normalizedPlatform },
        { keepalive: true, silentNetworkError: true },
      );
    } catch {
      // Non-blocking telemetry trigger
    }
  },

  async syncSettings(): Promise<Record<string, SettingItem>> {
    try {
      const res = await apiClient.get(Env.settingsPath);
      const json = asMap(ensureOkJson(res, 'Failed to load settings'));
      const rawList = json && Array.isArray(json.data) ? json.data : null;
      if (!rawList) return SettingsStorage.getAll();

      const localMap = SettingsStorage.getAll();
      const toUpdate: SettingItem[] = [];

      for (const item of rawList) {
        if (!asMap(item)) continue;
        const remote = parseSetting(item);
        if (!remote.slug) continue;
        const local = localMap[remote.slug];
        if (!local) {
          toUpdate.push(remote);
          continue;
        }
        const remoteMs = remote.updatedAt ? Date.parse(remote.updatedAt) : NaN;
        const localMs = local.updatedAt ? Date.parse(local.updatedAt) : NaN;
        const shouldUpdate =
          Number.isNaN(localMs) ||
          (!Number.isNaN(remoteMs) && remoteMs > localMs) ||
          (Number.isNaN(remoteMs) &&
            (remote.title !== local.title || remote.contentHtml !== local.contentHtml));
        if (shouldUpdate) {
          toUpdate.push(remote);
        }
      }

      if (toUpdate.length > 0) {
        SettingsStorage.putAll(toUpdate);
      }
      return SettingsStorage.getAll();
    } catch {
      return SettingsStorage.getAll();
    }
  },
};

export const TopicRepository = {
  async topics(limit = 10, offset = 0): Promise<TopicsResponse> {
    const res = await apiClient.get(Env.topicsPath, { limit, offset });
    const json = ensureOkJson(res, 'Failed to load topics');
    return parseTopicsResponse(json);
  },

  async deleteTopic(topicId: number): Promise<boolean> {
    const res = await apiClient.delete(`${Env.topicsPath}/${topicId}`);
    if (!res.ok) {
      const bodyMap = asMap(res.body);
      const bodyMsg =
        (typeof bodyMap?.detail === 'string' && bodyMap.detail.trim()) ||
        (typeof bodyMap?.message === 'string' && bodyMap.message.trim()) ||
        '';
      const detail = bodyMsg || res.statusText.trim();
      throw new ApiException(
        detail ? detail : `Failed to delete topic (${res.status ?? 'network error'})`,
      );
    }
    return true;
  },

  async entries(topicId: number, limit = 10, offset = 0): Promise<TopicEntriesResponse> {
    const res = await apiClient.get(`${Env.topicsPath}/${topicId}/entries`, {
      limit,
      offset,
    });
    const json = ensureOkJson(res, 'Failed to load topic entries');
    return parseTopicEntriesResponse(json);
  },
};

export const ProfileRepository = {
  async get(): Promise<UserProfile> {
    const res = await apiClient.get(Env.profilePath);
    const json = ensureOkJson(res, 'Failed to load profile');
    return parseUserProfile(json);
  },

  async update(payload: UserProfileUpdatePayload | FormData): Promise<UserProfile> {
    const res = await apiClient.put(Env.profilePath, payload);
    const json = ensureOkJson(res, 'Failed to update profile');
    return parseUserProfile(json);
  },

  async create(payload: UserProfileUpdatePayload | FormData): Promise<UserProfile> {
    const res = await apiClient.post(Env.profilePath, payload);
    const json = ensureOkJson(res, 'Failed to create profile');
    return parseUserProfile(json);
  },
};

export const ContactRepository = {
  async submit(payload: ContactMessageCreatePayload): Promise<ContactMessageResult> {
    const res = await apiClient.post(Env.contactUsPath, {
      username: payload.username.trim(),
      email: payload.email.trim(),
      title: payload.title.trim(),
      message: payload.message.trim(),
    });
    const json = ensureOkJson(res, 'Failed to send message');
    const bodyMap = asMap(json);
    const statusStr = typeof bodyMap?.status === 'string' ? bodyMap.status.toLowerCase() : '';
    const codeNum = typeof bodyMap?.code === 'number' ? bodyMap.code : 0;
    if (statusStr === 'error' || codeNum >= 400) {
      const msg =
        (typeof bodyMap?.message === 'string' && bodyMap.message.trim()) ||
        (typeof bodyMap?.detail === 'string' && bodyMap.detail.trim()) ||
        'Failed to send message. Please try again.';
      throw new ApiException(msg, codeNum || res.status);
    }
    return parseContactMessageResponse(json);
  },
};

export const AdsRepository = {
  async getConfig(): Promise<PublicAdsConfig> {
    const res = await apiClient.get(Env.adsPath);
    const json = ensureOkJson(res, 'Failed to load ads configuration');
    return parsePublicAdsConfig(json);
  },

  async updatePreference(adsEnabled: boolean): Promise<UserAdPreference> {
    const res = await apiClient.put(`${Env.adsPath}/preference`, {
      ads_enabled: adsEnabled,
    });
    const json = ensureOkJson(res, 'Failed to update ad preference');
    return parseUserAdPreference(json);
  },
};

function ensureMemoryOkJson(res: ApiResponse, fallbackPrefix: string): unknown {
  const json = ensureOkJson(res, fallbackPrefix);
  const bodyMap = asMap(json);
  const statusStr = typeof bodyMap?.status === 'string' ? bodyMap.status.toLowerCase() : '';
  const codeNum = typeof bodyMap?.code === 'number' ? bodyMap.code : 0;
  if (statusStr === 'error' || (codeNum !== 0 && codeNum !== 200)) {
    const msg =
      (typeof bodyMap?.message === 'string' && bodyMap.message.trim()) ||
      (typeof bodyMap?.detail === 'string' && bodyMap.detail.trim()) ||
      fallbackPrefix;
    const isAuthErr = /auth|sign in|login|token|unauthori/i.test(msg);
    throw new ApiException(msg, isAuthErr ? 401 : res.status);
  }
  return json;
}

export const MemoryRepository = {
  async getSettings(): Promise<MemorySettings> {
    const res = await apiClient.get(`${Env.memoryPath}/settings`);
    const json = ensureMemoryOkJson(res, 'Failed to load personalization settings');
    return parseMemorySettings(json);
  },

  async updateSettings(settings: MemorySettings): Promise<MemorySettings> {
    const { query, body } = buildMemorySettingsRequest(settings);
    const res = await apiClient.put(`${Env.memoryPath}/settings`, body, query);
    const json = ensureMemoryOkJson(res, 'Failed to update personalization settings');
    const map = asMap(json);
    const dataMap = asMap(map?.data);
    if (dataMap && ('memory_enabled' in dataMap || 'retain_days' in dataMap)) {
      return parseMemorySettings(json);
    }
    return {
      ...settings,
      personalizationStrength: query.personalization_strength,
      retainDays: query.retain_days,
      explicitInterests: body.explicit_interests,
      blockedTopics: body.blocked_topics,
    };
  },

  async getProfile(): Promise<MemoryProfile> {
    const res = await apiClient.get(`${Env.memoryPath}/profile`);
    const json = ensureMemoryOkJson(res, 'Failed to load learned profile');
    return parseMemoryProfile(json);
  },

  async resetProfile(): Promise<string> {
    const res = await apiClient.delete(`${Env.memoryPath}/profile`);
    const json = ensureMemoryOkJson(res, 'Failed to reset learned profile');
    const map = asMap(json);
    const dataMap = asMap(map?.data);
    const msg =
      (typeof dataMap?.message === 'string' && dataMap.message.trim()) ||
      (typeof map?.message === 'string' && map.message.trim()) ||
      'Memory profile reset successfully';
    return msg;
  },

  async getStats(): Promise<MemoryStats> {
    const res = await apiClient.get(`${Env.memoryPath}/stats`);
    const json = ensureMemoryOkJson(res, 'Failed to load memory statistics');
    return parseMemoryStats(json);
  },
};

function ensureEnvelopeOkJson(res: ApiResponse, fallbackPrefix: string): unknown {
  const json = ensureOkJson(res, fallbackPrefix);
  const bodyMap = asMap(json);
  const statusStr = typeof bodyMap?.status === 'string' ? bodyMap.status.toLowerCase() : '';
  const codeNum = typeof bodyMap?.code === 'number' ? bodyMap.code : 0;
  if (statusStr === 'error' || (codeNum !== 0 && (codeNum < 200 || codeNum >= 300))) {
    const msg =
      (typeof bodyMap?.message === 'string' && bodyMap.message.trim()) ||
      (typeof bodyMap?.detail === 'string' && bodyMap.detail.trim()) ||
      fallbackPrefix;
    const isAuthErr = /auth|sign in|login|token|unauthori/i.test(msg);
    throw new ApiException(msg, isAuthErr ? 401 : codeNum || res.status);
  }
  return json;
}

const MAX_USER_PROMPT_LENGTH = 2000;

function validatePromptText(raw: string): string {
  const trimmed = raw.trim();
  if (!trimmed) {
    throw new ApiException('Prompt cannot be empty.', 400);
  }
  if (trimmed.length > MAX_USER_PROMPT_LENGTH) {
    throw new ApiException(
      `Prompt must be ${MAX_USER_PROMPT_LENGTH} characters or fewer.`,
      400,
    );
  }
  return trimmed;
}

export const UserPromptsRepository = {
  async list(): Promise<UserPromptListData> {
    const res = await apiClient.get(Env.userPromptsPath);
    const json = ensureEnvelopeOkJson(res, 'Failed to load assistant prompts');
    return parseUserPromptList(json);
  },

  async batchUpsert(items: UserPromptSlotUpsertPayload[]): Promise<UserPromptListData> {
    if (!Array.isArray(items) || items.length < 1 || items.length > 4) {
      throw new ApiException('Provide between 1 and 4 time-of-day prompts to save.', 400);
    }
    const normalized = items.map((entry) => {
      if (!isTimeOfDay(entry.timeOfDay)) {
        throw new ApiException('Invalid time-of-day slot.', 400);
      }
      return {
        time_of_day: entry.timeOfDay,
        prompt: validatePromptText(entry.prompt),
        is_active: entry.isActive ?? true,
      };
    });
    const res = await apiClient.put(Env.userPromptsPath, { items: normalized });
    const json = ensureEnvelopeOkJson(res, 'Failed to save assistant prompts');
    return parseUserPromptList(json);
  },

  async getCurrent(timezone?: string): Promise<CurrentUserPromptData> {
    const tz = timezone?.trim();
    const res = await apiClient.get(
      `${Env.userPromptsPath}/current`,
      tz ? { timezone: tz } : undefined,
    );
    const json = ensureEnvelopeOkJson(res, 'Failed to load current assistant prompt');
    return parseCurrentUserPrompt(json);
  },

  async getBySlot(timeOfDay: TimeOfDay): Promise<UserPromptItem | null> {
    if (!isTimeOfDay(timeOfDay)) {
      throw new ApiException('Invalid time-of-day slot.', 400);
    }
    const res = await apiClient.get(`${Env.userPromptsPath}/${timeOfDay}`);
    if (res.status === 404) return null;
    const json = ensureEnvelopeOkJson(res, 'Failed to load assistant prompt');
    return parseUserPromptItem(json);
  },

  async upsert(
    timeOfDay: TimeOfDay,
    payload: UserPromptUpsertPayload,
  ): Promise<UserPromptItem> {
    if (!isTimeOfDay(timeOfDay)) {
      throw new ApiException('Invalid time-of-day slot.', 400);
    }
    const prompt = validatePromptText(payload.prompt);
    const res = await apiClient.put(`${Env.userPromptsPath}/${timeOfDay}`, {
      prompt,
      is_active: payload.isActive ?? true,
    });
    const json = ensureEnvelopeOkJson(res, 'Failed to save assistant prompt');
    const parsed = parseUserPromptItem(json);
    if (!parsed) {
      throw new ApiException('Invalid response when saving assistant prompt', res.status);
    }
    return parsed;
  },

  async remove(timeOfDay: TimeOfDay): Promise<string> {
    if (!isTimeOfDay(timeOfDay)) {
      throw new ApiException('Invalid time-of-day slot.', 400);
    }
    const res = await apiClient.delete(`${Env.userPromptsPath}/${timeOfDay}`);
    const json = ensureEnvelopeOkJson(res, 'Failed to delete assistant prompt');
    const map = asMap(json);
    const dataMap = asMap(map?.data);
    return (
      (typeof dataMap?.message === 'string' && dataMap.message.trim()) ||
      (typeof map?.message === 'string' && map.message.trim()) ||
      'Assistant prompt deleted.'
    );
  },
};

async function getBotWithFallback(
  path: string,
  action: 'status' | 'join' | 'leave',
  preferProxy = false,
): Promise<ApiResponse> {
  if (preferProxy) {
    const proxied = await apiClient.get(path, undefined, { overrideBase: Env.proxyBase });
    if (proxied.status === 404 && path !== `/bot/${action}`) {
      return apiClient.get(`/bot/${action}`, undefined, { overrideBase: Env.proxyBase });
    }
    return proxied;
  }

  const direct = await apiClient.get(path, undefined, {
    overrideBase: Env.telegramBotUrl,
  });
  const isOnline = typeof navigator === 'undefined' || navigator.onLine !== false;
  if (isOnline && (direct.status === null || direct.status === 404)) {
    const proxied = await apiClient.get(path, undefined, { overrideBase: Env.proxyBase });
    if (proxied.status === 404 && path !== `/bot/${action}`) {
      return apiClient.get(`/bot/${action}`, undefined, { overrideBase: Env.proxyBase });
    }
    return proxied;
  }
  return direct;
}

export const BotRepository = {
  async getStatus(): Promise<BotStatusData> {
    const res = await getBotWithFallback(Env.botStatusPath, 'status');
    const json = ensureEnvelopeOkJson(res, 'Failed to check Telegram bot status');
    return parseBotStatus(json);
  },

  async join(): Promise<BotJoinData> {
    // Route /v1/join through same-origin /api so 3xx Location and X-Redirect-Url
    // headers are captured safely without browser CORS redirect errors.
    const res = await getBotWithFallback(Env.botJoinPath, 'join', true);
    const json = ensureEnvelopeOkJson(res, 'Failed to start Telegram bot join');
    return parseBotJoin(json);
  },

  async leave(): Promise<BotLeaveData> {
    const res = await getBotWithFallback(Env.botLeavePath, 'leave');
    if (res.ok && res.body === null) {
      return parseBotLeave({});
    }
    const json = ensureEnvelopeOkJson(res, 'Failed to leave Telegram bot');
    return parseBotLeave(json);
  },
};

export const MarketsRepository = {
  async goldLatest(params?: {
    market?: GoldMarketScope;
    sourceName?: string;
    purity?: string;
  }): Promise<GoldPriceItem[]> {
    const res = await apiClient.get(`${Env.goldPath}/latest`, {
      market: params?.market,
      source_name: params?.sourceName,
      purity: params?.purity,
    });
    const json = ensureEnvelopeOkJson(res, 'Failed to load gold prices');
    return parseGoldPriceList(json);
  },

  async goldHistory(params?: {
    market?: GoldMarketScope;
    sourceName?: string;
    purity?: string;
    unit?: string;
    hours?: number;
    limit?: number;
  }): Promise<GoldPriceItem[]> {
    const res = await apiClient.get(`${Env.goldPath}/history`, {
      market: params?.market,
      source_name: params?.sourceName,
      purity: params?.purity,
      unit: params?.unit,
      hours: params?.hours ?? 24,
      limit: params?.limit ?? 200,
    });
    const json = ensureEnvelopeOkJson(res, 'Failed to load gold price history');
    return parseGoldPriceList(json);
  },

  async goldNews(params?: {
    hours?: number;
    limit?: number;
  }): Promise<MarketNewsArticle[]> {
    const res = await apiClient.get(`${Env.goldPath}/news`, {
      hours: params?.hours ?? 72,
      limit: params?.limit ?? 20,
    });
    const json = ensureEnvelopeOkJson(res, 'Failed to load gold news');
    return parseMarketNewsList(json, 'gold');
  },

  async cryptoLatest(params?: {
    sourceName?: string;
    symbol?: string;
  }): Promise<CryptoPriceItem[]> {
    const res = await apiClient.get(`${Env.cryptoPath}/latest`, {
      source_name: params?.sourceName,
      symbol: params?.symbol,
    });
    const json = ensureEnvelopeOkJson(res, 'Failed to load crypto prices');
    return parseCryptoPriceList(json);
  },

  async cryptoHistory(params?: {
    sourceName?: string;
    symbol?: string;
    hours?: number;
    limit?: number;
  }): Promise<CryptoPriceItem[]> {
    const res = await apiClient.get(`${Env.cryptoPath}/history`, {
      source_name: params?.sourceName,
      symbol: params?.symbol,
      hours: params?.hours ?? 24,
      limit: params?.limit ?? 200,
    });
    const json = ensureEnvelopeOkJson(res, 'Failed to load crypto price history');
    return parseCryptoPriceList(json);
  },

  async cryptoNews(params?: {
    lang?: MarketNewsLang;
    hours?: number;
    limit?: number;
  }): Promise<MarketNewsArticle[]> {
    const res = await apiClient.get(`${Env.cryptoPath}/news`, {
      lang: params?.lang ?? 'all',
      hours: params?.hours ?? 72,
      limit: params?.limit ?? 20,
    });
    const json = ensureEnvelopeOkJson(res, 'Failed to load crypto news');
    return parseMarketNewsList(json, 'crypto');
  },

  async exchangeRatesLatest(params?: {
    sourceName?: string;
    baseCurrency?: string;
    targetCurrency?: string;
  }): Promise<ExchangeRateItem[]> {
    const res = await apiClient.get(`${Env.exchangeRatesPath}/latest`, {
      source_name: params?.sourceName,
      base_currency: params?.baseCurrency,
      target_currency: params?.targetCurrency,
    });
    const json = ensureEnvelopeOkJson(res, 'Failed to load exchange rates');
    return parseExchangeRateList(json);
  },

  async exchangeRatesHistory(params?: {
    sourceName?: string;
    baseCurrency?: string;
    targetCurrency?: string;
    hours?: number;
    limit?: number;
  }): Promise<ExchangeRateItem[]> {
    const res = await apiClient.get(`${Env.exchangeRatesPath}/history`, {
      source_name: params?.sourceName,
      base_currency: params?.baseCurrency,
      target_currency: params?.targetCurrency,
      hours: params?.hours ?? 72,
      limit: params?.limit ?? 200,
    });
    const json = ensureEnvelopeOkJson(res, 'Failed to load exchange rate history');
    return parseExchangeRateList(json);
  },

  async exchangeRatesNews(params?: {
    lang?: MarketNewsLang;
    hours?: number;
    limit?: number;
  }): Promise<MarketNewsArticle[]> {
    const res = await apiClient.get(`${Env.exchangeRatesPath}/news`, {
      lang: params?.lang ?? 'all',
      hours: params?.hours ?? 72,
      limit: params?.limit ?? 20,
    });
    const json = ensureEnvelopeOkJson(res, 'Failed to load exchange rate news');
    return parseMarketNewsList(json, 'exchange-rates');
  },
};
