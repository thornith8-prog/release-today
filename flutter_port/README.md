# Release Today — Complete Flutter Multi-Platform Port Pack

This folder contains the **full, 1-to-1 Dart port** of every visual style, layout, component, screen, logo asset, monochrome theme, bilingual translation, AI Agent workspace, and post-login fix implemented in the React app—ready to drop into your original Flutter repository (`thornith8-prog/release-today`) to build for **Android, iOS, macOS, Windows, Linux, and Web**.

> **Note:** `pubspec.yaml` is intentionally not placed inside this workspace so it does not interfere with the React web preview here. Copy the snippet in Step B below into your local Flutter repo's `pubspec.yaml`.

---

## 1. Complete File Tree in `flutter_port/`

```text
flutter_port/
  assets/icons/
    brand_logo.png                        # 1024x1024 transparent emblem for BrandLogo widget
    app_icon_1024.png                     # 1024x1024 white square launcher icon (iOS/Android/Desktop)
    app_icon_adaptive_fg.png              # 1024x1024 Android adaptive foreground with safe-zone margin
  web/
    favicon.png, favicon-16x16.png
    favicons/                             # favicon.ico, 16/32px, apple-touch-icon, android-chrome, site.webmanifest
    icons/                                # Icon-192.png, Icon-512.png, maskable icons
  lib/
    core/
      theme.dart                          # Monochrome obsidian & white Light/Dark AppTheme + AppPalette
      translations.dart                   # Complete EN + KM AppTranslations
    services/
      api_client.dart                     # Bearer + X-User-Id, token refresh, sessionExpiredHandler, error detail parsing
    controllers/
      app_controller.dart                 # Boot token check, session expiry sync, OTP signedIn handling, logout redirect
      topics_controller.dart              # Race-guarded loadTopics, deduplicated pagination, deleteTopic
      results_controller.dart             # Fixed /search?q=...&topicId=... vs /topics/:id/entries, auto-reload on login
    widgets/
      brand_logo.dart                     # Auto light/dark inverting BrandLogo widget
      pill_button.dart                    # Monochrome filled/outlined PillButton
      theme_menu.dart                     # Light / Dark / System ThemeMenuTile
      news_card.dart                      # Responsive carousel NewsCard with monochrome source badge
      result_tile.dart                    # Responsive multi-line ResultTile (unclamped title & summary)
      status_views.dart                   # LoadingView, ErrorView, ShimmerResultList
      auth_dialog.dart                    # Responsive Sign In / Sign Up / 6-box OTP modal
    features/
      shell/
        app_shell.dart                    # Collapsible desktop sidebar + mobile Drawer + TopBar + PromptSearchBar
        top_bar.dart                      # BrandLogo lockup, KM/EN dropdown, responsive Sign In/Up & Contact buttons
        sidebar.dart                      # BrandLogo + New Chat, Home, Agent, Recent topics (retry + active delete redirect)
        prompt_search_bar.dart            # Chat AI auto-growing composer (Enter send / Shift+Enter newline)
      home/
        home_page.dart                    # Latest News carousel, Partners, Chat AI greeting + 4 starter prompts
      more/
        more_page.dart                    # Single-elevation bordered list, ShimmerResultList, infinite scroll
      results/
        chat_widgets.dart                 # ChatBubble, BrandLogo ChatAssistantHeader, Typing, Error, Empty, ChatTurnView
        chat_page.dart                    # Unclamped multi-line prompt header, Load older entries, Jump-to-latest FAB
        results_page.dart                 # Wired ResultsPage for /search and /topics/:topicId/entries
      article/
        article_detail_page.dart          # Image reset on switch, unclamped title/summary, unboxed metadata, share & CTA
      agent/
        agent_page.dart                   # Full AI News Research Agent (Briefing / Verify / Trends + Continue in Chat)
  POST_LOGIN_FIXES.md                     # Summary of the 6 post-login fixes included in the controllers/services above
```

---

## 2. Apply to Your Local Flutter Repository

### Step A — Copy All Assets & Dart Files
From the root of your local Flutter repository:

```bash
cp -R flutter_port/assets/* assets/
cp -R flutter_port/web/* web/
cp -R flutter_port/lib/* lib/
```

Update `web/index.html` `<head>` with:
```html
<meta name="theme-color" content="#FFFFFF" media="(prefers-color-scheme: light)">
<meta name="theme-color" content="#141417" media="(prefers-color-scheme: dark)">
```

### Step B — Update `pubspec.yaml` & Generate Mobile/Desktop Icons
Add `assets/icons/brand_logo.png` and `flutter_launcher_icons`:

```yaml
dev_dependencies:
  flutter_launcher_icons: ^0.14.3

flutter:
  assets:
    - assets/icons/brand_logo.png
    - assets/icons/
    - assets/gifs/

flutter_launcher_icons:
  android: true
  ios: true
  image_path: "assets/icons/app_icon_1024.png"
  adaptive_icon_background: "#FFFFFF"
  adaptive_icon_foreground: "assets/icons/app_icon_adaptive_fg.png"
  remove_alpha_ios: true
  web:
    generate: true
    image_path: "assets/icons/app_icon_1024.png"
    background_color: "#FFFFFF"
    theme_color: "#0B0B0D"
  windows:
    generate: true
    image_path: "assets/icons/app_icon_1024.png"
    icon_size: 256
  macos:
    generate: true
    image_path: "assets/icons/app_icon_1024.png"
```

Run:
```bash
flutter pub get
dart run flutter_launcher_icons
```

### Step C — Enable & Build All Platforms

```bash
flutter create --platforms=android,ios,macos,windows,linux,web .

flutter build apk --release
flutter build appbundle --release
flutter build ipa --release       # macOS
flutter build macos --release     # macOS
flutter build windows --release   # Windows
flutter build linux --release     # Linux
flutter build web --release
```
