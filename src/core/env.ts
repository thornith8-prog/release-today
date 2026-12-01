const DEFAULT_API_URL = 'https://news-ai-d115c798.fastapicloud.dev';

function envStr(key: string, fallback: string): string {
  const env = (import.meta as unknown as { env?: Record<string, string | undefined> }).env;
  const val = env?.[key];
  return val && val.trim().length > 0 ? val.trim() : fallback;
}

function stripTrailingSlash(url: string): string {
  return url.replace(/\/+$/, '');
}

export const Env = {
  /** Direct upstream API origin (used for share links). */
  apiUrl: stripTrailingSlash(envStr('VITE_NEWS_API_URL', DEFAULT_API_URL)),

  /** Browser requests go through our Express proxy on port 3000 to avoid CORS issues. */
  proxyBase: '/api',

  get shareBaseUrl(): string {
    return stripTrailingSlash(envStr('VITE_SHARE_BASE_URL', this.apiUrl));
  },

  latestPath: envStr('VITE_NEWS_API_LATEST_PATH', '/recommendations/'),
  partnersPath: envStr('VITE_NEWS_API_PARTNERS_PATH', '/partners'),
  searchPath: envStr('VITE_NEWS_API_SEARCH_PATH', '/search/'),
  searchParam: envStr('VITE_NEWS_API_SEARCH_PARAM', 'q'),
  registerPath: envStr('VITE_NEWS_API_REGISTER_PATH', '/auth/register'),
  verifyEmailPath: envStr('VITE_NEWS_API_VERIFY_EMAIL_PATH', '/auth/verify-email'),
  resendOtpPath: envStr('VITE_NEWS_API_RESEND_OTP_PATH', '/auth/resend-otp'),
  loginPath: envStr('VITE_NEWS_API_LOGIN_PATH', '/auth/login'),
  refreshPath: envStr('VITE_NEWS_API_REFRESH_PATH', '/auth/refresh'),
  topicsPath: envStr('VITE_NEWS_API_TOPICS_PATH', '/search-topic/topics'),
  settingsPath: envStr('VITE_NEWS_API_SETTINGS_PATH', '/settings'),

  contactEmail: envStr('VITE_CONTACT_EMAIL', 'support@newsai.app'),
  telegramUrl: envStr('VITE_CONTACT_TELEGRAM_URL', 'https://t.me/releasetodays'),
  facebookUrl: envStr('VITE_CONTACT_FACEBOOK_URL', 'https://t.me/releasetodays'),
  linkedinUrl: envStr('VITE_CONTACT_LINKEDIN_URL', 'https://t.me/releasetodays'),

  timeoutMs: (parseInt(envStr('VITE_NEWS_API_TIMEOUT', '30'), 10) || 30) * 1000,
};
