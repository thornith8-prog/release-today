import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import '../utils/cache_utils.dart';
import '../utils/oauth_utils.dart';
import '../utils/reading_utils.dart';
import '../utils/region_utils.dart';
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
  static const _kPendingOAuth = 'auth_oauth_pending';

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

  static Future<void> savePendingOAuth(PendingOAuthRequest pending) async {
    await AppStorage.prefs.setString(_kPendingOAuth, jsonEncode(pending.toJson()));
  }

  static PendingOAuthRequest? readPendingOAuth() {
    final raw = AppStorage.prefs.getString(_kPendingOAuth);
    if (raw == null || raw.isEmpty) return null;
    try {
      return PendingOAuthRequest.fromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearPendingOAuth() async {
    await AppStorage.prefs.remove(_kPendingOAuth);
  }

  static Future<void> clear() async {
    final p = AppStorage.prefs;
    await p.remove(_kAccessToken);
    await p.remove(_kRefreshToken);
    await p.remove(_kUserJson);
    await p.remove(_kMustChangePassword);
    await p.remove(_kProvider);
    await p.remove(_kPendingOAuth);
  }
}

class AppPrefsStorage {
  AppPrefsStorage._();

  static const _kLanguage = 'app_language_v2';
  static const _kExplicitLanguage = 'app_language_explicit_v1';
  static const _kRegionLanguage = 'app_region_language_v1';
  static const _kTheme = 'app_theme_preference';
  static const _kSidebarOpen = 'app_sidebar_open';
  static const _kMeetingMicAllowed = 'meeting_mic_allowed';

  static LanguageCode? get explicitLanguage {
    final raw = AppStorage.prefs.getString(_kExplicitLanguage)?.trim().toLowerCase();
    if (raw == 'en') return LanguageCode.en;
    if (raw == 'km') return LanguageCode.km;
    return null;
  }

  static LanguageCode? get regionLanguage {
    final raw = AppStorage.prefs.getString(_kRegionLanguage)?.trim().toLowerCase();
    if (raw == 'en') return LanguageCode.en;
    if (raw == 'km') return LanguageCode.km;
    return null;
  }

  static Future<void> setRegionLanguage(LanguageCode lang) =>
      AppStorage.prefs.setString(_kRegionLanguage, lang.code);

  static LanguageCode get language {
    final explicit = explicitLanguage;
    if (explicit != null) return explicit;
    final regionCached = regionLanguage;
    if (regionCached != null) return regionCached;
    return detectDeviceRegionLanguage();
  }

  static Future<void> setLanguage(LanguageCode lang) async {
    await AppStorage.prefs.setString(_kExplicitLanguage, lang.code);
    await AppStorage.prefs.setString(_kLanguage, lang.code);
  }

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

  static const _kChristmasTheme = 'app_christmas_theme_v1';
  static const _kReaderFontSize = 'app_reader_font_size_v1';

  static bool get christmasTheme =>
      AppStorage.prefs.getBool(_kChristmasTheme) ?? true;

  static Future<void> setChristmasTheme(bool enabled) =>
      AppStorage.prefs.setBool(_kChristmasTheme, enabled);

  static ReaderFontSize get readerFontSize =>
      ReaderFontSizeX.fromKey(AppStorage.prefs.getString(_kReaderFontSize));

  static Future<void> setReaderFontSize(ReaderFontSize size) =>
      AppStorage.prefs.setString(_kReaderFontSize, size.key);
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

class CachedMoreFeed {
  const CachedMoreFeed({
    required this.articles,
    this.pagination,
  });

  final List<ArticleData> articles;
  final ArticlesPagination? pagination;
}

class FeedCacheStorage {
  FeedCacheStorage._();

  static const _kHomeArticles = 'cache_home_articles_v1';
  static const _kMoreArticles = 'cache_more_articles_v1';
  static const _kPartners = 'cache_partners_v1';
  static const _kAnonAds = 'cache_anon_ads_v1';

  static const int _articlesTtlMs = 2 * 60 * 1000;
  static const int _articlesMaxAgeMs = 7 * 24 * 60 * 60 * 1000;
  static const int _partnersTtlMs = 10 * 60 * 1000;
  static const int _adsTtlMs = 3 * 60 * 1000;
  static const int _maxAgeMs = 7 * 24 * 60 * 60 * 1000;

  static String _normalizeScope(String? userId, {LanguageCode? language}) {
    final trimmed = userId?.trim() ?? '';
    final userScope = trimmed.isNotEmpty ? 'u_$trimmed' : 'anon';
    return language != null ? '${userScope}_${language.code}' : userScope;
  }

  static ParsedCacheEntry<List<ArticleData>>? _parseArticlesEntry(String? raw) {
    return parseCacheEnvelope<List<ArticleData>>(
      raw,
      ttlMs: _articlesTtlMs,
      maxAgeMs: _articlesMaxAgeMs,
      decode: (rawData) {
        if (rawData is! List || rawData.isEmpty) return null;
        return rawData.map(ArticleData.fromJson).toList();
      },
    );
  }

  static ParsedCacheEntry<List<ArticleData>>? readHomeArticles({
    String? userId,
    LanguageCode? language,
  }) {
    final scope = _normalizeScope(userId, language: language);
    final scoped = _parseArticlesEntry(
      AppStorage.prefs.getString('${_kHomeArticles}_$scope'),
    );
    if (scoped != null) return scoped;

    final anonScope = _normalizeScope(null, language: language);
    final anonRaw = AppStorage.prefs.getString('${_kHomeArticles}_$anonScope');
    final fallback = anonRaw != null
        ? _parseArticlesEntry(anonRaw)
        : (language == null
            ? _parseArticlesEntry(AppStorage.prefs.getString(_kHomeArticles))
            : null);

    if (fallback == null) return null;
    if (scope == anonScope) return fallback;
    return ParsedCacheEntry<List<ArticleData>>(
      data: fallback.data,
      updatedAt: fallback.updatedAt,
      isFresh: false,
    );
  }

  static Future<void> writeHomeArticles(
    List<ArticleData> items, {
    String? userId,
    LanguageCode? language,
  }) async {
    if (items.isEmpty) return;
    final scope = _normalizeScope(userId, language: language);
    final serialized =
        serializeCacheEnvelope(items.map((a) => a.toJson()).toList());
    await AppStorage.prefs.setString('${_kHomeArticles}_$scope', serialized);
    if (scope == 'anon') {
      await AppStorage.prefs.remove(_kHomeArticles);
    }
  }

  static ParsedCacheEntry<CachedMoreFeed>? _parseMoreEntry(String? raw) {
    return parseCacheEnvelope<CachedMoreFeed>(
      raw,
      ttlMs: _articlesTtlMs,
      maxAgeMs: _articlesMaxAgeMs,
      decode: (rawData) {
        final map = asMap(rawData);
        if (map == null) return null;
        final rawList = map['articles'];
        if (rawList is! List || rawList.isEmpty) return null;
        final articles = rawList.map(ArticleData.fromJson).toList();
        final pagMap = asMap(map['pagination']);
        final pagination =
            pagMap != null ? ArticlesPagination.fromJson(pagMap) : null;
        return CachedMoreFeed(articles: articles, pagination: pagination);
      },
    );
  }

  static ParsedCacheEntry<CachedMoreFeed>? readMoreArticles({
    String? userId,
    LanguageCode? language,
  }) {
    final scope = _normalizeScope(userId, language: language);
    final scoped = _parseMoreEntry(
      AppStorage.prefs.getString('${_kMoreArticles}_$scope'),
    );
    if (scoped != null) return scoped;

    final anonScope = _normalizeScope(null, language: language);
    if (scope != anonScope) {
      final anonMore = _parseMoreEntry(
        AppStorage.prefs.getString('${_kMoreArticles}_$anonScope'),
      );
      if (anonMore != null) {
        return ParsedCacheEntry<CachedMoreFeed>(
          data: anonMore.data,
          updatedAt: anonMore.updatedAt,
          isFresh: false,
        );
      }
    }

    final homeEntry = readHomeArticles(userId: userId, language: language);
    if (homeEntry != null && homeEntry.data.isNotEmpty) {
      final seeded = homeEntry.data.take(10).toList();
      return ParsedCacheEntry<CachedMoreFeed>(
        data: CachedMoreFeed(
          articles: seeded,
          pagination: const ArticlesPagination(
            page: 1,
            limit: 10,
            hasNext: true,
          ),
        ),
        updatedAt: homeEntry.updatedAt,
        isFresh: false,
      );
    }
    return null;
  }

  static Future<void> writeMoreArticles(
    List<ArticleData> items, {
    ArticlesPagination? pagination,
    String? userId,
    LanguageCode? language,
  }) async {
    if (items.isEmpty) return;
    final scope = _normalizeScope(userId, language: language);
    final trimmed = items.take(20).toList();
    final payload = <String, dynamic>{
      'articles': trimmed.map((a) => a.toJson()).toList(),
      if (pagination != null)
        'pagination': <String, dynamic>{
          'page': pagination.page,
          'limit': pagination.limit,
          'total': pagination.total,
          'total_pages': pagination.totalPages,
          'has_next': pagination.hasNext,
          'has_prev': pagination.hasPrev,
        },
    };
    await AppStorage.prefs.setString(
      '${_kMoreArticles}_$scope',
      serializeCacheEnvelope(payload),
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

class ReadingLibraryStorage {
  ReadingLibraryStorage._();

  static const _kSavedArticles = 'library_saved_articles_v1';
  static const _kReadingHistory = 'library_reading_history_v1';

  static String _scope(String? userId) {
    final trimmed = userId?.trim() ?? '';
    return trimmed.isNotEmpty ? 'u_$trimmed' : 'anon';
  }

  static List<SavedArticleEntry> readSavedArticles({String? userId}) {
    final raw = AppStorage.prefs.getString('${_kSavedArticles}_${_scope(userId)}');
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .map(SavedArticleEntry.fromJson)
          .whereType<SavedArticleEntry>()
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static Future<void> writeSavedArticles(
    List<SavedArticleEntry> items, {
    String? userId,
  }) async {
    await AppStorage.prefs.setString(
      '${_kSavedArticles}_${_scope(userId)}',
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  static List<ReadingHistoryEntry> readReadingHistory({String? userId}) {
    final raw = AppStorage.prefs.getString('${_kReadingHistory}_${_scope(userId)}');
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .map(ReadingHistoryEntry.fromJson)
          .whereType<ReadingHistoryEntry>()
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static Future<void> writeReadingHistory(
    List<ReadingHistoryEntry> items, {
    String? userId,
  }) async {
    await AppStorage.prefs.setString(
      '${_kReadingHistory}_${_scope(userId)}',
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }
}
