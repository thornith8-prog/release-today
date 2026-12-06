import '../core/env.dart';
import '../core/storage.dart';
import '../models/models.dart';
import '../utils/auth_flow_utils.dart';
import '../utils/profile_utils.dart';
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

  static Future<AuthActionResult> register({
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    final res = await ApiClient.post(
      Env.registerPath,
      includeAuth: false,
      body: {
        'email': email.trim(),
        'password': password,
        'confirm_password': confirmPassword,
      },
    );
    final map = asMap(res);
    final data = asMap(map?['data']);
    final userMap = asMap(data?['user'] ?? map?['user']);
    return AuthActionResult(
      message: toStr(map?['message'] ?? data?['message']) ??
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
        'otp': otp.trim(),
      },
    );
    final tokenResult = _parseTokenResponse(res);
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
    final map = asMap(res);
    return AuthActionResult(
      message: toStr(map?['message']) ?? 'Verification code resent.',
    );
  }

  static Future<AuthTokenResult> login({
    required String email,
    required String password,
  }) async {
    final res = await ApiClient.post(
      Env.loginPath,
      includeAuth: false,
      body: {
        'email': email.trim(),
        'password': password,
      },
    );
    final tokenResult = _parseTokenResponse(res);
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
    final root = asMap(res) ?? const <String, dynamic>{};
    final data = asMap(root['data']) ?? root;
    final userRaw = asMap(data['user']) ?? data;
    final mustChange = extractMustChangePassword(res);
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
    final tokenResult = _parseTokenResponse(res);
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
}

class NewsRepository {
  NewsRepository._();

  static Future<ArticlesResponse> latest({
    int page = 1,
    int limit = 10,
    bool explain = false,
  }) async {
    final safePage = page < 1 ? 1 : page;
    final res = await ApiClient.get(
      Env.latestPath,
      query: {
        'page': safePage,
        'limit': limit,
        'explain': explain,
      },
      includeAuth: true,
    );
    return ArticlesResponse.fromJson(res);
  }

  static Future<ArticlesResponse> search({
    required String query,
    int? topicId,
  }) async {
    final res = await ApiClient.get(
      Env.searchPath,
      query: {
        Env.searchParam: query.trim(),
        if (topicId != null) 'topic_id': topicId,
      },
      includeAuth: true,
      deduplicate: false,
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

  static Future<SettingItem?> fetchSettingBySlug(String slug) async {
    final cleanSlug = slug.trim().toLowerCase();
    try {
      final res = await ApiClient.get(
        '${Env.settingsPath}/$cleanSlug',
        includeAuth: false,
      );
      final item = SettingItem.fromJson(res);
      if (item.contentHtml.trim().isNotEmpty || item.title.trim().isNotEmpty) {
        await SettingsStorage.saveBySlug(cleanSlug, item);
        return item;
      }
    } catch (_) {}
    return SettingsStorage.getBySlug(cleanSlug);
  }

  static Future<void> syncAllSettings() async {
    const slugs = ['about-us', 'what-we-do', 'terms-conditions', 'privacy-policy'];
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

  static Future<PublicAdSlot?> getSlot(String slotKey) async {
    final res = await ApiClient.get(
      '${Env.adsPath}/slots/${Uri.encodeComponent(slotKey)}',
      includeAuth: true,
    );
    final map = asMap(res);
    if (map == null) return null;
    return PublicAdSlot.fromJson(map['data'] ?? map);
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
