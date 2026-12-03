import type {
  ArticleData,
  AuthUserSummary,
  PartnerItem,
  PublicAdsConfig,
  SettingItem,
} from '../types/models';
import { parseAuthUserSummary, parseSetting } from '../types/models';
import {
  type ParsedCacheEntry,
  parseCacheEnvelope,
  serializeCacheEnvelope,
} from '../utils/cacheUtils';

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
  language: 'app.language_code',
  themeMode: 'app.theme_mode',
  settingsCache: 'settings.cache.v1',
  homeArticlesCache: 'feed.home_articles.v1',
  partnersCache: 'feed.partners.v1',
  anonAdsCache: 'feed.anon_ads.v1',
};

export const AuthStorage = {
  saveToken(params: {
    accessToken: string;
    refreshToken?: string | null;
    tokenType?: string;
    expiresInSeconds?: number;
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
    if (params.expiresInSeconds && params.expiresInSeconds > 0) {
      const expiresAt = new Date(Date.now() + params.expiresInSeconds * 1000).toISOString();
      writeRaw(KEYS.expiresAt, expiresAt);
    }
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
  },
};

export type ThemePreference = 'system' | 'light' | 'dark';

export const AppPrefsStorage = {
  getLanguage(): 'km' | 'en' {
    const val = readRaw(KEYS.language);
    return val === 'en' || val === 'km' ? val : 'km';
  },
  setLanguage(code: 'km' | 'en'): void {
    writeRaw(KEYS.language, code);
  },
  getThemeMode(): ThemePreference {
    const val = readRaw(KEYS.themeMode);
    return val === 'light' || val === 'dark' || val === 'system' ? val : 'system';
  },
  setThemeMode(mode: ThemePreference): void {
    writeRaw(KEYS.themeMode, mode);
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

const HOME_ARTICLES_TTL_MS = 3 * 60_000;
const HOME_ARTICLES_MAX_AGE_MS = 30 * 60_000;
const PARTNERS_TTL_MS = 10 * 60_000;
const PARTNERS_MAX_AGE_MS = 24 * 60 * 60_000;
const ANON_ADS_TTL_MS = 5 * 60_000;
const ANON_ADS_MAX_AGE_MS = 60 * 60_000;

export const FeedCacheStorage = {
  getHomeArticles(): ParsedCacheEntry<ArticleData[]> | null {
    return parseCacheEnvelope<ArticleData[]>(readRaw(KEYS.homeArticlesCache), {
      ttlMs: HOME_ARTICLES_TTL_MS,
      maxAgeMs: HOME_ARTICLES_MAX_AGE_MS,
      validate: (data): data is ArticleData[] =>
        Array.isArray(data) &&
        data.length > 0 &&
        data.every((item) => Boolean(item) && typeof item === 'object'),
    });
  },

  saveHomeArticles(articles: ArticleData[]): void {
    if (!Array.isArray(articles) || articles.length === 0) return;
    writeRaw(KEYS.homeArticlesCache, serializeCacheEnvelope(articles));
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
