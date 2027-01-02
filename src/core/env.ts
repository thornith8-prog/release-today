import { normalizeBotPath, normalizeTelegramBotUrl } from '../utils/botStatusUtils';

const DEFAULT_API_URL = 'https://news-ai-d115c798.fastapicloud.dev';

function cleanEnv(val: string | undefined, fallback: string): string {
  return val && val.trim().length > 0 ? val.trim() : fallback;
}

function stripTrailingSlash(url: string): string {
  return url.replace(/\/+$/, '');
}

function shouldUseApiProxy(): boolean {
  const override = import.meta.env.VITE_USE_API_PROXY?.trim().toLowerCase();
  if (override === 'true' || override === '1') return true;
  if (override === 'false' || override === '0') return false;

  // Route web browser traffic through same-origin /api (Express in dev/preview,
  // Vercel Edge + api/proxy.ts in production) so CORS is avoided and Edge CDN caches public feeds.
  if (import.meta.env.DEV) return true;
  if (typeof window !== 'undefined' && /^https?:$/i.test(window.location.protocol)) {
    return true;
  }
  return false;
}

const parsedTimeoutSec = parseInt(cleanEnv(import.meta.env.VITE_NEWS_API_TIMEOUT, '30'), 10);
const safeTimeoutSec = Number.isFinite(parsedTimeoutSec) && parsedTimeoutSec > 0 ? parsedTimeoutSec : 30;

export const Env = {
  /** Direct upstream API origin (used for share links and optional direct mode). */
  apiUrl: stripTrailingSlash(cleanEnv(import.meta.env.VITE_NEWS_API_URL, DEFAULT_API_URL)),

  /** Same-origin /api proxy path used in dev, preview, and Vercel production. */
  proxyBase: '/api',

  get useProxy(): boolean {
    return shouldUseApiProxy();
  },

  /** Base URL used by apiClient: same-origin /api proxy on web, or direct upstream URL. */
  get requestBase(): string {
    return this.useProxy ? this.proxyBase : this.apiUrl;
  },

  get shareBaseUrl(): string {
    const configured = cleanEnv(import.meta.env.VITE_SHARE_BASE_URL, '');
    if (configured) {
      return stripTrailingSlash(configured);
    }
    if (typeof window !== 'undefined' && window.location?.origin) {
      return stripTrailingSlash(window.location.origin);
    }
    return this.apiUrl;
  },

  latestPath: cleanEnv(import.meta.env.VITE_NEWS_API_LATEST_PATH, '/recommendations/'),
  partnersPath: cleanEnv(import.meta.env.VITE_NEWS_API_PARTNERS_PATH, '/partners'),
  searchPath: cleanEnv(import.meta.env.VITE_NEWS_API_SEARCH_PATH, '/search/'),
  searchParam: cleanEnv(import.meta.env.VITE_NEWS_API_SEARCH_PARAM, 'q'),
  registerPath: cleanEnv(import.meta.env.VITE_NEWS_API_REGISTER_PATH, '/auth/register'),
  verifyEmailPath: cleanEnv(import.meta.env.VITE_NEWS_API_VERIFY_EMAIL_PATH, '/auth/verify-email'),
  resendOtpPath: cleanEnv(import.meta.env.VITE_NEWS_API_RESEND_OTP_PATH, '/auth/resend-otp'),
  loginPath: cleanEnv(import.meta.env.VITE_NEWS_API_LOGIN_PATH, '/auth/login'),
  refreshPath: cleanEnv(import.meta.env.VITE_NEWS_API_REFRESH_PATH, '/auth/refresh'),
  authMePath: cleanEnv(import.meta.env.VITE_NEWS_API_AUTH_ME_PATH, '/auth/me'),
  deleteAccountPath: cleanEnv(
    import.meta.env.VITE_NEWS_API_AUTH_ACCOUNT_PATH,
    '/auth/account',
  ),
  setNewPasswordPath: cleanEnv(
    import.meta.env.VITE_NEWS_API_SET_NEW_PASSWORD_PATH,
    '/auth/set-new-password',
  ),
  googleLoginPath: cleanEnv(
    import.meta.env.VITE_NEWS_API_GOOGLE_LOGIN_PATH,
    '/auth/google/login',
  ),
  linkedinLoginPath: cleanEnv(
    import.meta.env.VITE_NEWS_API_LINKEDIN_LOGIN_PATH,
    '/auth/linkedin/login',
  ),
  telegramLoginPath: cleanEnv(
    import.meta.env.VITE_NEWS_API_TELEGRAM_LOGIN_PATH,
    '/auth/telegram/login',
  ),
  telegramCallbackPath: cleanEnv(
    import.meta.env.VITE_NEWS_API_TELEGRAM_CALLBACK_PATH,
    '/auth/telegram/callback',
  ),
  telegramBotUsername: cleanEnv(
    import.meta.env.VITE_TELEGRAM_BOT_USERNAME,
    'releasetoday_bot',
  ),
  telegramBotId: cleanEnv(
    import.meta.env.VITE_TELEGRAM_BOT_ID,
    '9114263737',
  ),
  topicsPath: cleanEnv(import.meta.env.VITE_NEWS_API_TOPICS_PATH, '/search-topic/topics'),
  settingsPath: cleanEnv(import.meta.env.VITE_NEWS_API_SETTINGS_PATH, '/settings'),
  profilePath: cleanEnv(import.meta.env.VITE_NEWS_API_PROFILE_PATH, '/profile'),
  contactUsPath: cleanEnv(import.meta.env.VITE_NEWS_API_CONTACT_US_PATH, '/contact-us'),
  adsPath: cleanEnv(import.meta.env.VITE_NEWS_API_ADS_PATH, '/ads'),
  memoryPath: cleanEnv(import.meta.env.VITE_NEWS_API_MEMORY_PATH, '/memory'),
  articlesPath: cleanEnv(import.meta.env.VITE_NEWS_API_ARTICLES_PATH, '/articles'),
  userPromptsPath: cleanEnv(import.meta.env.VITE_NEWS_API_USER_PROMPTS_PATH, '/user-prompts'),
  goldPath: cleanEnv(import.meta.env.VITE_NEWS_API_GOLD_PATH, '/gold'),
  cryptoPath: cleanEnv(import.meta.env.VITE_NEWS_API_CRYPTO_PATH, '/crypto'),
  exchangeRatesPath: cleanEnv(
    import.meta.env.VITE_NEWS_API_EXCHANGE_RATES_PATH,
    '/exchange-rates',
  ),

  telegramBotUrl: normalizeTelegramBotUrl(import.meta.env.VITE_TELEGRAM_BOT_URL),
  botStatusPath: normalizeBotPath(import.meta.env.VITE_TELEGRAM_BOT_STATUS_PATH, 'status'),
  botJoinPath: normalizeBotPath(import.meta.env.VITE_TELEGRAM_BOT_JOIN_PATH, 'join'),
  botLeavePath: normalizeBotPath(import.meta.env.VITE_TELEGRAM_BOT_LEAVE_PATH, 'leave'),
  telegramUrl: cleanEnv(import.meta.env.VITE_CONTACT_TELEGRAM_URL, 'https://t.me/releasetodays'),
  facebookUrl: cleanEnv(import.meta.env.VITE_CONTACT_FACEBOOK_URL, 'https://web.facebook.com/releasetoday'),
  linkedinUrl: cleanEnv(import.meta.env.VITE_CONTACT_LINKEDIN_URL, 'https://www.linkedin.com/company/releasetoday'),
  gaMeasurementId: cleanEnv(import.meta.env.VITE_GA_MEASUREMENT_ID, 'G-TR6NPLTXQV'),

  timeoutMs: safeTimeoutSec * 1000,
};
