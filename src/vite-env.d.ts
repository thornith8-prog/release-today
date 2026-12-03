/// <reference types="vite/client" />

interface ImportMetaEnv {
  readonly VITE_NEWS_API_URL?: string;
  readonly VITE_SHARE_BASE_URL?: string;
  readonly VITE_NEWS_API_LATEST_PATH?: string;
  readonly VITE_NEWS_API_PARTNERS_PATH?: string;
  readonly VITE_NEWS_API_SEARCH_PATH?: string;
  readonly VITE_NEWS_API_SEARCH_PARAM?: string;
  readonly VITE_NEWS_API_REGISTER_PATH?: string;
  readonly VITE_NEWS_API_VERIFY_EMAIL_PATH?: string;
  readonly VITE_NEWS_API_RESEND_OTP_PATH?: string;
  readonly VITE_NEWS_API_LOGIN_PATH?: string;
  readonly VITE_NEWS_API_REFRESH_PATH?: string;
  readonly VITE_NEWS_API_TOPICS_PATH?: string;
  readonly VITE_NEWS_API_SETTINGS_PATH?: string;
  readonly VITE_NEWS_API_PROFILE_PATH?: string;
  readonly VITE_NEWS_API_TIMEOUT?: string;
  readonly VITE_USE_API_PROXY?: string;
  readonly VITE_CONTACT_EMAIL?: string;
  readonly VITE_CONTACT_TELEGRAM_URL?: string;
  readonly VITE_CONTACT_FACEBOOK_URL?: string;
  readonly VITE_CONTACT_LINKEDIN_URL?: string;
  readonly VITE_GA_MEASUREMENT_ID?: string;
}

interface ImportMeta {
  readonly env: ImportMetaEnv;
}
