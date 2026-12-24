import type {
  ArticleData,
  ArticlesPagination,
  AuthUserSummary,
  PartnerItem,
  PublicAdsConfig,
  SettingItem,
  UserProfile,
} from '../types/models';
import { parseAuthUserSummary, parseSetting, parseUserProfile } from '../types/models';
import {
  type ParsedCacheEntry,
  parseCacheEnvelope,
  serializeCacheEnvelope,
} from '../utils/cacheUtils';
import type { PendingOAuthRequest } from '../utils/oauthUtils';
import type { ReaderFontSize } from '../utils/readingUtils';
import { detectBrowserRegionLanguage } from '../utils/regionUtils';

const memoryFallback = new Map<string, string>();

function readRaw(key: string): string | null {
  try {
    const val = window.localStorage.getItem(key);
    if (val !== null) return val;
  } catch {
    // Ignore storage errors
  }
  return memoryFallback.get(key) ?? null;
}

function writeRaw(key: string, value: string): void {
  memoryFallback.set(key, value);
  try {
    window.localStorage.setItem(key, value);
  } catch {
    // Ignore storage errors
  }
}

function removeRaw(key: string): void {
  memoryFallback.delete(key);
  try {
    window.localStorage.removeItem(key);
  } catch {
    // Ignore storage errors
  }
}

const KEYS = {
  accessToken: 'auth.access_token',
  refreshToken: 'auth.refresh_token',
  tokenType: 'auth.token_type',
  expiresAt: 'auth.expires_at',
  user: 'auth.user',
  provider: 'auth.provider',
  pendingOAuth: 'auth.oauth_pending',
  language: 'app.language_code.v2',
  explicitLanguage: 'app.language_explicit.v1',
  regionLanguage: 'app.region_language.v1',
  themeMode: 'app.theme_mode',
  christmasTheme: 'app.christmas_theme.v1',
  readerFontSize: 'app.reader_font_size.v1',
  sidebarOpen: 'app.sidebar_open.v1',
  settingsCache: 'settings.cache.v1',
  homeArticlesCache: 'feed.home_articles.v1',
  moreArticlesCache: 'feed.more_articles.v1',
  partnersCache: 'feed.partners.v1',
  anonAdsCache: 'feed.anon_ads.v1',
  profileCache: 'auth.profile_cache.v1',
};

export const AuthStorage = {
  saveToken(params: {
    accessToken: string;
    refreshToken?: string | null;
    tokenType?: string;
    expiresInSeconds?: number;
    provider?: string;
  }): void {
    writeRaw(KEYS.accessToken, params.accessToken);
    if (params.refreshToken) {
      writeRaw(KEYS.refreshToken, params.refreshToken);
    } else if (params.refreshToken === null) {
      removeRaw(KEYS.refreshToken);
    }
    if (params.tokenType) {
      writeRaw(KEYS.tokenType, params.tokenType);
    }
    if (params.provider) {
      writeRaw(KEYS.provider, params.provider);
    }
    if (params.expiresInSeconds && params.expiresInSeconds > 0) {
      const expiresAt = new Date(Date.now() + params.expiresInSeconds * 1000).toISOString();
      writeRaw(KEYS.expiresAt, expiresAt);
    }
  },

  get provider(): string {
    return readRaw(KEYS.provider) || 'email';
  },

  get accessToken(): string | null {
    return readRaw(KEYS.accessToken);
  },

  get refreshToken(): string | null {
    return readRaw(KEYS.refreshToken);
  },

  get tokenType(): string | null {
    return readRaw(KEYS.tokenType);
  },

  get expiresAt(): Date | null {
    const raw = readRaw(KEYS.expiresAt);
    if (!raw) return null;
    const ms = Date.parse(raw);
    return Number.isNaN(ms) ? null : new Date(ms);
  },

  get isAccessTokenExpired(): boolean {
    const at = this.expiresAt;
    if (!at) return true;
    return at.getTime() < Date.now() + 60_000;
  },

  saveUser(user: AuthUserSummary): void {
    writeRaw(
      KEYS.user,
      JSON.stringify({
        user_id: user.userId,
        username: user.username,
        email: user.email,
        role: user.role,
        is_active: user.isActive,
        is_verified: user.isVerified,
        must_change_password: Boolean(user.mustChangePassword),
        first_name: user.firstName,
        last_name: user.lastName,
        avatar_url: user.avatarUrl,
      }),
    );
  },

  get user(): AuthUserSummary | null {
    const raw = readRaw(KEYS.user);
    if (!raw) return null;
    try {
      return parseAuthUserSummary(JSON.parse(raw));
    } catch {
      return null;
    }
  },

  clearTokens(): void {
    removeRaw(KEYS.accessToken);
    removeRaw(KEYS.refreshToken);
    removeRaw(KEYS.tokenType);
    removeRaw(KEYS.expiresAt);
  },

  clear(): void {
    this.clearTokens();
    removeRaw(KEYS.user);
    removeRaw(KEYS.provider);
  },

  savePendingOAuth(req: PendingOAuthRequest): void {
    writeRaw(KEYS.pendingOAuth, JSON.stringify(req));
  },

  readPendingOAuth(): PendingOAuthRequest | null {
    const raw = readRaw(KEYS.pendingOAuth);
    if (!raw) return null;
    try {
      const parsed = JSON.parse(raw) as Partial<PendingOAuthRequest> | null;
      if (
        !parsed ||
        (parsed.provider !== 'google' &&
          parsed.provider !== 'linkedin' &&
          parsed.provider !== 'telegram') ||
        typeof parsed.state !== 'string' ||
        typeof parsed.redirectUri !== 'string' ||
        typeof parsed.createdAt !== 'number'
      ) {
        return null;
      }
      return parsed as PendingOAuthRequest;
    } catch {
      return null;
    }
  },

  clearPendingOAuth(): void {
    removeRaw(KEYS.pendingOAuth);
  },
};

function getProfileCacheKey(userId?: string | null): string | null {
  const trimmed = typeof userId === 'string' ? userId.trim() : '';
  if (!trimmed) return null;
  return `${KEYS.profileCache}.${trimmed}`;
}

export const ProfileStorage = {
  get(userId?: string | null): UserProfile | null {
    const key = getProfileCacheKey(userId);
    if (!key) return null;
    const raw = readRaw(key);
    if (!raw) return null;
    try {
      const parsed = JSON.parse(raw) as unknown;
      if (!parsed || typeof parsed !== 'object') return null;
      const profile = parseUserProfile(parsed);
      if (!profile.userId && !profile.email && !profile.username) return null;
      return profile;
    } catch {
      return null;
    }
  },

  save(profile: UserProfile, userId?: string | null): void {
    const key = getProfileCacheKey(userId ?? profile.userId);
    if (!key) return;
    writeRaw(
      key,
      JSON.stringify({
        id: profile.id,
        user_id: profile.userId,
        username: profile.username,
        email: profile.email,
        role: profile.role,
        roles: profile.roles,
        permissions: profile.permissions,
        can_access_admin_portal: profile.canAccessAdminPortal,
        is_active: profile.isActive,
        is_verified: profile.isVerified,
        first_name: profile.firstName,
        last_name: profile.lastName,
        phone_number: profile.phoneNumber,
        bio: profile.bio,
        avatar_url: profile.avatarUrl,
        preferences: profile.preferences,
        created_at: profile.createdAt,
        updated_at: profile.updatedAt,
      }),
    );
  },

  clear(userId?: string | null): void {
    const key = getProfileCacheKey(userId);
    if (key) {
      removeRaw(key);
      return;
    }
    const prefix = `${KEYS.profileCache}.`;
    for (const k of Array.from(memoryFallback.keys())) {
      if (k.startsWith(prefix)) memoryFallback.delete(k);
    }
    try {
      const toRemove: string[] = [];
      for (let i = 0; i < window.localStorage.length; i += 1) {
        const k = window.localStorage.key(i);
        if (k && k.startsWith(prefix)) toRemove.push(k);
      }
      for (const k of toRemove) {
        window.localStorage.removeItem(k);
      }
    } catch {
      // Ignore storage errors
    }
  },
};

export type ThemePreference = 'system' | 'light' | 'dark';

export const AppPrefsStorage = {
  getExplicitLanguage(): 'km' | 'en' | null {
    const val = readRaw(KEYS.explicitLanguage);
    return val === 'en' || val === 'km' ? val : null;
  },
  getRegionLanguage(): 'km' | 'en' | null {
    const val = readRaw(KEYS.regionLanguage);
    return val === 'en' || val === 'km' ? val : null;
  },
  setRegionLanguage(code: 'km' | 'en'): void {
    writeRaw(KEYS.regionLanguage, code);
  },
  getLanguage(): 'km' | 'en' {
    const explicit = this.getExplicitLanguage();
    if (explicit) return explicit;
    const regionCached = this.getRegionLanguage();
    if (regionCached) return regionCached;
    return detectBrowserRegionLanguage();
  },
  setLanguage(code: 'km' | 'en'): void {
    writeRaw(KEYS.explicitLanguage, code);
    writeRaw(KEYS.language, code);
  },
  clearExplicitLanguage(): void {
    removeRaw(KEYS.explicitLanguage);
  },
  getThemeMode(): ThemePreference {
    const val = readRaw(KEYS.themeMode);
    return val === 'light' || val === 'dark' || val === 'system' ? val : 'system';
  },
  setThemeMode(mode: ThemePreference): void {
    writeRaw(KEYS.themeMode, mode);
  },
  getChristmasTheme(): boolean {
    const val = readRaw(KEYS.christmasTheme);
    if (val === 'false' || val === '0') return false;
    return true;
  },
  setChristmasTheme(enabled: boolean): void {
    writeRaw(KEYS.christmasTheme, enabled ? 'true' : 'false');
  },
  getReaderFontSize(): ReaderFontSize {
    const val = readRaw(KEYS.readerFontSize);
    return val === 'sm' || val === 'md' || val === 'lg' ? val : 'md';
  },
  setReaderFontSize(size: ReaderFontSize): void {
    writeRaw(KEYS.readerFontSize, size);
  },
  getSidebarOpen(): boolean {
    const val = readRaw(KEYS.sidebarOpen);
    if (val === 'false' || val === '0') return false;
    return true;
  },
  setSidebarOpen(open: boolean): void {
    writeRaw(KEYS.sidebarOpen, open ? 'true' : 'false');
  },
};

export const SettingsStorage = {
  getAll(): Record<string, SettingItem> {
    const raw = readRaw(KEYS.settingsCache);
    if (!raw) return {};
    try {
      const parsed = JSON.parse(raw) as Record<string, unknown>;
      const result: Record<string, SettingItem> = {};
      for (const [slug, val] of Object.entries(parsed)) {
        const setting = parseSetting(val);
        if (setting.slug) result[slug] = setting;
      }
      return result;
    } catch {
      return {};
    }
  },

  putAll(settings: SettingItem[]): void {
    const current = this.getAll();
    for (const s of settings) {
      if (s.slug) current[s.slug] = s;
    }
    const serialized: Record<string, unknown> = {};
    for (const [slug, item] of Object.entries(current)) {
      serialized[slug] = {
        id: item.id,
        slug: item.slug,
        title: item.title,
        content_html: item.contentHtml,
        created_at: item.createdAt,
        updated_at: item.updatedAt,
      };
    }
    writeRaw(KEYS.settingsCache, JSON.stringify(serialized));
  },
};

const HOME_ARTICLES_TTL_MS = 2 * 60_000;
const HOME_ARTICLES_MAX_AGE_MS = 7 * 24 * 60 * 60_000;
const MORE_ARTICLES_TTL_MS = 2 * 60_000;
const MORE_ARTICLES_MAX_AGE_MS = 7 * 24 * 60 * 60_000;
const PARTNERS_TTL_MS = 10 * 60_000;
const PARTNERS_MAX_AGE_MS = 7 * 24 * 60 * 60_000;
const ANON_ADS_TTL_MS = 5 * 60_000;
const ANON_ADS_MAX_AGE_MS = 60 * 60_000;

export interface CachedMoreFeed {
  articles: ArticleData[];
  pagination?: ArticlesPagination;
}

function normalizeFeedScope(userId?: string | null, language?: 'en' | 'km'): string {
  const trimmed = typeof userId === 'string' ? userId.trim() : '';
  const base = trimmed.length > 0 ? `u_${trimmed}` : 'anon';
  return language ? `${base}.${language}` : base;
}

function isValidArticleArray(data: unknown): data is ArticleData[] {
  return (
    Array.isArray(data) &&
    data.length > 0 &&
    data.every((item) => Boolean(item) && typeof item === 'object')
  );
}

export const FeedCacheStorage = {
  getHomeArticles(
    userId?: string | null,
    language?: 'en' | 'km',
  ): ParsedCacheEntry<ArticleData[]> | null {
    const scope = normalizeFeedScope(userId, language);
    const scoped = parseCacheEnvelope<ArticleData[]>(
      readRaw(`${KEYS.homeArticlesCache}.${scope}`),
      {
        ttlMs: HOME_ARTICLES_TTL_MS,
        maxAgeMs: HOME_ARTICLES_MAX_AGE_MS,
        validate: isValidArticleArray,
      },
    );
    if (scoped) return scoped;

    // Fallback to anonymous cache for the same language scope (or legacy unscoped cache if no language given)
    const anonScope = normalizeFeedScope(null, language);
    const anonRaw = readRaw(`${KEYS.homeArticlesCache}.${anonScope}`);
    const legacyOrAnon =
      anonRaw !== null
        ? parseCacheEnvelope<ArticleData[]>(anonRaw, {
            ttlMs: HOME_ARTICLES_TTL_MS,
            maxAgeMs: HOME_ARTICLES_MAX_AGE_MS,
            validate: isValidArticleArray,
          })
        : !language
          ? parseCacheEnvelope<ArticleData[]>(readRaw(KEYS.homeArticlesCache), {
              ttlMs: HOME_ARTICLES_TTL_MS,
              maxAgeMs: HOME_ARTICLES_MAX_AGE_MS,
              validate: isValidArticleArray,
            })
          : null;

    if (!legacyOrAnon) return null;
    return scope === anonScope ? legacyOrAnon : { ...legacyOrAnon, isFresh: false };
  },

  saveHomeArticles(
    articles: ArticleData[],
    userId?: string | null,
    language?: 'en' | 'km',
  ): void {
    if (!Array.isArray(articles) || articles.length === 0) return;
    const scope = normalizeFeedScope(userId, language);
    const serialized = serializeCacheEnvelope(articles);
    writeRaw(`${KEYS.homeArticlesCache}.${scope}`, serialized);
    if (scope === 'anon') {
      removeRaw(KEYS.homeArticlesCache);
    }
  },

  getMoreArticles(
    userId?: string | null,
    language?: 'en' | 'km',
  ): ParsedCacheEntry<CachedMoreFeed> | null {
    const scope = normalizeFeedScope(userId, language);
    const anonScope = normalizeFeedScope(null, language);
    const validateMore = (data: unknown): data is CachedMoreFeed =>
      Boolean(data) &&
      typeof data === 'object' &&
      !Array.isArray(data) &&
      isValidArticleArray((data as CachedMoreFeed).articles);

    const scoped = parseCacheEnvelope<CachedMoreFeed>(
      readRaw(`${KEYS.moreArticlesCache}.${scope}`),
      {
        ttlMs: MORE_ARTICLES_TTL_MS,
        maxAgeMs: MORE_ARTICLES_MAX_AGE_MS,
        validate: validateMore,
      },
    );
    if (scoped) return scoped;

    if (scope !== anonScope) {
      const anonMore = parseCacheEnvelope<CachedMoreFeed>(
        readRaw(`${KEYS.moreArticlesCache}.${anonScope}`),
        {
          ttlMs: MORE_ARTICLES_TTL_MS,
          maxAgeMs: MORE_ARTICLES_MAX_AGE_MS,
          validate: validateMore,
        },
      );
      if (anonMore) {
        return { ...anonMore, isFresh: false };
      }
    }

    // Seed More page immediately from Home recommendations cache if More wasn't cached yet
    const homeEntry = this.getHomeArticles(userId, language);
    if (homeEntry && homeEntry.data.length > 0) {
      const seeded = homeEntry.data.slice(0, 10);
      return {
        data: {
          articles: seeded,
          pagination: {
            page: 1,
            limit: 10,
            hasNext: true,
          },
        },
        updatedAt: homeEntry.updatedAt,
        isFresh: false,
      };
    }

    return null;
  },

  saveMoreArticles(
    payload: CachedMoreFeed,
    userId?: string | null,
    language?: 'en' | 'km',
  ): void {
    if (!payload || !Array.isArray(payload.articles) || payload.articles.length === 0) {
      return;
    }
    const scope = normalizeFeedScope(userId, language);
    const trimmed: CachedMoreFeed = {
      articles: payload.articles.slice(0, 20),
      pagination: payload.pagination,
    };
    writeRaw(`${KEYS.moreArticlesCache}.${scope}`, serializeCacheEnvelope(trimmed));
  },

  getPartners(): ParsedCacheEntry<PartnerItem[]> | null {
    return parseCacheEnvelope<PartnerItem[]>(readRaw(KEYS.partnersCache), {
      ttlMs: PARTNERS_TTL_MS,
      maxAgeMs: PARTNERS_MAX_AGE_MS,
      validate: (data): data is PartnerItem[] =>
        Array.isArray(data) &&
        data.length > 0 &&
        data.every((item) => Boolean(item) && typeof item === 'object'),
    });
  },

  savePartners(partners: PartnerItem[]): void {
    if (!Array.isArray(partners) || partners.length === 0) return;
    writeRaw(KEYS.partnersCache, serializeCacheEnvelope(partners));
  },

  getAnonAdsConfig(): ParsedCacheEntry<PublicAdsConfig> | null {
    return parseCacheEnvelope<PublicAdsConfig>(readRaw(KEYS.anonAdsCache), {
      ttlMs: ANON_ADS_TTL_MS,
      maxAgeMs: ANON_ADS_MAX_AGE_MS,
      validate: (data): data is PublicAdsConfig =>
        Boolean(data) &&
        typeof data === 'object' &&
        !Array.isArray(data) &&
        typeof (data as PublicAdsConfig).adsEnabled === 'boolean' &&
        Array.isArray((data as PublicAdsConfig).slots),
    });
  },

  saveAnonAdsConfig(config: PublicAdsConfig): void {
    writeRaw(KEYS.anonAdsCache, serializeCacheEnvelope(config));
  },
};
