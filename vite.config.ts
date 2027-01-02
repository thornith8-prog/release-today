import { defineConfig, loadEnv } from 'vite';
import react from '@vitejs/plugin-react';
import tailwindcss from '@tailwindcss/vite';

/**
 * Explicit allowlist of non-secret public configuration keys that may be
 * supplied either with the `VITE_` prefix or unprefixed (e.g. on Vercel or in `.env`).
 */
const PUBLIC_ENV_KEYS = [
  'NEWS_API_URL',
  'SHARE_BASE_URL',
  'NEWS_API_LATEST_PATH',
  'NEWS_API_PARTNERS_PATH',
  'NEWS_API_SEARCH_PATH',
  'NEWS_API_SEARCH_PARAM',
  'NEWS_API_REGISTER_PATH',
  'NEWS_API_VERIFY_EMAIL_PATH',
  'NEWS_API_RESEND_OTP_PATH',
  'NEWS_API_LOGIN_PATH',
  'NEWS_API_REFRESH_PATH',
  'NEWS_API_AUTH_ME_PATH',
  'NEWS_API_AUTH_ACCOUNT_PATH',
  'NEWS_API_SET_NEW_PASSWORD_PATH',
  'NEWS_API_TOPICS_PATH',
  'NEWS_API_SETTINGS_PATH',
  'NEWS_API_PROFILE_PATH',
  'NEWS_API_CONTACT_US_PATH',
  'NEWS_API_ADS_PATH',
  'NEWS_API_MEMORY_PATH',
  'NEWS_API_ARTICLES_PATH',
  'NEWS_API_USER_PROMPTS_PATH',
  'NEWS_API_GOLD_PATH',
  'NEWS_API_CRYPTO_PATH',
  'NEWS_API_EXCHANGE_RATES_PATH',
  'NEWS_API_GOOGLE_LOGIN_PATH',
  'NEWS_API_TELEGRAM_LOGIN_PATH',
  'NEWS_API_TELEGRAM_CALLBACK_PATH',
  'TELEGRAM_BOT_USERNAME',
  'TELEGRAM_BOT_ID',
  'TELEGRAM_BOT_URL',
  'TELEGRAM_BOT_STATUS_PATH',
  'TELEGRAM_BOT_JOIN_PATH',
  'TELEGRAM_BOT_LEAVE_PATH',
  'NEWS_API_TIMEOUT',
  'USE_API_PROXY',
  'CONTACT_TELEGRAM_URL',
  'CONTACT_FACEBOOK_URL',
  'CONTACT_LINKEDIN_URL',
  'GA_MEASUREMENT_ID',
] as const;

export default defineConfig(({ mode }) => {
  const fileEnv = loadEnv(mode, process.cwd(), '');

  const resolvePublicEnv = (key: string): string => {
    const viteKey = `VITE_${key}`;
    return (
      process.env[viteKey]?.trim() ||
      fileEnv[viteKey]?.trim() ||
      process.env[key]?.trim() ||
      fileEnv[key]?.trim() ||
      ''
    );
  };

  const define: Record<string, string> = {};
  for (const key of PUBLIC_ENV_KEYS) {
    define[`import.meta.env.VITE_${key}`] = JSON.stringify(resolvePublicEnv(key));
  }

  return {
    plugins: [react(), tailwindcss()],
    define,
    server: {
      host: '0.0.0.0',
      port: 3000,
      hmr: false,
      ws: false,
    },
    build: {
      target: 'es2022',
      outDir: 'dist',
      rollupOptions: {
        output: {
          manualChunks(id) {
            if (!id.includes('node_modules')) return undefined;
            if (id.includes('dompurify')) return 'vendor-sanitize';
            if (id.includes('lucide-react')) return 'vendor-icons';
            if (
              id.includes('/react/') ||
              id.includes('/react-dom/') ||
              id.includes('/react-router') ||
              id.includes('/scheduler/')
            ) {
              return 'vendor-react';
            }
            return undefined;
          },
        },
      },
    },
  };
});
