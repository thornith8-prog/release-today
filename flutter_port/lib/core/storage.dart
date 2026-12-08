import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import '../utils/cache_utils.dart';
import 'translations.dart';

enum ThemePreference { system, light, dark }

extension ThemePreferenceX on ThemePreference {
  String get key {
    switch (this) {
      case ThemePreference.light:
        return 'light';
      case ThemePreference.dark:
        return 'dark';
      case ThemePreference.system:
        return 'system';
    }
  }

  static ThemePreference fromKey(String? raw) {
    switch (raw) {
      case 'light':
        return ThemePreference.light;
      case 'dark':
        return ThemePreference.dark;
      default:
        return ThemePreference.system;
    }
  }
}

class AppStorage {
  AppStorage._();

  static SharedPreferences? _prefs;

  static Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  static SharedPreferences get prefs {
    final instance = _prefs;
    if (instance == null) {
      throw StateError('AppStorage.init() must be called before accessing prefs.');
    }
    return instance;
  }
}

class AuthStorage {
  AuthStorage._();

  static const _kAccessToken = 'auth_access_token';
  static const _kRefreshToken = 'auth_refresh_token';
  static const _kUserJson = 'auth_user_json';
  static const _kMustChangePassword = 'auth_must_change_password';
  static const _kProvider = 'auth_provider';

  static String? get accessToken {
    final val = AppStorage.prefs.getString(_kAccessToken)?.trim();
    return (val != null && val.isNotEmpty) ? val : null;
  }

  static String? get refreshToken {
    final val = AppStorage.prefs.getString(_kRefreshToken)?.trim();
    return (val != null && val.isNotEmpty) ? val : null;
  }

  static bool get mustChangePassword =>
      AppStorage.prefs.getBool(_kMustChangePassword) ?? false;

  static String get provider =>
      AppStorage.prefs.getString(_kProvider) ?? 'email';

  static AuthUserSummary? get userSummary {
    final raw = AppStorage.prefs.getString(_kUserJson);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return AuthUserSummary.fromJson(decoded);
      }
    } catch (_) {}
    return null;
  }

  static String? get userId {
    final id = userSummary?.userId.trim();
    return (id != null && id.isNotEmpty) ? id : null;
  }

  static bool get isAuthenticated => accessToken != null;

  static AppUser? get currentAppUser {
    if (!isAuthenticated) return null;
    final summary = userSummary;
    if (summary == null) return null;
    return AppUser(
      name: summary.displayName,
      provider: provider,
      userId: summary.userId.isNotEmpty ? summary.userId : null,
      email: summary.email,
      isVerified: summary.isVerified,
      mustChangePassword: mustChangePassword || summary.mustChangePassword,
      avatarUrl: summary.avatarUrl,
    );
  }

  static Future<void> saveSession({
    required String accessToken,
    String? refreshToken,
    required AuthUserSummary user,
    required bool mustChangePassword,
    String provider = 'email',
  }) async {
    final p = AppStorage.prefs;
    await p.setString(_kAccessToken, accessToken.trim());
    if (refreshToken != null && refreshToken.trim().isNotEmpty) {
      await p.setString(_kRefreshToken, refreshToken.trim());
    }
    await p.setBool(_kMustChangePassword, mustChangePassword);
    await p.setString(_kProvider, provider);
    await p.setString(
      _kUserJson,
      jsonEncode(user.copyWith(mustChangePassword: mustChangePassword).toJson()),
    );
  }

  static Future<void> updateTokens({
    required String accessToken,
    String? refreshToken,
  }) async {
    final p = AppStorage.prefs;
    await p.setString(_kAccessToken, accessToken.trim());
    if (refreshToken != null && refreshToken.trim().isNotEmpty) {
      await p.setString(_kRefreshToken, refreshToken.trim());
    }
  }

  static Future<void> updateUser(
    AuthUserSummary user, {
    bool? mustChangePassword,
  }) async {
    final p = AppStorage.prefs;
    final flag = mustChangePassword ?? user.mustChangePassword;
    await p.setBool(_kMustChangePassword, flag);
    await p.setString(
      _kUserJson,
      jsonEncode(user.copyWith(mustChangePassword: flag).toJson()),
    );
  }

  static Future<void> setMustChangePassword(bool value) async {
    final p = AppStorage.prefs;
    await p.setBool(_kMustChangePassword, value);
    final summary = userSummary;
    if (summary != null) {
      await p.setString(
        _kUserJson,
        jsonEncode(summary.copyWith(mustChangePassword: value).toJson()),
      );
    }
  }

  static Future<void> clear() async {
    final p = AppStorage.prefs;
    await p.remove(_kAccessToken);
    await p.remove(_kRefreshToken);
    await p.remove(_kUserJson);
    await p.remove(_kMustChangePassword);
    await p.remove(_kProvider);
  }
}

class AppPrefsStorage {
  AppPrefsStorage._();

  static const _kLanguage = 'app_language';
  static const _kTheme = 'app_theme_preference';
  static const _kSidebarOpen = 'app_sidebar_open';
  static const _kMeetingMicAllowed = 'meeting_mic_allowed';

  static LanguageCode get language =>
      LanguageCodeX.fromCode(AppStorage.prefs.getString(_kLanguage));

  static Future<void> setLanguage(LanguageCode lang) =>
      AppStorage.prefs.setString(_kLanguage, lang.code);

  static ThemePreference get theme =>
      ThemePreferenceX.fromKey(AppStorage.prefs.getString(_kTheme));

  static Future<void> setTheme(ThemePreference pref) =>
      AppStorage.prefs.setString(_kTheme, pref.key);

  static bool get sidebarOpen =>
      AppStorage.prefs.getBool(_kSidebarOpen) ?? true;

  static Future<void> setSidebarOpen(bool value) =>
      AppStorage.prefs.setBool(_kSidebarOpen, value);

  static bool get meetingMicAllowed =>
      AppStorage.prefs.getBool(_kMeetingMicAllowed) ?? false;

  static Future<void> setMeetingMicAllowed(bool value) =>
      AppStorage.prefs.setBool(_kMeetingMicAllowed, value);
}

class SettingsStorage {
  SettingsStorage._();

  static String _key(String slug) => 'setting_slug_${slug.trim().toLowerCase()}';

  static SettingItem? getBySlug(String slug) {
    final raw = AppStorage.prefs.getString(_key(slug));
    if (raw == null || raw.isEmpty) return null;
    try {
      return SettingItem.fromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveBySlug(String slug, SettingItem item) async {
    await AppStorage.prefs.setString(_key(slug), jsonEncode(item.toJson()));
  }

  static bool hasAnyCached() {
    for (final key in AppStorage.prefs.getKeys()) {
      if (key.startsWith('setting_slug_')) {
        final raw = AppStorage.prefs.getString(key);
        if (raw != null && raw.isNotEmpty) return true;
      }
    }
    return false;
  }
}

class FeedCacheStorage {
  FeedCacheStorage._();

  static const _kHomeArticles = 'cache_home_articles_v1';
  static const _kPartners = 'cache_partners_v1';
  static const _kAnonAds = 'cache_anon_ads_v1';

  static const int _articlesTtlMs = 2 * 60 * 1000;
  static const int _partnersTtlMs = 10 * 60 * 1000;
  static const int _adsTtlMs = 3 * 60 * 1000;
  static const int _maxAgeMs = 24 * 60 * 60 * 1000;

  static ParsedCacheEntry<List<ArticleData>>? readHomeArticles() {
    return parseCacheEnvelope<List<ArticleData>>(
      AppStorage.prefs.getString(_kHomeArticles),
      ttlMs: _articlesTtlMs,
      maxAgeMs: _maxAgeMs,
      decode: (raw) {
        if (raw is! List) return null;
        return raw.map(ArticleData.fromJson).toList();
      },
    );
  }

  static Future<void> writeHomeArticles(List<ArticleData> items) async {
    await AppStorage.prefs.setString(
      _kHomeArticles,
      serializeCacheEnvelope(items.map((a) => a.toJson()).toList()),
    );
  }

  static ParsedCacheEntry<List<PartnerItem>>? readPartners() {
    return parseCacheEnvelope<List<PartnerItem>>(
      AppStorage.prefs.getString(_kPartners),
      ttlMs: _partnersTtlMs,
      maxAgeMs: _maxAgeMs,
      decode: (raw) {
        if (raw is! List) return null;
        return raw.map(PartnerItem.fromJson).toList();
      },
    );
  }

  static Future<void> writePartners(List<PartnerItem> items) async {
    await AppStorage.prefs.setString(
      _kPartners,
      serializeCacheEnvelope(items.map((p) => p.toJson()).toList()),
    );
  }

  static ParsedCacheEntry<PublicAdsConfig>? readAnonAdsConfig() {
    return parseCacheEnvelope<PublicAdsConfig>(
      AppStorage.prefs.getString(_kAnonAds),
      ttlMs: _adsTtlMs,
      maxAgeMs: _maxAgeMs,
      decode: (raw) {
        if (raw is! Map) return null;
        return PublicAdsConfig.fromJson(raw);
      },
    );
  }

  static Future<void> writeAnonAdsConfig(PublicAdsConfig config) async {
    await AppStorage.prefs.setString(
      _kAnonAds,
      serializeCacheEnvelope(config.toJson()),
    );
  }
}
