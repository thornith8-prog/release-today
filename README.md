# Release Today (React + Express + Vercel)

Responsive React web front end for the Release Today news search and discovery backend: latest news carousel, partner sources, multi-turn conversational news search, topic history, email/OTP authentication, Khmer/English localization, light/dark/system themes, dynamic legal/info pages, AI News Research Agent, and Telegram Mini App support.

## Setup

```bash
npm install
npm run dev
```

The development server runs on `http://0.0.0.0:3000` via Express + Vite middleware and proxies `/api/*` requests server-side to the Release Today API (`NEWS_API_URL`) to avoid browser CORS restrictions.

## Deploying to Vercel

This repository includes `vercel.json` and a Vercel Serverless Function at `api/proxy.ts` so both `/api/*` proxy routes and client-side SPA routes work automatically on Vercel:

- **Framework Preset**: Vite (auto-detected via `vercel.json`)
- **Build Command**: `npm run build`
- **Output Directory**: `dist`

### Vercel Environment Variables

Set these in **Vercel Project Settings -> Environment Variables** (either `VITE_*` or unprefixed names work — e.g. `NEWS_API_URL` configures both the serverless `/api/*` proxy and the built frontend):

- `NEWS_API_URL` (or `VITE_NEWS_API_URL`): Upstream backend API origin (defaults to `https://news-ai-d115c798.fastapicloud.dev`)
- `VITE_SHARE_BASE_URL` (or `SHARE_BASE_URL`): Optional share link base origin (defaults to `NEWS_API_URL`)
- `VITE_NEWS_API_TIMEOUT` (or `NEWS_API_TIMEOUT`): Request timeout in seconds (defaults to `30`)
- `VITE_NEWS_API_*` (or `NEWS_API_*`): Optional endpoint path overrides (`LATEST_PATH`, `PARTNERS_PATH`, `SEARCH_PATH`, `SEARCH_PARAM`, `REGISTER_PATH`, `VERIFY_EMAIL_PATH`, `RESEND_OTP_PATH`, `LOGIN_PATH`, `REFRESH_PATH`, `TOPICS_PATH`, `SETTINGS_PATH`)
- `VITE_CONTACT_*` (or `CONTACT_*`): Optional contact links (`EMAIL`, `TELEGRAM_URL`, `FACEBOOK_URL`, `LINKEDIN_URL`)

> After adding or changing environment variables in Vercel, trigger a **Redeploy** so the Vite client bundle picks up the updated build-time values alongside the serverless `/api/*` proxy.

## Scripts

- `npm run dev` — Start Express + Vite dev server on port 3000
- `npm run build` — Build production client bundle into `dist/`
- `npm start` — Run production Express server (`NODE_ENV=production node server.ts`)
- `npm run lint` — TypeScript check (`tsc --noEmit`)

## Structure

```text
vercel.json              Vercel build config, /api/* serverless rewrite, and SPA fallback
api/proxy.ts             Vercel Serverless Function proxying /api/* to NEWS_API_URL
server.ts                Local/Node Express server (port 3000), /api/* proxy, Vite dev / static dist serving
src/
  App.tsx                Router & Telegram hash parameter sanitizer
  context/AppContext.tsx Global app state (theme, language, auth, topics, home cache, settings sync, toasts)
  core/                  Environment config, localization (km/en), localStorage persistence, share helpers
  services/              HTTP API client (Bearer auth + token refresh) & repositories
  components/            Shell (TopBar, Sidebar, PromptSearchBar), cards, chat bubbles, modals
  pages/                 Home, More, Results/Topic Chat, Article Detail, Dynamic Settings, Agent, Telegram Support
public/
  fonts/                 KantumruyPro font family
  assets/                Icons and graphics
  favicons/              App favicons and manifest
```
