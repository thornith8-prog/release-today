import 'package:flutter/foundation.dart' show kIsWeb;

class Env {
  Env._();

  static const String _defaultDirectApiUrl =
      'https://news-ai-d115c798.fastapicloud.dev';
  static const String _defaultShareUrl = 'https://www.releasetoday.online';
  static const String _defaultEdgeProxyApiUrl =
      'https://www.releasetoday.online/api';
  static const String _defaultTelegramBotUrl =
      'https://bot.releasetoday.online';

  static String _clean(String value, String fallback) {
    final trimmed = value.trim();
    return trimmed.isNotEmpty ? trimmed : fallback;
  }

  static String _stripTrailingSlash(String url) {
    return url.replaceAll(RegExp(r'/+$'), '');
  }

  static String _normalizeTelegramBotUrl(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'''^['"]|['"]$'''), '').trim();
    var candidate = cleaned.isNotEmpty ? cleaned : _defaultTelegramBotUrl;

    if (!RegExp(r'^https?://', caseSensitive: false).hasMatch(candidate)) {
      if (RegExp(r'^[a-z0-9.-]+\.[a-z]{2,}(?:/.*)?$', caseSensitive: false)
          .hasMatch(candidate)) {
        candidate = 'https://$candidate';
      } else {
        return _defaultTelegramBotUrl;
      }
    }

    final parsed = Uri.tryParse(_stripTrailingSlash(candidate));
    if (parsed == null ||
        (parsed.scheme != 'https' && parsed.scheme != 'http') ||
        parsed.host.isEmpty) {
      return _defaultTelegramBotUrl;
    }

    final cleanPath = _stripTrailingSlash(parsed.path)
        .replaceFirst(
          RegExp(r'/v1(?:/(?:status|join|leave))?$', caseSensitive: false),
          '',
        )
        .replaceFirst(
          RegExp(r'/api/bot(?:/(?:status|join|leave))?$', caseSensitive: false),
          '',
        )
        .replaceFirst(
          RegExp(r'/bot(?:/(?:status|join|leave))?$', caseSensitive: false),
          '',
        );
    final portPart = parsed.hasPort ? ':${parsed.port}' : '';
    return _stripTrailingSlash('${parsed.scheme}://${parsed.host}$portPart$cleanPath');
  }

  static String _normalizeBotPath(String raw, String action) {
    final fallback = '/v1/$action';
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return fallback;
    final withSlash = cleaned.startsWith('/') ? cleaned : '/$cleaned';
    final noTrailing = _stripTrailingSlash(withSlash);
    if (noTrailing.isEmpty || noTrailing == '/') return fallback;
    final lower = noTrailing.toLowerCase();
    if (lower == '/bot/$action' ||
        lower == '/api/bot/$action' ||
        lower == '/$action') {
      return fallback;
    }
    return noTrailing;
  }

  static String _resolveDefaultApiUrl() {
    const useProxyOverride = String.fromEnvironment(
      'USE_API_PROXY',
      defaultValue: '',
    );
    final normalizedOverride = useProxyOverride.trim().toLowerCase();
    if (normalizedOverride == 'false' || normalizedOverride == '0') {
      return _defaultDirectApiUrl;
    }
    if (normalizedOverride == 'true' || normalizedOverride == '1') {
      if (kIsWeb && Uri.base.scheme.startsWith('http')) {
        return '${Uri.base.origin}/api';
      }
      return _defaultEdgeProxyApiUrl;
    }

    if (kIsWeb) {
      final host = Uri.base.host.toLowerCase();
      if (host.endsWith('releasetoday.online') ||
          host.endsWith('.vercel.app') ||
          host.endsWith('.run.app')) {
        return '${Uri.base.origin}/api';
      }
      return _defaultDirectApiUrl;
    }

    // Native iOS/Android have no browser CORS restriction; call the API directly
    // to avoid the Vercel edge proxy's 30s maxDuration cap (HTTP 504 on AI search).
    return _defaultDirectApiUrl;
  }

  static final String apiUrl = _stripTrailingSlash(
    _clean(
      const String.fromEnvironment('NEWS_API_URL', defaultValue: ''),
      _resolveDefaultApiUrl(),
    ),
  );

  static final String shareBaseUrl = _stripTrailingSlash(
    _clean(
      const String.fromEnvironment('SHARE_BASE_URL', defaultValue: ''),
      _defaultShareUrl,
    ),
  );

  static final String gaMeasurementId = _clean(
    const String.fromEnvironment('GA_MEASUREMENT_ID', defaultValue: ''),
    'G-TR6NPLTXQV',
  );

  static final String telegramBotUrl = _normalizeTelegramBotUrl(
    const String.fromEnvironment(
      'TELEGRAM_BOT_API_URL',
      defaultValue: String.fromEnvironment(
        'TELEGRAM_BOT_URL',
        defaultValue: _defaultTelegramBotUrl,
      ),
    ),
  );

  static final String botStatusPath = _normalizeBotPath(
    const String.fromEnvironment('TELEGRAM_BOT_STATUS_PATH', defaultValue: ''),
    'status',
  );

  static final String botJoinPath = _normalizeBotPath(
    const String.fromEnvironment('TELEGRAM_BOT_JOIN_PATH', defaultValue: ''),
    'join',
  );

  static final String botLeavePath = _normalizeBotPath(
    const String.fromEnvironment('TELEGRAM_BOT_LEAVE_PATH', defaultValue: ''),
    'leave',
  );

  static final String latestPath = _clean(
    const String.fromEnvironment('NEWS_API_LATEST_PATH', defaultValue: ''),
    '/recommendations/',
  );

  static final String partnersPath = _clean(
    const String.fromEnvironment('NEWS_API_PARTNERS_PATH', defaultValue: ''),
    '/partners',
  );

  static final String searchPath = _clean(
    const String.fromEnvironment('NEWS_API_SEARCH_PATH', defaultValue: ''),
    '/search/',
  );

  static final String searchParam = _clean(
    const String.fromEnvironment('NEWS_API_SEARCH_PARAM', defaultValue: ''),
    'q',
  );

  static final String registerPath = _clean(
    const String.fromEnvironment('NEWS_API_REGISTER_PATH', defaultValue: ''),
    '/auth/register',
  );

  static final String verifyEmailPath = _clean(
    const String.fromEnvironment(
      'NEWS_API_VERIFY_EMAIL_PATH',
      defaultValue: '',
    ),
    '/auth/verify-email',
  );

  static final String resendOtpPath = _clean(
    const String.fromEnvironment('NEWS_API_RESEND_OTP_PATH', defaultValue: ''),
    '/auth/resend-otp',
  );

  static final String loginPath = _clean(
    const String.fromEnvironment('NEWS_API_LOGIN_PATH', defaultValue: ''),
    '/auth/login',
  );

  static final String refreshPath = _clean(
    const String.fromEnvironment('NEWS_API_REFRESH_PATH', defaultValue: ''),
    '/auth/refresh',
  );

  static final String authMePath = _clean(
    const String.fromEnvironment('NEWS_API_AUTH_ME_PATH', defaultValue: ''),
    '/auth/me',
  );

  static final String deleteAccountPath = _clean(
    const String.fromEnvironment(
      'NEWS_API_AUTH_ACCOUNT_PATH',
      defaultValue: '',
    ),
    '/auth/account',
  );

  static final String setNewPasswordPath = _clean(
    const String.fromEnvironment(
      'NEWS_API_SET_NEW_PASSWORD_PATH',
      defaultValue: '',
    ),
    '/auth/set-new-password',
  );

  static final String googleLoginPath = _clean(
    const String.fromEnvironment(
      'NEWS_API_GOOGLE_LOGIN_PATH',
      defaultValue: '',
    ),
    '/auth/google/login',
  );

  static final String linkedinLoginPath = _clean(
    const String.fromEnvironment(
      'NEWS_API_LINKEDIN_LOGIN_PATH',
      defaultValue: '',
    ),
    '/auth/linkedin/login',
  );

  static final String telegramLoginPath = _clean(
    const String.fromEnvironment(
      'NEWS_API_TELEGRAM_LOGIN_PATH',
      defaultValue: '',
    ),
    '/auth/telegram/login',
  );

  static final String googleCallbackPath = _clean(
    const String.fromEnvironment(
      'NEWS_API_GOOGLE_CALLBACK_PATH',
      defaultValue: '',
    ),
    '/auth/google/callback',
  );

  static final String linkedinCallbackPath = _clean(
    const String.fromEnvironment(
      'NEWS_API_LINKEDIN_CALLBACK_PATH',
      defaultValue: '',
    ),
    '/auth/linkedin/callback',
  );

  static final String telegramCallbackPath = _clean(
    const String.fromEnvironment(
      'NEWS_API_TELEGRAM_CALLBACK_PATH',
      defaultValue: '',
    ),
    '/auth/telegram/callback',
  );

  static final String telegramBotUsername = _clean(
    const String.fromEnvironment(
      'TELEGRAM_BOT_USERNAME',
      defaultValue: '',
    ),
    'releasetoday_bot',
  );

  static final String telegramBotId = _clean(
    const String.fromEnvironment(
      'TELEGRAM_BOT_ID',
      defaultValue: '',
    ),
    '9114263737',
  );

  static final String topicsPath = _clean(
    const String.fromEnvironment('NEWS_API_TOPICS_PATH', defaultValue: ''),
    '/search-topic/topics',
  );

  static final String settingsPath = _clean(
    const String.fromEnvironment('NEWS_API_SETTINGS_PATH', defaultValue: ''),
    '/settings',
  );

  static final String profilePath = _clean(
    const String.fromEnvironment('NEWS_API_PROFILE_PATH', defaultValue: ''),
    '/profile',
  );

  static final String contactUsPath = _clean(
    const String.fromEnvironment('NEWS_API_CONTACT_US_PATH', defaultValue: ''),
    '/contact-us',
  );

  static final String adsPath = _clean(
    const String.fromEnvironment('NEWS_API_ADS_PATH', defaultValue: ''),
    '/ads',
  );

  static final String articlesPath = _clean(
    const String.fromEnvironment('NEWS_API_ARTICLES_PATH', defaultValue: ''),
    '/articles',
  );

  static final String memoryPath = _clean(
    const String.fromEnvironment('NEWS_API_MEMORY_PATH', defaultValue: ''),
    '/memory',
  );

  static final String userPromptsPath = _clean(
    const String.fromEnvironment(
      'NEWS_API_USER_PROMPTS_PATH',
      defaultValue: '',
    ),
    '/user-prompts',
  );

  static final String goldPath = _clean(
    const String.fromEnvironment('NEWS_API_GOLD_PATH', defaultValue: ''),
    '/gold',
  );

  static final String cryptoPath = _clean(
    const String.fromEnvironment('NEWS_API_CRYPTO_PATH', defaultValue: ''),
    '/crypto',
  );

  static final String exchangeRatesPath = _clean(
    const String.fromEnvironment(
      'NEWS_API_EXCHANGE_RATES_PATH',
      defaultValue: '',
    ),
    '/exchange-rates',
  );

  static final String telegramUrl = _clean(
    const String.fromEnvironment('CONTACT_TELEGRAM_URL', defaultValue: ''),
    'https://t.me/releasetodays',
  );

  static final String facebookUrl = _clean(
    const String.fromEnvironment('CONTACT_FACEBOOK_URL', defaultValue: ''),
    'https://web.facebook.com/releasetoday',
  );

  static final String linkedinUrl = _clean(
    const String.fromEnvironment('CONTACT_LINKEDIN_URL', defaultValue: ''),
    'https://www.linkedin.com/company/releasetoday',
  );

  static final String khmerTtsUrl = _stripTrailingSlash(
    _clean(
      const String.fromEnvironment('KHMER_TTS_URL', defaultValue: ''),
      '$shareBaseUrl/api/khmer-tts',
    ),
  );

  static const Duration khmerTtsTimeout = Duration(seconds: 30);

  static final String meetingApiUrl = _stripTrailingSlash(
    _clean(
      const String.fromEnvironment('MEETING_API_URL', defaultValue: ''),
      '$shareBaseUrl/api/meeting',
    ),
  );

  static final String meetingSummaryApiUrl = _stripTrailingSlash(
    _clean(
      const String.fromEnvironment('MEETING_SUMMARY_API_URL', defaultValue: ''),
      '$shareBaseUrl/api/meeting-summary',
    ),
  );

  static const Duration meetingTimeout = Duration(seconds: 120);
  static const Duration meetingSummaryTimeout = Duration(seconds: 60);

  static final Duration timeout = Duration(
    seconds: _parseTimeoutSeconds(
      const String.fromEnvironment('NEWS_API_TIMEOUT', defaultValue: '30'),
    ),
  );

  static int _parseTimeoutSeconds(String raw) {
    final parsed = int.tryParse(raw.trim());
    if (parsed == null || parsed <= 0) return 30;
    return parsed.clamp(5, 60);
  }
}
