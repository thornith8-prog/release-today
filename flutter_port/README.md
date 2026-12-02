# Release Today — Flutter Multi-Platform Port Pack

This folder contains all assets, updated Dart UI modules, monochrome logo theme, bilingual translations, and post-login fixes to apply to your original Flutter repository (`thornith8-prog/release-today`) so you can build for **Android, iOS, macOS, Windows, Linux, and Web**.

> **Note:** `pubspec.yaml` is intentionally not included in this workspace so it does not conflict with the React web preview here. Copy the snippet below into your local Flutter repo's `pubspec.yaml`.

---

## 1. Files Included in `flutter_port/`

```text
flutter_port/
  assets/icons/
    brand_logo.png                 # 1024x1024 transparent emblem for UI BrandLogo
    app_icon_1024.png              # 1024x1024 white square launcher icon (iOS/Android/Desktop)
    app_icon_adaptive_fg.png       # 1024x1024 Android adaptive foreground with safe-zone margin
  web/
    favicon.png, favicon-16x16.png
    favicons/                      # favicon.ico, 16/32px, apple-touch-icon, android-chrome, site.webmanifest
    icons/                         # Icon-192.png, Icon-512.png, maskable icons
  lib/
    core/theme.dart                # Monochrome obsidian & white Light/Dark AppTheme + AppPalette
    core/translations_patch.dart   # All new EN + KM keys (Chat AI, Agent, Session expiry)
    widgets/brand_logo.dart        # Auto light/dark inverting BrandLogo widget
    widgets/result_tile.dart       # Responsive multi-line ResultTile (no title truncation)
    features/agent/agent_page.dart # Full AI News Research Agent screen
    features/home/home_chat_hero.dart
    features/shell/prompt_search_bar.dart
    features/results/chat_and_shell_updates.dart
  POST_LOGIN_FIXES.md              # Exact Dart patches for auth, session expiry, topics & search
```

---

## 2. Step-by-Step Apply Instructions (in your local Flutter repo)

### Step A — Copy Logo & Web Favicon Assets
1. Copy `flutter_port/assets/icons/*` into your Flutter repo's `assets/icons/`.
2. Copy `flutter_port/web/*` into your Flutter repo's `web/` (replacing the old favicons & `web/icons/`).
3. Update `web/index.html` `<head>` with:
   ```html
   <meta name="theme-color" content="#FFFFFF" media="(prefers-color-scheme: light)">
   <meta name="theme-color" content="#141417" media="(prefers-color-scheme: dark)">
   ```

### Step B — Update `pubspec.yaml` & Generate Mobile/Desktop App Icons
Add `assets/icons/brand_logo.png` under `flutter.assets` and add `flutter_launcher_icons` under `dev_dependencies`:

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

### Step C — Copy Updated Dart Modules
1. Replace `lib/core/theme.dart` with `flutter_port/lib/core/theme.dart` and wire `AppTheme.light()` / `AppTheme.dark()` in `lib/app.dart`.
2. Merge `flutter_port/lib/core/translations_patch.dart` into `lib/core/translations.dart` (`en_US` and `km_KH`).
3. Copy `lib/widgets/brand_logo.dart` and replace `lib/widgets/result_tile.dart`.
4. Replace `lib/features/agent/agent_page.dart` and `lib/features/shell/prompt_search_bar.dart`.
5. Add `HomeChatHero` (`lib/features/home/home_chat_hero.dart`) to `lib/features/home/home_page.dart`.
6. Apply `ChatConversationHeader`, `ChatAssistantHeader`, and `BrandTitleLockup` from `lib/features/results/chat_and_shell_updates.dart` into `chat_page.dart`, `chat_widgets.dart`, `top_bar.dart`, and `sidebar.dart`.
7. In `lib/features/more/more_page.dart`, wrap the article list in a single-elevation bordered container (`Container` with `p.surface` + `p.line`) using the updated multi-line `ResultTile`.
8. Apply the 6 post-login fixes documented in `flutter_port/POST_LOGIN_FIXES.md`.

---

## 3. Enable & Build Mobile + Desktop Targets

If your Flutter repo does not yet have platform folders for mobile/desktop, generate them once:

```bash
flutter create --platforms=android,ios,macos,windows,linux,web .
```

Then build per platform:

```bash
# Android
flutter build apk --release
flutter build appbundle --release

# iOS (on macOS)
flutter build ipa --release

# Desktop
flutter build macos --release     # on macOS
flutter build windows --release   # on Windows
flutter build linux --release     # on Linux

# Web
flutter build web --release
```
