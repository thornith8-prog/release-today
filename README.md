# Release Today (React + Express)

Responsive React web front end for the Release Today news search and discovery backend: latest news carousel, partner sources, multi-turn conversational news search, topic history, email/OTP authentication, Khmer/English localization, light/dark/system themes, dynamic legal/info pages, and Telegram Mini App support.

## Setup

```bash
npm install
npm run dev
```

The development server runs on `http://0.0.0.0:3000` via Express + Vite middleware and proxies `/api/*` requests server-side to the Release Today API (`NEWS_API_URL`) to avoid browser CORS restrictions.

## Scripts

- `npm run dev` — Start Express + Vite dev server on port 3000
- `npm run build` — Build production client bundle into `dist/`
- `npm start` — Run production Express server (`NODE_ENV=production node server.ts`)
- `npm run lint` — TypeScript check (`tsc --noEmit`)

## Configuration

Copy `.env.example` to `.env` if overriding defaults:

- `NEWS_API_URL`: Upstream backend URL for the `/api/*` Express proxy (defaults to `https://news-ai-d115c798.fastapicloud.dev`)
- `VITE_NEWS_API_URL` / `VITE_SHARE_BASE_URL`: Optional client-side share link base origin
- `VITE_NEWS_API_*`, `VITE_CONTACT_*`: Optional endpoint path and contact overrides

## Structure

```text
server.ts                Express server (port 3000), /api/* proxy, Vite dev / static dist serving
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
