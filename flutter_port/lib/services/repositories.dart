import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import '../core/env.dart';
import '../core/storage.dart';
import '../models/models.dart';
import '../utils/auth_flow_utils.dart';
import '../utils/memory_utils.dart';
import '../utils/oauth_utils.dart';
import '../utils/profile_utils.dart';
import '../utils/region_utils.dart';
import 'api_client.dart';

class AuthRepository {
  AuthRepository._();

  static AuthTokenResult _parseTokenResponse(Object? raw) {
    final root = asMap(raw) ?? const <String, dynamic>{};
    final data = asMap(root['data']) ?? root;
    final accessToken =
        toStr(data['access_token'] ?? data['accessToken'])?.trim() ?? '';
    final refreshToken =
        toStr(data['refresh_token'] ?? data['refreshToken'])?.trim();
    final tokenType = toStr(data['token_type'] ?? data['tokenType']) ?? 'bearer';
    final expiresIn = toInt(data['expires_in'] ?? data['expiresIn']) ?? 3600;
    final mustChange = extractMustChangePassword(raw);
    final rawUser = asMap(data['user']) ?? asMap(root['user']) ?? data;
    final user = AuthUserSummary.fromJson(rawUser)
        .copyWith(mustChangePassword: mustChange);
    final message =
        toStr(root['message'] ?? data['message']) ?? 'Authenticated successfully.';

    return AuthTokenResult(
      accessToken: accessToken,
      refreshToken: refreshToken,
      tokenType: tokenType,
      expiresIn: expiresIn,
      mustChangePassword: mustChange,
      user: user,
      message: message,
    );
  }

  static Map<String, dynamic> _ensureAuthEnvelopeOk(
    Object? raw,
    String fallbackError,
  ) {
    final map = asMap(raw);
    if (map == null) {
      throw ApiException(message: fallbackError);
    }
    final status = (toStr(map['status']) ?? '').trim().toLowerCase();
    final codeNum = toInt(map['code']) ?? 0;
    if (status == 'error' || codeNum >= 400) {
      final msg = ApiClient.extractErrorMessage(
        map,
        statusCode: codeNum >= 400 ? codeNum : null,
        fallback: fallbackError,
      );
      throw ApiException(
        message: msg,
        statusCode: codeNum >= 400 ? codeNum : null,
        body: map,
      );
    }
    return map;
  }

  static Future<AuthActionResult> register({
    required String email,
    required String password,
    String? confirmPassword,
  }) async {
    final res = await ApiClient.post(
      Env.registerPath,
      includeAuth: false,
      body: {
        'email': email.trim(),
        'password': password.trim(),
      },
    );
    final map = _ensureAuthEnvelopeOk(
      res,
      'Sign up failed. Please check your details and try again.',
    );
    final data = asMap(map['data']);
    final userMap = asMap(data?['user'] ?? map['user'] ?? data);
    return AuthActionResult(
      message: toStr(map['message'] ?? data?['message']) ??
          'Verification code sent to your email.',
      user: userMap != null ? AuthUserSummary.fromJson(userMap) : null,
    );
  }

  static Future<AuthTokenResult?> verifyEmail({
    required String email,
    required String otp,
  }) async {
    final res = await ApiClient.post(
      Env.verifyEmailPath,
      includeAuth: false,
      body: {
        'email': email.trim(),
        'otp_code': otp.trim(),
      },
    );
    final map = _ensureAuthEnvelopeOk(
      res,
      'Invalid or expired verification code. Please try again.',
    );
    final tokenResult = _parseTokenResponse(map);
    if (tokenResult.accessToken.isNotEmpty) {
      await AuthStorage.saveSession(
        accessToken: tokenResult.accessToken,
        refreshToken: tokenResult.refreshToken,
        user: tokenResult.user,
        mustChangePassword: tokenResult.mustChangePassword,
      );
      return tokenResult;
    }
    return null;
  }

  static Future<AuthActionResult> resendOtp({required String email}) async {
    final res = await ApiClient.post(
      Env.resendOtpPath,
      includeAuth: false,
      body: {'email': email.trim()},
    );
    final map = _ensureAuthEnvelopeOk(
      res,
      'Could not resend verification code. Please try again.',
    );
    final data = asMap(map['data']);
    final dataMsg = toStr(data?['message'])?.trim() ?? '';
    final topMsg = toStr(map['message'])?.trim() ?? '';
    final msg = dataMsg.isNotEmpty
        ? dataMsg
        : (topMsg.isNotEmpty
            ? topMsg
            : 'A new 6-digit verification code has been sent to your email.');
    return AuthActionResult(message: msg);
  }

  static Future<AuthTokenResult> login({
    required String email,
    required String password,
  }) async {
    final res = await ApiClient.post(
      Env.loginPath,
      includeAuth: false,
      body: {
        'username': email.trim(),
        'password': password.trim(),
      },
    );
    final map = _ensureAuthEnvelopeOk(res, 'Invalid email or password.');
    final tokenResult = _parseTokenResponse(map);
    if (tokenResult.accessToken.isEmpty) {
      throw const ApiException(
        message: 'Login succeeded but no access token was returned.',
      );
    }
    await AuthStorage.saveSession(
      accessToken: tokenResult.accessToken,
      refreshToken: tokenResult.refreshToken,
      user: tokenResult.user,
      mustChangePassword: tokenResult.mustChangePassword,
    );
    return tokenResult;
  }

  static Future<AuthMeResult> me() async {
    final res = await ApiClient.get(
      Env.authMePath,
      includeAuth: true,
      deduplicate: true,
    );
    final root = _ensureAuthEnvelopeOk(res, 'Unable to verify current session.');
    final data = asMap(root['data']) ?? root;
    final userRaw = asMap(data['user']) ?? data;
    final mustChange = extractMustChangePassword(root);
    final user = AuthUserSummary.fromJson(userRaw)
        .copyWith(mustChangePassword: mustChange);
    await AuthStorage.updateUser(user, mustChangePassword: mustChange);
    return AuthMeResult(mustChangePassword: mustChange, user: user);
  }

  static Future<AuthTokenResult> setNewPassword(
    SetNewPasswordPayload payload,
  ) async {
    final res = await ApiClient.post(
      Env.setNewPasswordPath,
      includeAuth: true,
      body: payload.toJson(),
    );
    final map = _ensureAuthEnvelopeOk(
      res,
      'Could not update password. Please verify your temporary password and try again.',
    );
    final tokenResult = _parseTokenResponse(map);
    if (tokenResult.accessToken.isNotEmpty) {
      await AuthStorage.saveSession(
        accessToken: tokenResult.accessToken,
        refreshToken: tokenResult.refreshToken,
        user: tokenResult.user,
        mustChangePassword: tokenResult.mustChangePassword,
      );
    } else {
      await AuthStorage.setMustChangePassword(false);
    }
    return tokenResult;
  }

  static final Map<String, Future<AuthTokenResult>> _inFlightOAuthExchanges =
      <String, Future<AuthTokenResult>>{};

  static Future<({String authUrl, String redirectUri, String state})>
      getOAuthAuthSession(
    OAuthProvider provider, {
    required String redirectUri,
    required String state,
    String? prompt,
  }) async {
    final loginPath = provider == OAuthProvider.linkedin
        ? Env.linkedinLoginPath
        : Env.googleLoginPath;
    final providerLabel =
        provider == OAuthProvider.linkedin ? 'LinkedIn' : 'Google';
    final res = await ApiClient.get(
      loginPath,
      includeAuth: false,
      deduplicate: false,
      query: {
        'redirect_uri': redirectUri,
        if (state.isNotEmpty) 'state': state,
        if (prompt != null && prompt.trim().isNotEmpty) 'prompt': prompt.trim(),
      },
    );
    final root = _ensureAuthEnvelopeOk(
      res,
      'Unable to start $providerLabel sign-in.',
    );
    final data = asMap(root['data']) ?? root;
    final authUrl = toStr(data['auth_url'] ?? data['authUrl'])?.trim() ?? '';
    if (!isAllowedAuthRedirectUrl(authUrl)) {
      throw const ApiException(
        message: 'Invalid authorization URL returned by authentication server.',
      );
    }
    final resolvedRedirect =
        toStr(data['redirect_uri'] ?? data['redirectUri'])?.trim();
    final resolvedState = toStr(data['state'])?.trim();
    return (
      authUrl: authUrl,
      redirectUri:
          (resolvedRedirect != null && resolvedRedirect.isNotEmpty)
              ? resolvedRedirect
              : redirectUri,
      state:
          (resolvedState != null && resolvedState.isNotEmpty)
              ? resolvedState
              : state,
    );
  }

  static Future<AuthTokenResult> exchangeOAuthCode(
    OAuthProvider provider, {
    required String code,
    required String redirectUri,
  }) {
    final loginPath = provider == OAuthProvider.linkedin
        ? Env.linkedinLoginPath
        : Env.googleLoginPath;
    final providerLabel =
        provider == OAuthProvider.linkedin ? 'LinkedIn' : 'Google';
    final dedupeKey = '${provider.key}::$redirectUri::$code';
    final existing = _inFlightOAuthExchanges[dedupeKey];
    if (existing != null) return existing;

    final future = () async {
      final res = await ApiClient.post(
        loginPath,
        includeAuth: false,
        body: {
          'code': code,
          'redirect_uri': redirectUri,
        },
      );
      final map = _ensureAuthEnvelopeOk(
        res,
        'Could not complete $providerLabel sign-in.',
      );
      final tokenResult = _parseTokenResponse(map);
      if (tokenResult.accessToken.isEmpty) {
        throw const ApiException(
          message: 'OAuth login succeeded but no access token was returned.',
        );
      }
      await AuthStorage.saveSession(
        accessToken: tokenResult.accessToken,
        refreshToken: tokenResult.refreshToken,
        user: tokenResult.user,
        mustChangePassword: tokenResult.mustChangePassword,
        provider: provider.key,
      );
      return tokenResult;
    }();

    _inFlightOAuthExchanges[dedupeKey] = future;
    future.whenComplete(() {
      if (identical(_inFlightOAuthExchanges[dedupeKey], future)) {
        _inFlightOAuthExchanges.remove(dedupeKey);
      }
    });
    return future;
  }

  static Future<({String authUrl, String redirectUri, String state})>
      getGoogleAuthSession({
    required String redirectUri,
    required String state,
    String? prompt,
  }) {
    return getOAuthAuthSession(
      OAuthProvider.google,
      redirectUri: redirectUri,
      state: state,
      prompt: prompt,
    );
  }

  static Future<AuthTokenResult> exchangeGoogleCode({
    required String code,
    required String redirectUri,
  }) {
    return exchangeOAuthCode(
      OAuthProvider.google,
      code: code,
      redirectUri: redirectUri,
    );
  }

  static Uri getLinkedInRedirectUri({
    required String redirectUri,
    required String state,
  }) {
    final usesProxy = Env.apiUrl.toLowerCase().endsWith('/api');
    final baseUrl = usesProxy
        ? (kIsWeb && Uri.base.scheme.startsWith('http')
            ? Uri.base.origin
            : Env.shareBaseUrl)
        : Env.apiUrl;
    return buildOAuthRedirectEndpointUri(
      baseUrl: baseUrl,
      path: Env.linkedinLoginPath,
      redirectUri: redirectUri,
      state: state,
    );
  }

  static Future<({String authUrl, String redirectUri, String state})>
      getLinkedInAuthSession({
    required String redirectUri,
    required String state,
    String? prompt,
  }) {
    return getOAuthAuthSession(
      OAuthProvider.linkedin,
      redirectUri: redirectUri,
      state: state,
      prompt: prompt,
    );
  }

  static Future<AuthTokenResult> exchangeLinkedInCode({
    required String code,
    required String redirectUri,
  }) {
    return exchangeOAuthCode(
      OAuthProvider.linkedin,
      code: code,
      redirectUri: redirectUri,
    );
  }

  static Future<AuthTokenResult> loginWithTelegramWidget(
    TelegramWidgetUser payload,
  ) async {
    final res = await ApiClient.post(
      Env.telegramLoginPath,
      includeAuth: false,
      body: payload.toJson(),
    );
    final map = _ensureAuthEnvelopeOk(
      res,
      'Could not complete Telegram sign-in.',
    );
    final tokenResult = _parseTokenResponse(map);
    if (tokenResult.accessToken.isEmpty) {
      throw const ApiException(
        message: 'Telegram login succeeded but no access token was returned.',
      );
    }
    await AuthStorage.saveSession(
      accessToken: tokenResult.accessToken,
      refreshToken: tokenResult.refreshToken,
      user: tokenResult.user,
      mustChangePassword: tokenResult.mustChangePassword,
      provider: 'telegram',
    );
    return tokenResult;
  }

  static Future<String> deleteAccount() async {
    final res = await ApiClient.delete(
      Env.deleteAccountPath,
      includeAuth: true,
    );
    if (res == null || (res is String && res.trim().isEmpty)) {
      return 'Your account has been deleted.';
    }
    final map = _ensureAuthEnvelopeOk(
      res,
      'Failed to delete account. Please try again.',
    );
    final data = asMap(map['data']);
    final msg = toStr(map['message'] ?? data?['message']) ?? '';
    return msg.isNotEmpty ? msg : 'Your account has been deleted.';
  }
}

class NewsRepository {
  NewsRepository._();

  static Future<ArticlesResponse> latest({
    int page = 1,
    int limit = 10,
    bool explain = true,
    String? languageCode,
  }) async {
    final safePage = page < 1 ? 1 : page;
    final normalizedLang = languageCode != null
        ? (languageCode.trim().toLowerCase() == 'km' ? 'km' : 'en')
        : null;
    final res = await ApiClient.get(
      Env.latestPath,
      query: {
        'page': safePage,
        'limit': limit,
        'explain': explain,
      },
      includeAuth: true,
      useCache: normalizedLang == null,
      headers: normalizedLang != null
          ? {'Accept-Language': normalizedLang}
          : null,
    );
    return ArticlesResponse.fromJson(res);
  }

  static Future<ArticlesResponse> latestFeed({int limit = 50}) async {
    final normalizedPath = Env.articlesPath.endsWith('/')
        ? Env.articlesPath
        : '${Env.articlesPath}/';
    final res = await ApiClient.get(
      normalizedPath,
      query: {'limit': limit},
      includeAuth: false,
    );
    return ArticlesResponse.fromJson(res);
  }

  static Future<RegionInfo?> fetchRegion() async {
    try {
      final base = kIsWeb && Uri.base.scheme.startsWith('http')
          ? Uri.base.origin
          : Env.shareBaseUrl;
      final res = await http
          .get(
            Uri.parse('$base/api/region'),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 4));
      if (res.statusCode != 200 || res.body.isEmpty) return null;
      return parseRegionResponse(jsonDecode(res.body));
    } catch (_) {
      return null;
    }
  }

  static Future<ArticlesResponse> search({
    required String query,
    int limit = 20,
    int? topicId,
  }) async {
    final res = await ApiClient.get(
      Env.searchPath,
      query: {
        Env.searchParam: query.trim(),
        'limit': limit,
        if (topicId != null) 'topicId': topicId,
      },
      includeAuth: true,
      deduplicate: false,
      timeout: const Duration(seconds: 60),
    );
    return ArticlesResponse.fromJson(res);
  }

  static Future<PartnerResponse> partners({
    int page = 1,
    int limit = 20,
    bool isActive = true,
  }) async {
    final res = await ApiClient.get(
      Env.partnersPath,
      query: {
        'page': page,
        'limit': limit,
        'is_active': isActive,
      },
      includeAuth: false,
    );
    return PartnerResponse.fromJson(res);
  }

  static String _normalizeSettingSlug(String slug) {
    final clean = slug.trim().toLowerCase();
    if (clean == 'terms-conditions' || clean == 'terms-of-service') {
      return 'terms';
    }
    if (clean == 'privacy-policy') {
      return 'privacy';
    }
    return clean;
  }

  static Future<SettingItem?> fetchSettingBySlug(String slug) async {
    final cleanSlug = _normalizeSettingSlug(slug);
    try {
      final res = await ApiClient.get(
        '${Env.settingsPath}/$cleanSlug',
        includeAuth: false,
      );
      final item = SettingItem.fromJson(res);
      if (item.contentHtml.trim().isNotEmpty || item.title.trim().isNotEmpty) {
        final normalized = SettingItem(
          id: item.id,
          slug: item.slug.trim().isNotEmpty
              ? _normalizeSettingSlug(item.slug)
              : cleanSlug,
          title: item.title,
          contentHtml: item.contentHtml,
          createdAt: item.createdAt,
          updatedAt: item.updatedAt,
        );
        await SettingsStorage.saveBySlug(cleanSlug, normalized);
        return normalized;
      }
    } catch (_) {}
    return SettingsStorage.getBySlug(cleanSlug);
  }

  static const Set<String> _allowedSharePlatforms = {
    'facebook',
    'telegram',
    'whatsapp',
    'twitter',
    'linkedin',
    'copy_link',
    'email',
    'other',
  };

  static const Set<String> _allowedClickFeedback = {
    'thumbs_up',
    'thumbs_down',
    'not_relevant',
  };

  static String _normalizeSharePlatform(String? platform) {
    final normalized = (platform ?? '').trim().toLowerCase();
    if (normalized == 'x') return 'twitter';
    return _allowedSharePlatforms.contains(normalized) ? normalized : 'other';
  }

  static Future<void> trackClick(
    int? articleId, {
    String? searchQuery,
    int? dwellSeconds,
    String? feedback,
  }) async {
    if (articleId == null || articleId <= 0) return;

    final query = <String, Object?>{};
    final trimmedSearch = searchQuery?.trim();
    if (trimmedSearch != null && trimmedSearch.isNotEmpty) {
      query['search_query'] = trimmedSearch.length > 200
          ? trimmedSearch.substring(0, 200)
          : trimmedSearch;
    }
    if (dwellSeconds != null && dwellSeconds >= 0) {
      query['dwell_seconds'] = dwellSeconds;
    }
    if (feedback != null && _allowedClickFeedback.contains(feedback)) {
      query['feedback'] = feedback;
    }

    try {
      await ApiClient.post(
        '${Env.articlesPath}/$articleId/click',
        query: query.isNotEmpty ? query : null,
        includeAuth: true,
        silentNetworkError: true,
      );
    } catch (_) {
      // Non-blocking telemetry trigger
    }
  }

  static Future<void> trackShare(
    int? articleId, {
    String? platform,
  }) async {
    if (articleId == null || articleId <= 0) return;

    final normalizedPlatform = _normalizeSharePlatform(platform);
    try {
      await ApiClient.post(
        '${Env.articlesPath}/$articleId/share',
        query: {'platform': normalizedPlatform},
        includeAuth: true,
        silentNetworkError: true,
      );
    } catch (_) {
      // Non-blocking telemetry trigger
    }
  }

  static Future<void> syncAllSettings() async {
    // Match Web: bulk fetch GET /settings first, storing each entry by canonical slug.
    try {
      final res = await ApiClient.get(Env.settingsPath, includeAuth: false);
      final top = asMap(res);
      final rawList = top != null && top['data'] is List
          ? top['data'] as List
          : (res is List ? res : null);
      if (rawList != null && rawList.isNotEmpty) {
        var savedCount = 0;
        for (final entry in rawList) {
          if (entry is! Map) continue;
          final item = SettingItem.fromJson(entry);
          final canonicalSlug = _normalizeSettingSlug(item.slug);
          if (canonicalSlug.isEmpty) continue;
          if (item.contentHtml.trim().isEmpty && item.title.trim().isEmpty) {
            continue;
          }
          await SettingsStorage.saveBySlug(
            canonicalSlug,
            SettingItem(
              id: item.id,
              slug: canonicalSlug,
              title: item.title,
              contentHtml: item.contentHtml,
              createdAt: item.createdAt,
              updatedAt: item.updatedAt,
            ),
          );
          savedCount++;
        }
        if (savedCount > 0) return;
      }
    } catch (_) {
      // Fall back to individual canonical slugs below.
    }

    const slugs = ['about-us', 'what-we-do', 'terms', 'privacy'];
    await Future.wait(slugs.map((slug) async {
      try {
        await fetchSettingBySlug(slug);
      } catch (_) {}
    }));
  }
}

class TopicRepository {
  TopicRepository._();

  static Future<TopicsResponse> topics({
    int limit = 20,
    int offset = 0,
  }) async {
    final res = await ApiClient.get(
      Env.topicsPath,
      query: {'limit': limit, 'offset': offset},
      includeAuth: true,
      deduplicate: false,
    );
    return TopicsResponse.fromJson(res);
  }

  static Future<void> deleteTopic(int topicId) async {
    await ApiClient.delete(
      '${Env.topicsPath}/$topicId',
      includeAuth: true,
    );
  }

  static Future<TopicEntriesResponse> entries({
    required int topicId,
    int limit = 10,
    int offset = 0,
  }) async {
    final res = await ApiClient.get(
      '${Env.topicsPath}/$topicId/entries',
      query: {'limit': limit, 'offset': offset},
      includeAuth: true,
      deduplicate: false,
    );
    return TopicEntriesResponse.fromJson(res);
  }
}

class ProfileRepository {
  ProfileRepository._();

  static Future<UserProfile> get() async {
    final res = await ApiClient.get(
      Env.profilePath,
      includeAuth: true,
      deduplicate: false,
    );
    return UserProfile.fromJson(res);
  }

  static Future<UserProfile> update(
    UserProfileUpdatePayload payload, {
    ProfilePhotoSelection? photo,
    Map<String, dynamic>? preferences,
  }) async {
    final fields = buildProfileMultipartFieldsFromPayload(
      payload,
      preferences: preferences ?? payload.preferences,
      hasSelectedPhoto: photo != null,
    );
    final files = photo != null
        ? [
            MultipartUploadFile(
              field: 'photo',
              bytes: photo.bytes,
              filename: photo.filename,
              mimeType: photo.mimeType,
            ),
          ]
        : const <MultipartUploadFile>[];
    final res = await ApiClient.putMultipart(
      Env.profilePath,
      includeAuth: true,
      fields: fields,
      files: files,
    );
    return UserProfile.fromJson(res);
  }

  static Future<UserProfile> create(
    UserProfileUpdatePayload payload, {
    ProfilePhotoSelection? photo,
    Map<String, dynamic>? preferences,
  }) async {
    final fields = buildProfileMultipartFieldsFromPayload(
      payload,
      preferences: preferences ?? payload.preferences,
      hasSelectedPhoto: photo != null,
    );
    final files = photo != null
        ? [
            MultipartUploadFile(
              field: 'photo',
              bytes: photo.bytes,
              filename: photo.filename,
              mimeType: photo.mimeType,
            ),
          ]
        : const <MultipartUploadFile>[];
    final res = await ApiClient.postMultipart(
      Env.profilePath,
      includeAuth: true,
      fields: fields,
      files: files,
    );
    return UserProfile.fromJson(res);
  }
}

class ContactRepository {
  ContactRepository._();

  static Future<ContactMessageResult> submit(
    ContactMessageCreatePayload payload,
  ) async {
    final res = await ApiClient.post(
      Env.contactUsPath,
      includeAuth: true,
      body: payload.toJson(),
    );
    return ContactMessageResult.fromJson(res);
  }
}

class AdsRepository {
  AdsRepository._();

  static Future<PublicAdsConfig> getConfig() async {
    final res = await ApiClient.get(
      Env.adsPath,
      includeAuth: true,
    );
    return PublicAdsConfig.fromJson(res);
  }

  static Future<UserAdPreference> getPreference() async {
    final res = await ApiClient.get(
      '${Env.adsPath}/preference',
      includeAuth: true,
      deduplicate: false,
    );
    return UserAdPreference.fromJson(res);
  }

  static Future<UserAdPreference> updatePreference({
    required bool userAdsEnabled,
  }) async {
    final res = await ApiClient.put(
      '${Env.adsPath}/preference',
      includeAuth: true,
      body: {'user_ads_enabled': userAdsEnabled},
    );
    return UserAdPreference.fromJson(res);
  }
}

class MemoryRepository {
  MemoryRepository._();

  static Object? _ensureMemoryOk(Object? raw, String fallbackPrefix) {
    final map = asMap(raw);
    final statusStr = (toStr(map?['status']) ?? '').trim().toLowerCase();
    final codeNum = toInt(map?['code']) ?? 0;
    if (statusStr == 'error' || (codeNum != 0 && codeNum != 200)) {
      final msg = toStr(map?['message'] ?? map?['detail'])?.trim();
      final resolved =
          (msg != null && msg.isNotEmpty) ? msg : fallbackPrefix;
      final isAuthErr = RegExp(
        r'auth|sign in|login|token|unauthori',
        caseSensitive: false,
      ).hasMatch(resolved);
      throw ApiException(
        message: resolved,
        statusCode: isAuthErr ? 401 : (codeNum != 0 ? codeNum : null),
      );
    }
    return raw;
  }

  static Future<MemorySettings> getSettings() async {
    final res = await ApiClient.get(
      '${Env.memoryPath}/settings',
      includeAuth: true,
      deduplicate: false,
    );
    final ok = _ensureMemoryOk(res, 'Failed to load personalization settings');
    return MemorySettings.fromJson(ok);
  }

  static Future<MemorySettings> updateSettings(MemorySettings settings) async {
    final req = buildMemorySettingsRequest(settings);
    final res = await ApiClient.put(
      '${Env.memoryPath}/settings',
      query: req.query,
      body: req.body,
      includeAuth: true,
    );
    final ok = _ensureMemoryOk(res, 'Failed to update personalization settings');
    final map = asMap(ok);
    final dataMap = asMap(map?['data']);
    if (dataMap != null &&
        (dataMap.containsKey('memory_enabled') ||
            dataMap.containsKey('retain_days'))) {
      return MemorySettings.fromJson(ok);
    }
    return settings.copyWith(
      personalizationStrength:
          req.query['personalization_strength'] as double,
      retainDays: req.query['retain_days'] as int,
      explicitInterests: List<String>.from(
        req.body['explicit_interests'] as List,
      ),
      blockedTopics: List<String>.from(
        req.body['blocked_topics'] as List,
      ),
    );
  }

  static Future<MemoryProfile> getProfile() async {
    final res = await ApiClient.get(
      '${Env.memoryPath}/profile',
      includeAuth: true,
      deduplicate: false,
    );
    final ok = _ensureMemoryOk(res, 'Failed to load learned profile');
    return MemoryProfile.fromJson(ok);
  }

  static Future<String> resetProfile() async {
    final res = await ApiClient.delete(
      '${Env.memoryPath}/profile',
      includeAuth: true,
    );
    final ok = _ensureMemoryOk(res, 'Failed to reset learned profile');
    final map = asMap(ok);
    final dataMap = asMap(map?['data']);
    final msg = toStr(dataMap?['message'] ?? map?['message'])?.trim();
    if (msg != null && msg.isNotEmpty) return msg;
    return 'Memory profile reset successfully';
  }

  static Future<MemoryStats> getStats() async {
    final res = await ApiClient.get(
      '${Env.memoryPath}/stats',
      includeAuth: true,
      deduplicate: false,
    );
    final ok = _ensureMemoryOk(res, 'Failed to load memory statistics');
    return MemoryStats.fromJson(ok);
  }
}

class UserPromptsRepository {
  UserPromptsRepository._();

  static const int maxPromptLength = 2000;

  static Object? _ensureEnvelopeOk(Object? raw, String fallbackPrefix) {
    final map = asMap(raw);
    final statusStr = (toStr(map?['status']) ?? '').trim().toLowerCase();
    final codeNum = toInt(map?['code']) ?? 0;
    if (statusStr == 'error' ||
        (codeNum != 0 && (codeNum < 200 || codeNum >= 300))) {
      final msg = toStr(map?['message'] ?? map?['detail'])?.trim();
      final resolved =
          (msg != null && msg.isNotEmpty) ? msg : fallbackPrefix;
      final isAuthErr = RegExp(
        r'auth|sign in|login|token|unauthori',
        caseSensitive: false,
      ).hasMatch(resolved);
      throw ApiException(
        message: resolved,
        statusCode: isAuthErr ? 401 : (codeNum != 0 ? codeNum : null),
      );
    }
    return raw;
  }

  static String _validatePromptText(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      throw const ApiException(
        message: 'Prompt cannot be empty.',
        statusCode: 400,
      );
    }
    if (trimmed.length > maxPromptLength) {
      throw const ApiException(
        message: 'Prompt must be $maxPromptLength characters or fewer.',
        statusCode: 400,
      );
    }
    return trimmed;
  }

  static Future<UserPromptListData> list() async {
    final res = await ApiClient.get(
      Env.userPromptsPath,
      includeAuth: true,
      deduplicate: false,
    );
    final ok = _ensureEnvelopeOk(res, 'Failed to load assistant prompts');
    return UserPromptListData.fromJson(ok);
  }

  static Future<UserPromptListData> batchUpsert(
    List<UserPromptSlotUpsertPayload> items,
  ) async {
    if (items.isEmpty || items.length > 4) {
      throw const ApiException(
        message: 'Provide between 1 and 4 time-of-day prompts to save.',
        statusCode: 400,
      );
    }
    final normalized = items.map((entry) {
      return {
        'time_of_day': entry.timeOfDay.key,
        'prompt': _validatePromptText(entry.prompt),
        'is_active': entry.isActive,
      };
    }).toList();
    final res = await ApiClient.put(
      Env.userPromptsPath,
      includeAuth: true,
      body: {'items': normalized},
    );
    final ok = _ensureEnvelopeOk(res, 'Failed to save assistant prompts');
    return UserPromptListData.fromJson(ok);
  }

  static Future<CurrentUserPromptData> getCurrent({String? timezone}) async {
    final tz = timezone?.trim();
    final res = await ApiClient.get(
      '${Env.userPromptsPath}/current',
      query: (tz != null && tz.isNotEmpty) ? {'timezone': tz} : null,
      includeAuth: true,
      deduplicate: false,
    );
    final ok =
        _ensureEnvelopeOk(res, 'Failed to load current assistant prompt');
    return CurrentUserPromptData.fromJson(ok);
  }

  static Future<UserPromptItem?> getBySlot(TimeOfDaySlot slot) async {
    try {
      final res = await ApiClient.get(
        '${Env.userPromptsPath}/${slot.key}',
        includeAuth: true,
        deduplicate: false,
      );
      final ok = _ensureEnvelopeOk(res, 'Failed to load assistant prompt');
      return UserPromptItem.tryFromJson(ok);
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  static Future<UserPromptItem> upsert(
    TimeOfDaySlot slot, {
    required String prompt,
    bool isActive = true,
  }) async {
    final validPrompt = _validatePromptText(prompt);
    final res = await ApiClient.put(
      '${Env.userPromptsPath}/${slot.key}',
      includeAuth: true,
      body: {
        'prompt': validPrompt,
        'is_active': isActive,
      },
    );
    final ok = _ensureEnvelopeOk(res, 'Failed to save assistant prompt');
    final parsed = UserPromptItem.tryFromJson(ok);
    if (parsed == null) {
      throw const ApiException(
        message: 'Invalid response when saving assistant prompt',
      );
    }
    return parsed;
  }

  static Future<String> remove(TimeOfDaySlot slot) async {
    final res = await ApiClient.delete(
      '${Env.userPromptsPath}/${slot.key}',
      includeAuth: true,
    );
    final ok = _ensureEnvelopeOk(res, 'Failed to delete assistant prompt');
    final map = asMap(ok);
    final dataMap = asMap(map?['data']);
    final msg = toStr(dataMap?['message'] ?? map?['message'])?.trim();
    if (msg != null && msg.isNotEmpty) return msg;
    return 'Assistant prompt deleted.';
  }
}

class BotRepository {
  BotRepository._();

  static Future<BotStatusData> getStatus() async {
    final res = await ApiClient.getBotEndpoint(
      Env.botStatusPath,
      allowAnonymous: true,
    );
    final ok = UserPromptsRepository._ensureEnvelopeOk(
      res,
      'Failed to check Telegram bot status',
    );
    return BotStatusData.fromJson(ok);
  }

  static Future<BotJoinData> join() async {
    final res = await ApiClient.getBotEndpoint(
      Env.botJoinPath,
      captureRedirect: true,
    );
    final ok = UserPromptsRepository._ensureEnvelopeOk(
      res,
      'Failed to start Telegram bot join',
    );
    return BotJoinData.fromJson(ok);
  }

  static Future<BotLeaveData> leave() async {
    final res = await ApiClient.getBotEndpoint(Env.botLeavePath);
    final ok = UserPromptsRepository._ensureEnvelopeOk(
      res,
      'Failed to leave Telegram bot',
    );
    return BotLeaveData.fromJson(ok);
  }
}

class MarketsRepository {
  MarketsRepository._();

  static Future<List<GoldPriceItem>> goldLatest({
    GoldMarketScope? market,
    String? sourceName,
    String? purity,
  }) async {
    final query = <String, Object?>{};
    if (market != null && market != GoldMarketScope.all) {
      query['market'] = market.key;
    }
    if (sourceName != null && sourceName.trim().isNotEmpty) {
      query['source_name'] = sourceName.trim();
    }
    if (purity != null && purity.trim().isNotEmpty) {
      query['purity'] = purity.trim();
    }
    final res = await ApiClient.get(
      '${Env.goldPath}/latest',
      query: query.isEmpty ? null : query,
      includeAuth: false,
      deduplicate: true,
    );
    return parseGoldPriceList(res);
  }

  static Future<List<GoldPriceItem>> goldHistory({
    GoldMarketScope? market,
    String? sourceName,
    String? purity,
    String? unit,
    int hours = 72,
    int limit = 200,
  }) async {
    final query = <String, Object?>{
      'hours': hours,
      'limit': limit,
    };
    if (market != null && market != GoldMarketScope.all) {
      query['market'] = market.key;
    }
    if (sourceName != null && sourceName.trim().isNotEmpty) {
      query['source_name'] = sourceName.trim();
    }
    if (purity != null && purity.trim().isNotEmpty) {
      query['purity'] = purity.trim();
    }
    if (unit != null && unit.trim().isNotEmpty) {
      query['unit'] = unit.trim();
    }
    final res = await ApiClient.get(
      '${Env.goldPath}/history',
      query: query,
      includeAuth: false,
      deduplicate: true,
    );
    return parseGoldPriceList(res);
  }

  static Future<List<MarketNewsArticle>> goldNews({
    int hours = 72,
    int limit = 20,
  }) async {
    final res = await ApiClient.get(
      '${Env.goldPath}/news',
      query: {'hours': hours, 'limit': limit},
      includeAuth: false,
      deduplicate: true,
    );
    return parseMarketNewsList(res, MarketKind.gold);
  }

  static Future<List<CryptoPriceItem>> cryptoLatest({
    String? sourceName,
    String? symbol,
  }) async {
    final query = <String, Object?>{};
    if (sourceName != null && sourceName.trim().isNotEmpty) {
      query['source_name'] = sourceName.trim();
    }
    if (symbol != null && symbol.trim().isNotEmpty) {
      query['symbol'] = symbol.trim().toUpperCase();
    }
    final res = await ApiClient.get(
      '${Env.cryptoPath}/latest',
      query: query.isEmpty ? null : query,
      includeAuth: false,
      deduplicate: true,
    );
    return parseCryptoPriceList(res);
  }

  static Future<List<CryptoPriceItem>> cryptoHistory({
    String? sourceName,
    String? symbol,
    int hours = 72,
    int limit = 200,
  }) async {
    final query = <String, Object?>{
      'hours': hours,
      'limit': limit,
    };
    if (sourceName != null && sourceName.trim().isNotEmpty) {
      query['source_name'] = sourceName.trim();
    }
    if (symbol != null && symbol.trim().isNotEmpty) {
      query['symbol'] = symbol.trim().toUpperCase();
    }
    final res = await ApiClient.get(
      '${Env.cryptoPath}/history',
      query: query,
      includeAuth: false,
      deduplicate: true,
    );
    return parseCryptoPriceList(res);
  }

  static Future<List<MarketNewsArticle>> cryptoNews({
    MarketNewsLang lang = MarketNewsLang.all,
    int hours = 72,
    int limit = 20,
  }) async {
    final res = await ApiClient.get(
      '${Env.cryptoPath}/news',
      query: {'lang': lang.key, 'hours': hours, 'limit': limit},
      includeAuth: false,
      deduplicate: true,
    );
    return parseMarketNewsList(res, MarketKind.crypto);
  }

  static Future<List<ExchangeRateItem>> exchangeRatesLatest({
    String? sourceName,
    String? baseCurrency,
    String? targetCurrency,
  }) async {
    final query = <String, Object?>{};
    if (sourceName != null && sourceName.trim().isNotEmpty) {
      query['source_name'] = sourceName.trim();
    }
    if (baseCurrency != null && baseCurrency.trim().isNotEmpty) {
      query['base_currency'] = baseCurrency.trim().toUpperCase();
    }
    if (targetCurrency != null && targetCurrency.trim().isNotEmpty) {
      query['target_currency'] = targetCurrency.trim().toUpperCase();
    }
    final res = await ApiClient.get(
      '${Env.exchangeRatesPath}/latest',
      query: query.isEmpty ? null : query,
      includeAuth: false,
      deduplicate: true,
    );
    return parseExchangeRateList(res);
  }

  static Future<List<ExchangeRateItem>> exchangeRatesHistory({
    String? sourceName,
    String? baseCurrency,
    String? targetCurrency,
    int hours = 72,
    int limit = 200,
  }) async {
    final query = <String, Object?>{
      'hours': hours,
      'limit': limit,
    };
    if (sourceName != null && sourceName.trim().isNotEmpty) {
      query['source_name'] = sourceName.trim();
    }
    if (baseCurrency != null && baseCurrency.trim().isNotEmpty) {
      query['base_currency'] = baseCurrency.trim().toUpperCase();
    }
    if (targetCurrency != null && targetCurrency.trim().isNotEmpty) {
      query['target_currency'] = targetCurrency.trim().toUpperCase();
    }
    final res = await ApiClient.get(
      '${Env.exchangeRatesPath}/history',
      query: query,
      includeAuth: false,
      deduplicate: true,
    );
    return parseExchangeRateList(res);
  }

  static Future<List<MarketNewsArticle>> exchangeRatesNews({
    MarketNewsLang lang = MarketNewsLang.all,
    int hours = 72,
    int limit = 20,
  }) async {
    final res = await ApiClient.get(
      '${Env.exchangeRatesPath}/news',
      query: {'lang': lang.key, 'hours': hours, 'limit': limit},
      includeAuth: false,
      deduplicate: true,
    );
    return parseMarketNewsList(res, MarketKind.fx);
  }
}

