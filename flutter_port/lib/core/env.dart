class Env {
  Env._();

  static const String _defaultApiUrl =
      'https://news-ai-d115c798.fastapicloud.dev';
  static const String _defaultShareUrl = 'https://www.releasetoday.online';

  static String _clean(String value, String fallback) {
    final trimmed = value.trim();
    return trimmed.isNotEmpty ? trimmed : fallback;
  }

  static String _stripTrailingSlash(String url) {
    return url.replaceAll(RegExp(r'/+$'), '');
  }

  static final String apiUrl = _stripTrailingSlash(
    _clean(
      const String.fromEnvironment('NEWS_API_URL', defaultValue: ''),
      _defaultApiUrl,
    ),
  );

  static final String shareBaseUrl = _stripTrailingSlash(
    _clean(
      const String.fromEnvironment('SHARE_BASE_URL', defaultValue: ''),
      _defaultShareUrl,
    ),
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

  static final String setNewPasswordPath = _clean(
    const String.fromEnvironment(
      'NEWS_API_SET_NEW_PASSWORD_PATH',
      defaultValue: '',
    ),
    '/auth/set-new-password',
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

  static final String telegramUrl = _clean(
    const String.fromEnvironment('CONTACT_TELEGRAM_URL', defaultValue: ''),
    'https://t.me/releasetodays',
  );

  static final String facebookUrl = _clean(
    const String.fromEnvironment('CONTACT_FACEBOOK_URL', defaultValue: ''),
    'https://t.me/releasetodays',
  );

  static final String linkedinUrl = _clean(
    const String.fromEnvironment('CONTACT_LINKEDIN_URL', defaultValue: ''),
    'https://t.me/releasetodays',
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
