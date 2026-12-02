const DEFAULT_API_URL = 'https://news-ai-d115c798.fastapicloud.dev';

function cleanEnv(val: string | undefined, fallback: string): string {
  return val && val.trim().length > 0 ? val.trim() : fallback;
}

function stripTrailingSlash(url: string): string {
  return url.replace(/\/+$/, '');
}

const parsedTimeoutSec = parseInt(cleanEnv(import.meta.env.VITE_NEWS_API_TIMEOUT, '30'), 10);
const safeTimeoutSec = Number.isFinite(parsedTimeoutSec) && parsedTimeoutSec > 0 ? parsedTimeoutSec : 30;

export const Env = {
  /** Direct upstream API origin (used for share links). */
  apiUrl: stripTrailingSlash(cleanEnv(import.meta.env.VITE_NEWS_API_URL, DEFAULT_API_URL)),

  /** Browser requests go through our same-origin /api proxy (Express locally, Vercel Function in production). */
  proxyBase: '/api',

  get shareBaseUrl(): string {
    return stripTrailingSlash(cleanEnv(import.meta.env.VITE_SHARE_BASE_URL, this.apiUrl));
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
  topicsPath: cleanEnv(import.meta.env.VITE_NEWS_API_TOPICS_PATH, '/search-topic/topics'),
  settingsPath: cleanEnv(import.meta.env.VITE_NEWS_API_SETTINGS_PATH, '/settings'),

  contactEmail: cleanEnv(import.meta.env.VITE_CONTACT_EMAIL, 'support@newsai.app'),
  telegramUrl: cleanEnv(import.meta.env.VITE_CONTACT_TELEGRAM_URL, 'https://t.me/releasetodays'),
  facebookUrl: cleanEnv(import.meta.env.VITE_CONTACT_FACEBOOK_URL, 'https://t.me/releasetodays'),
  linkedinUrl: cleanEnv(import.meta.env.VITE_CONTACT_LINKEDIN_URL, 'https://t.me/releasetodays'),

  timeoutMs: safeTimeoutSec * 1000,
};
