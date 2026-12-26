# Release Today — Flutter App

Complete Flutter port of the **Release Today** React web application, preserving all screens, API integrations, animations, offline recovery, SWR caching, region-aware language loading, and bilingual Khmer/English localization.

## Features Included
- **Region-Aware Language & Feeds**: Resolves visitor country via `/api/region` on startup (`KH` → Khmer `km` UI & Khmer recommendations; other regions → English `en` UI & English `/articles/` backfill) unless manually overridden by the user, with `DisplayAdSlot` automatically suppressed on Khmer or offline screens for AdSense policy compliance.
- **Home**: Breaking headlines carousel, Corporate Research by row, conversational AI search hero with starter prompts, and policy-gated display ad placements (`GET /ads`).
- **More News**: Infinite-scroll news feed seeded from cached home headlines with language-filtered streams, in-feed ad slots every 3 items, and fast cached image loading.
- **Conversational AI Search & Saved Topics**: Multi-turn chat results, streaming typewriter headlines/summaries, rotating AI search shimmer phrases, topic history pagination, retry per turn, and jump-to-latest button.
- **News Assistant Agent**: Authenticated **My Assistant** tab (default tab with animated AI icon, Telegram Bot `/v1/status`, `/v1/join`, `/v1/leave` gating with `userToken` header, and 4 time-of-day prompt editors via `/user-prompts`) alongside **News Search** (*Deep Briefing*, *Source Check*, *Trend Scan*, live step trace, suggested missions, and tracked topics), with bottom search bar disabled while Agent is open.
- **For Fun — Khmer Voice Studio**: Ephemeral Khmer text-to-speech generator supporting **Woman** (`Girl`) and **Man** (`Boy`) voices up to **40 seconds** (360 characters), 4 Khmer starter presets, pure Dart PCM WAV waveform decoding and interactive drag/tap scrubber, playback speed (`0.75×`–`1.5×`), local WAV file download, native audio file sharing (`share_plus`), social share links, and zero saved history.
- **Meeting Voice Notes**: Live microphone recording (`record`) and audio file upload (`WAV`, `MP3`, `M4A`, `WebM`, `OGG`, `FLAC` up to 25 MB) via `/api/meeting`, scaled 3D holographic particle-sphere + striated acoustic ribbon visualizer (`CustomPainter`), bottom-center controls (**Record** → **Pause / Stop** → **Upload Voice**), automatic bilingual microphone permission request dialog with platform-aware setup guide (`permission_handler`), and streaming transcript panel (**អត្ថបទកិច្ចប្រជុំ** / **Transcript**) that appears after text extraction with copy and `.txt` export.
- **Article Detail & Sharing**: Full article reader with share menu (Copy Link, Telegram, Facebook, LinkedIn, X) and direct publisher launch.
- **Editorial Pages**: Dynamic cache-first HTML pages (*About Us*, *What We Do*, *Terms & Conditions*, *Privacy Policy*) synced from `/settings`.
- **Authentication & Forced Password Gate**: Email sign in, sign up, 6-digit OTP verification with resend cooldown, automatic token refresh, `401 TOKEN_EXPIRED` recovery, and non-dismissible `403 PASSWORD_CHANGE_REQUIRED` / `must_change_password` password change flow (`GET /auth/me`, `POST /auth/set-new-password`).
- **User Profile & Ad Preferences**: Edit profile fields (`GET`/`PUT`/`POST /profile`) and toggle display ads (`PUT /ads/preference`).
- **Contact Us**: Live submission to `POST /contact-us` with full validation and social links.
- **Bilingual SEO & AI SEO (Flutter Web)**: Includes `web/index.html` (bilingual `km` + `en` OpenGraph, Twitter Card, `hreflang`, Schema.org `Organization`/`WebSite`/`WebApplication`/`FAQPage` JSON-LD), `web/robots.txt`, `web/llms.txt`, and `web/llms-full.txt`.
- **Mobile, Foldable, Tablet, Desktop, Android XR & iPad Parity**: Unified adaptive layout across Android Phones, Android Foldables (cover screen `< 380dp`, unfolded `1:1`/`4:3` & Book mode via `DisplayFeature` vertical hinge detection, Flex/Tabletop mode via horizontal hinge detection), Android Tablets, Android Desktop/ChromeOS, Android XR Home Space panels, iPhone, iPad / future foldable iOS (all 4 orientations + Split View/Slide Over/Stage Manager via `UIRequiresFullScreen = false` and `TARGETED_DEVICE_FAMILY = "1,2"`), and Web — collapsible persistent sidebar (`>= 960px`), persistent `68px` navigation rail (`600–959px` or vertical hinge) with expandable overlay drawer, hinge-safe dual-pane layouts (`FoldableTwoPane` on Home, More News Master–Detail reader, Meeting AI, and Khmer Voice Studio), hinge-safe modal overlays & toasts (`FoldableSafeOverlay`), `resizeableActivity="true"` + `android.allow_multiple_resumed_activities="true"` + `PROPERTY_XR_ACTIVITY_START_MODE = XR_ACTIVITY_START_MODE_HOME_SPACE_MANAGED`, optional Play Store `<uses-feature>` flags (`touchscreen`, `faketouch`, `microphone`, `camera`, `telephony`, `android.software.xr.api.spatial`), mouse/trackpad/stylus drag scrolling, and desktop keyboard shortcuts (`Esc`, `Ctrl/⌘ + B`, `Alt + ←` / `⌘ + [`). *(For standalone macOS/Windows/Linux desktop runners, run `flutter create --platforms=macos,windows,linux .` inside `flutter_port/`.)*
- **Animations & Performance**: Sidebar click ripple + press scale + active indicator pop, smooth page-open fade/slide/scale transitions, animated drawer & collapsible desktop sidebar, SWR local feed caching, HTTP Keep-Alive + concurrent `GET` deduplication, automatic offline detection & data recovery, and optimized cached image decoding.

## Getting Started

```bash
cd flutter_port
flutter pub get

# Mobile (Android / iOS)
flutter run -d android
flutter run -d ios

# Desktop (macOS / Windows / Linux)
flutter run -d macos
flutter run -d windows
flutter run -d linux

# Web
flutter run -d chrome
```

### Optional Environment Overrides (`--dart-define`)

```bash
flutter run \
  --dart-define=NEWS_API_URL=https://news-ai-d115c798.fastapicloud.dev \
  --dart-define=SHARE_BASE_URL=https://www.releasetoday.online \
  --dart-define=KHMER_TTS_URL=https://www.releasetoday.online/api/khmer-tts \
  --dart-define=MEETING_API_URL=https://www.releasetoday.online/api/meeting \
  --dart-define=TELEGRAM_BOT_API_URL=https://bot.releasetoday.online \
  --dart-define=GA_MEASUREMENT_ID=G-TR6NPLTXQV
```

### Native Microphone Permissions (Meeting Feature)
- **Android** (`android/app/src/main/AndroidManifest.xml`): add `<uses-permission android:name="android.permission.RECORD_AUDIO" />`.
- **iOS / macOS** (`ios/Runner/Info.plist`): add `NSMicrophoneUsageDescription` explaining live meeting voice recording.

### Google Analytics 4 (Android & iOS)
The app uses `firebase_core` and `firebase_analytics` (`lib/core/analytics.dart`) matching Web GA4 (`G-TR6NPLTXQV`) events (`screen_view`, `search`, `share`, `article_open`). Startup is crash-safe if native config files are not yet added.

1. Link your Firebase project to your Google Analytics 4 property (`G-TR6NPLTXQV`) in **Firebase Console → Project Settings → Integrations → Google Analytics**.
2. **Android**: Register your Android package name, download `google-services.json` into `android/app/google-services.json`, and apply the Google Services Gradle plugin (`com.google.gms.google-services`) in `android/settings.gradle` / `android/app/build.gradle`.
3. **iOS**: Register your iOS bundle ID, download `GoogleService-Info.plist` into `ios/Runner/GoogleService-Info.plist`, and add it to the Xcode `Runner` target.
4. *(Optional)* Run `flutterfire configure` if you prefer generated `firebase_options.dart`.
5. **Verify live events** in **Firebase Console → Analytics → DebugView** (Android: `adb shell setprop debug.firebase.analytics.app <your.package.name>`; iOS: add Xcode launch argument `-FIRDebugEnabled`).

### Animated Splash Screen (Web, Android & iOS)
`lib/widgets/splash_screen.dart` plays a 5-layer assembly animation built directly from the exact segmented logo PNGs in `assets/images/splash/` (hollow `R`, play triangle, left spine/flare, top-right orbital arc, and bottom-right orbital arc) plus a specular sheen and `RELEASE TODAY` wordmark. It runs across Android, iOS, macOS, Windows, Linux, and Web, adapts cleanly to light/dark themes, respects reduced-motion accessibility, and dismisses on tap.

To make the OS cold-start frame seamlessly match the animated Flutter splash on **Android & iOS**, optionally add `flutter_native_splash` pointing to the bundled `assets/images/splash_logo.png`:
```yaml
flutter_native_splash:
  color: "#FCFBF8"
  color_dark: "#060A12"
  image: assets/images/splash_logo.png
  android_12:
    color: "#FCFBF8"
    color_dark: "#060A12"
    image: assets/images/splash_logo.png
```

### Mobile OAuth Setup (Google, LinkedIn & Telegram on Android & iOS)
Mobile OAuth uses `flutter_web_auth_2` (`ASWebAuthenticationSession` on iOS and **Chrome Custom Tabs** on Android) — avoiding Google's `disallowed_useragent` WebView block, automatically closing the browser sheet after sign-in, and returning the callback URL directly to the app via the `releasetoday://` URL scheme (`app_links` remains as a cold-start fallback).

Add the callback handler to your native runners:
- **Android** (`android/app/src/main/AndroidManifest.xml`, inside `<application>`, **instead of** putting `releasetoday` on `.MainActivity` so Android does not show an app chooser):
```xml
<activity
    android:name="com.linusu.flutter_web_auth_2.CallbackActivity"
    android:exported="true"
    android:taskAffinity="">
  <intent-filter android:label="flutter_web_auth_2">
    <action android:name="android.intent.action.VIEW" />
    <category android:name="android.intent.category.DEFAULT" />
    <category android:name="android.intent.category.BROWSABLE" />
    <data android:scheme="releasetoday" />
  </intent-filter>
</activity>
```
- **iOS** (`ios/Runner/Info.plist`, inside the root `<dict>`):
```xml
<key>CFBundleURLTypes</key>
<array>
  <dict>
    <key>CFBundleTypeRole</key>
    <string>Editor</string>
    <key>CFBundleURLName</key>
    <string>online.releasetoday.auth</string>
    <key>CFBundleURLSchemes</key>
    <array>
      <string>releasetoday</string>
    </array>
  </dict>
</array>
```
After updating `AndroidManifest.xml` / `Info.plist`, run a full rebuild (hot reload does not register native plugins or URL schemes):
```bash
flutter clean && flutter pub get && flutter run
```
*(Also deploy the latest Web build so `www.releasetoday.online/auth/callback` serves the instant mobile handoff endpoint `/api/auth-handoff` and Telegram `/auth/telegram/callback` promotes `tgAuthResult` into query params.)*


