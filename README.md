# Release Today

Bilingual (**Khmer** & **English**) AI-powered news discovery, conversational news search, multi-source verification, and voice productivity platform built with **React + Vite + Express + Vercel Serverless** and an accompanying **Flutter** client (`flutter_port/`).

Canonical production URL: **https://www.releasetoday.online/**

---

## Core Capabilities

- **Region-Aware Content & Language Loading (`/api/region`)**:
  - Automatically detects visitor country from CDN edge geo headers (`x-vercel-ip-country`, `cf-ipcountry`, `cloudfront-viewer-country`, `x-country-code`, with client timezone/locale fallback):
    - **Cambodia (`KH`)**: Defaults to **Khmer (`km`)** interface and Khmer news recommendations.
    - **Rest of World / Crawlers**: Defaults to **English (`en`)** interface and English-language news feeds (`/recommendations/` + `/articles/` backfill).
  - Manual language toggles (`EN` / `KM`) in the top bar or Settings persist an explicit user override in local storage.
- **Latest News & Infinite Feed (`/`, `/more`)**: Cache-first stale-while-revalidate (SWR) loading, verified media partner cards, editorial coverage desks, and filtered language feeds.
- **Conversational AI News Search & Topic Tracking (`/search`, `/topics/:topicId/entries`)**: Multi-turn search with typewriter streaming, source attribution, retry controls, and persistent topic notebooks for signed-in users.
- **News Assistant Agent (`/agent`)**: Multi-step research modes (*Deep Briefing*, *Source Check*, *Trend Scan*) plus **My Assistant** scheduled time-of-day prompts (`/user-prompts`) and Telegram Bot integration (`bot.releasetoday.online`).
- **Article Reader & Canonical Sharing (`/article/:id`, `/s/:id`)**: Fetches complete article details (`GET /articles/:id`) including `body_text`, renders structured reading view, and serves dynamic OpenGraph/Twitter meta HTML via `/api/share`.
- **For Fun — Khmer Voice Studio (`/for-fun`)**: Ephemeral Khmer text-to-speech (`POST /api/khmer-tts`) with Woman & Man voices, up to 40s (360 characters), Web Audio waveform player, playback speed controls, WAV export, and zero history saved.
- **Meeting Voice Notes (`/meeting`)**: Live microphone recording and audio file upload (`WAV`, `MP3`, `M4A`, `WebM`, `OGG`, `FLAC` up to 25 MB) via `/api/meeting`, acoustic visualization, transcription export, and AI summary (`/api/meeting-summary`).
- **Personalization & Memory (`/memory`)**: Explicit interests, blocked topics, cross-session memory toggles, learned profile signal weights, and one-click profile reset (`/memory`).
- **AdSense Policy Gating & Compliance**: Serves `ads.txt` and strictly limits Google AdSense script injection and `<ins>` rendering to eligible publisher routes (`/`, `/more`, `/article/:id`) when online, in English (`en`), and backed by rich English editorial content (`src/utils/adPolicyUtils.ts`).
- **SEO, Crawlers & Markdown for Agents**: Dynamic JSON-LD (`SeoManager.tsx`), `/sitemap.xml` (`api/sitemap.ts`), `Accept: text/markdown` content negotiation (`api/markdown.ts`), `public/robots.txt`, `public/llms.txt`, and `public/llms-full.txt`.

---

## Quick Start (Web)

### Prerequisites

- **Node.js 20+** and **npm**

### Install & Run Development Server

```bash
npm install
cp .env.example .env   # optional: configure custom API/HF tokens
npm run dev
```

The development server listens on **`http://0.0.0.0:3000`** using Express (`server.ts`) with Vite middleware mounted in dev mode and `/api/*` routed server-side to avoid CORS issues.

### Available Scripts

| Command | Description |
| --- | --- |
| `npm run dev` | Starts `tsx server.ts` (Express + Vite dev middleware on port 3000) |
| `npm run build` | Builds the production Vite SPA bundle into `dist/` |
| `npm start` | Starts production Express server (`NODE_ENV=production node server.ts`) |
| `npm run lint` | Runs TypeScript type checking (`tsc --noEmit`) |
| `npx tsx --test src/utils/*.test.ts src/utils/__tests__/*.test.ts` | Runs all unit test suites (`node:test`) |

---

## Environment Variables

Configure via `.env` locally or **Vercel Project Settings → Environment Variables** (see `.env.example` for the full list):

| Variable | Purpose | Default |
| --- | --- | --- |
| `NEWS_API_URL` / `VITE_NEWS_API_URL` | Upstream FastAPI backend origin | `https://news-ai-d115c798.fastapicloud.dev` |
| `VITE_SHARE_BASE_URL` | Canonical origin used for share links & SEO | `window.location.origin` / `NEWS_API_URL` |
| `VITE_NEWS_API_TIMEOUT` / `NEWS_API_TIMEOUT` | Upstream HTTP timeout in seconds (`5–55`) | `30` |
| `VITE_USE_API_PROXY` | Force same-origin `/api` proxy (`true`/`false`) | Auto-enabled on web HTTP(S) |
| `VITE_TELEGRAM_BOT_URL` | Telegram Bot API origin | `https://bot.releasetoday.online` |
| `VITE_GA_MEASUREMENT_ID` | Google Analytics 4 measurement ID | `G-TR6NPLTXQV` |
| `HF_TOKEN` | **Server-only** Hugging Face token for `/api/khmer-tts`, `/api/meeting`, `/api/meeting-summary` (never prefix with `VITE_`) | — |
| `VITE_NEWS_API_*` | Optional endpoint path overrides (`LATEST_PATH`, `PARTNERS_PATH`, `SEARCH_PATH`, `ARTICLES_PATH`, `SETTINGS_PATH`, `ADS_PATH`, `MEMORY_PATH`, etc.) | Built-in defaults in `src/core/env.ts` |

> After modifying `VITE_*` variables on Vercel, trigger a **Redeploy** so Vite embeds the updated build-time values.

---

## Deploying to Vercel

`vercel.json` is preconfigured for Vite + Serverless Functions + Edge caching:

1. **Build command**: `npm run build && mv dist/index.html dist/_app.html` (ensures root `/` can negotiate `Accept: text/markdown` to `/api/markdown` while browsers fall back to `/_app.html`).
2. **Serverless API routes** (`api/*.ts`):
   - `api/proxy.ts` — Allowlisted upstream proxy with CDN `Cache-Control` for public GET endpoints
   - `api/region.ts` — Geo-IP region resolver (`KH -> km`, else `en`) with `private, no-store`
   - `api/share.ts` — Dynamic OpenGraph/Twitter HTML for `/s/:id`
   - `api/sitemap.ts` — Dynamic XML sitemap (`/sitemap.xml`)
   - `api/markdown.ts` — Markdown response for AI crawlers (`/api/markdown` and `Accept: text/markdown`)
   - `api/image.ts` — Proxied article image optimizer
   - `api/khmer-tts.ts`, `api/meeting.ts`, `api/meeting-summary.ts` — Hugging Face audio & summary proxies
   - `api/bot.ts` — Telegram Bot status/join/leave proxy

---

## Project Structure

```text
api/                     Vercel serverless endpoints (also mounted by server.ts)
  bot.ts                 Telegram bot /status, /join, /leave proxy
  image.ts               Image proxy with cache headers
  khmer-tts.ts           Khmer TTS synthesis proxy (Woman/Man voices)
  markdown.ts            Markdown for Agents endpoint & content negotiation
  meeting.ts             Meeting audio upload & transcription proxy
  meeting-summary.ts     Meeting transcript summarization proxy
  proxy.ts               Allowlisted upstream API proxy & public GET Edge caching
  region.ts              Geo-IP country -> default language resolver (KH->km, else en)
  share.ts               OpenGraph crawler share page (/s/:id)
  sitemap.ts             Dynamic XML sitemap generator (/sitemap.xml)
docs/
  ARCHITECTURE.md        Detailed technical architecture, caching, AdSense & region docs
flutter_port/            Cross-platform Flutter port (iOS, Android, Desktop, Web)
  README.md              Flutter setup, features, permissions & --dart-define guide
public/
  ads.txt                Authorized Google AdSense seller declaration
  llms.txt               Concise AI crawler overview
  llms-full.txt          Extended bilingual AI documentation
  robots.txt             Crawler allow/disallow rules + sitemap pointer
  assets/, favicons/, fonts/
server.ts                Express server (port 3000), SWR memory cache, gzip, Vite dev / prod dist
src/
  App.tsx                React Router routes, lazy splitting, Telegram hash sanitizer
  components/            AppShell, TopBar, Sidebar, PromptSearchBar, DisplayAdSlot, SeoManager, modals
  context/AppContext.tsx Global state (region language, feeds, auth, topics, ads, online recovery)
  core/                  Env config, analytics, km/en translations, scoped localStorage cache
  pages/                 12 routed pages (Home, More, Results, ArticleDetail, Agent, ForFun, Meeting, Memory, Setting, SettingsPages, TelegramSupport, NotFound)
  services/              apiClient (token refresh, deduplication) & domain repositories
  types/models.ts        TypeScript interfaces & defensive JSON parsers
  utils/                 Pure domain utilities + *.test.ts unit test suites
vercel.json              Vercel build, headers, serverless config & rewrite rules
```

---

## Further Reading

- **[Technical Architecture Guide (`docs/ARCHITECTURE.md`)](docs/ARCHITECTURE.md)** — Deep dive into proxy caching, region language resolution, AdSense policy engine, auth flows, SEO/Markdown negotiation, and testing.
- **[Flutter Port Guide (`flutter_port/README.md`)](flutter_port/README.md)** — Mobile, desktop, and web setup for the Flutter codebase.
