# Release Today — Flutter App

Complete Flutter port of the **Release Today** React web application, preserving all screens, API integrations, animations, offline recovery, SWR caching, and bilingual Khmer/English localization.

## Features Included
- **Home**: Breaking headlines carousel, Truth by Partner row, conversational AI search hero with starter prompts, and display ad placements (`GET /ads`).
- **More News**: Infinite-scroll news feed seeded from cached home headlines with in-feed ad slots every 3 items and fast cached image loading.
- **Conversational AI Search & Saved Topics**: Multi-turn chat results, streaming typewriter headlines/summaries, rotating AI search shimmer phrases, topic history pagination, retry per turn, and jump-to-latest button.
- **News Research Agent**: Three research modes (*Deep Briefing*, *Source Check*, *Trend Scan*), live step execution trace, suggested missions, tracked topics, and synthesized publisher briefings.
- **Article Detail & Sharing**: Full article reader with share menu (Copy Link, Telegram, Facebook, LinkedIn, X) and direct publisher launch.
- **Editorial Pages**: Dynamic cache-first HTML pages (*About Us*, *What We Do*, *Terms & Conditions*, *Privacy Policy*) synced from `/settings`.
- **Authentication & Forced Password Gate**: Email sign in, sign up, 6-digit OTP verification with resend cooldown, automatic token refresh, `401 TOKEN_EXPIRED` recovery, and non-dismissible `403 PASSWORD_CHANGE_REQUIRED` / `must_change_password` password change flow (`GET /auth/me`, `POST /auth/set-new-password`).
- **User Profile & Ad Preferences**: Edit profile fields (`GET`/`PUT`/`POST /profile`) and toggle display ads (`PUT /ads/preference`).
- **Contact Us**: Live submission to `POST /contact-us` with full validation and social links.
- **Animations & Performance**: Sidebar click ripple + press scale + active indicator pop, smooth page-open fade/slide/scale transitions, animated drawer & collapsible desktop sidebar, SWR local feed caching, HTTP Keep-Alive + concurrent `GET` deduplication, automatic offline detection & data recovery, and optimized cached image decoding.

## Getting Started

```bash
cd flutter_port
flutter pub get
flutter run
```

### Optional Environment Overrides (`--dart-define`)

```bash
flutter run \
  --dart-define=NEWS_API_URL=https://news-ai-d115c798.fastapicloud.dev \
  --dart-define=SHARE_BASE_URL=https://www.releasetoday.online
```
