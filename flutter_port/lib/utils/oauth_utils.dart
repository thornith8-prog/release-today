import 'dart:convert';
import 'dart:math';

enum OAuthProvider { google, linkedin, telegram }

extension OAuthProviderX on OAuthProvider {
  String get key {
    switch (this) {
      case OAuthProvider.google:
        return 'google';
      case OAuthProvider.linkedin:
        return 'linkedin';
      case OAuthProvider.telegram:
        return 'telegram';
    }
  }

  static OAuthProvider? fromKey(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    if (normalized == 'google') return OAuthProvider.google;
    if (normalized == 'linkedin') return OAuthProvider.linkedin;
    if (normalized == 'telegram') return OAuthProvider.telegram;
    return null;
  }
}

class PendingOAuthRequest {
  const PendingOAuthRequest({
    required this.provider,
    required this.state,
    required this.redirectUri,
    required this.createdAtMs,
  });

  final OAuthProvider provider;
  final String state;
  final String redirectUri;
  final int createdAtMs;

  Map<String, dynamic> toJson() => {
        'provider': provider.key,
        'state': state,
        'redirectUri': redirectUri,
        'createdAt': createdAtMs,
      };

  static PendingOAuthRequest? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final provider = OAuthProviderX.fromKey(raw['provider']?.toString());
    final state = raw['state']?.toString().trim() ?? '';
    final redirectUri = raw['redirectUri']?.toString().trim() ?? '';
    final createdAtRaw = raw['createdAt'];
    final createdAtMs = createdAtRaw is int
        ? createdAtRaw
        : int.tryParse(createdAtRaw?.toString() ?? '');
    if (provider == null ||
        state.isEmpty ||
        redirectUri.isEmpty ||
        createdAtMs == null) {
      return null;
    }
    return PendingOAuthRequest(
      provider: provider,
      state: state,
      redirectUri: redirectUri,
      createdAtMs: createdAtMs,
    );
  }
}

const int kPendingOAuthTtlMs = 15 * 60 * 1000;

String _randomHex([int byteLength = 16]) {
  final rng = Random.secure();
  final buffer = StringBuffer();
  for (var i = 0; i < byteLength; i++) {
    buffer.write(rng.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}

const String kMobileAppAuthScheme = 'releasetoday';

String createClientOAuthState(
  OAuthProvider provider, {
  bool mobileApp = false,
}) {
  final String prefix;
  switch (provider) {
    case OAuthProvider.telegram:
      prefix = mobileApp ? 'rt_telegram_app_' : 'rt_telegram_';
      break;
    case OAuthProvider.linkedin:
      prefix = mobileApp ? 'rt_linkedin_app_' : 'rt_linkedin_';
      break;
    case OAuthProvider.google:
      prefix = mobileApp ? 'rt_google_app_' : 'rt_google_';
      break;
  }
  return '$prefix${_randomHex(16)}';
}

bool isMobileAppOAuthState(String? state) {
  if (state == null || state.isEmpty) return false;
  return state.startsWith('rt_google_app_') ||
      state.startsWith('rt_linkedin_app_') ||
      state.startsWith('rt_telegram_app_');
}

OAuthProvider? parseOAuthProviderFromState(String? state) {
  if (state == null || state.isEmpty) return null;
  if (state.startsWith('rt_google_')) return OAuthProvider.google;
  if (state.startsWith('rt_linkedin_')) return OAuthProvider.linkedin;
  if (state.startsWith('rt_telegram_')) return OAuthProvider.telegram;
  return null;
}

bool isAuthCallbackUri(Uri uri) {
  final scheme = uri.scheme.toLowerCase();
  final rawPath = uri.path.toLowerCase();
  final combinedPath =
      scheme == kMobileAppAuthScheme ? '/${uri.host.toLowerCase()}$rawPath' : rawPath;
  final isCallbackPath =
      combinedPath == '/auth/callback' ||
      combinedPath == '/auth/callback/' ||
      combinedPath == '/auth/telegram/callback' ||
      combinedPath == '/auth/telegram/callback/' ||
      combinedPath == '/auth/google/callback' ||
      combinedPath == '/auth/google/callback/' ||
      combinedPath == '/auth/linkedin/callback' ||
      combinedPath == '/auth/linkedin/callback/';
  if (isCallbackPath) return true;

  final params = uri.queryParameters;
  if (params.containsKey('code') &&
      parseOAuthProviderFromState(params['state']) != null) {
    return true;
  }
  if (params.containsKey('error') &&
      parseOAuthProviderFromState(params['state']) != null) {
    return true;
  }
  if (parseTelegramAuthResultFromUri(uri) != null) {
    return true;
  }
  return false;
}

Uri buildOAuthRedirectEndpointUri({
  required String baseUrl,
  required String path,
  required String redirectUri,
  required String state,
}) {
  final cleanBase = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
  final cleanPath = path.trim().startsWith('/') ? path.trim() : '/${path.trim()}';
  final base = Uri.parse('$cleanBase$cleanPath');
  return base.replace(
    queryParameters: {
      ...base.queryParameters,
      'redirect': 'true',
      'redirect_uri': redirectUri.trim(),
      'state': state.trim(),
    },
  );
}

bool isAllowedAuthRedirectUrl(String rawUrl) {
  final trimmed = rawUrl.trim();
  if (trimmed.isEmpty) return false;
  final parsed = Uri.tryParse(trimmed);
  if (parsed == null || parsed.scheme.toLowerCase() != 'https') {
    return false;
  }
  if (parsed.userInfo.isNotEmpty) return false;
  final host = parsed.host.toLowerCase();
  if (host.isEmpty ||
      host == 'localhost' ||
      host == '127.0.0.1' ||
      host == '0.0.0.0' ||
      host == '::1' ||
      host == '[::1]' ||
      host.startsWith('10.') ||
      host.startsWith('192.168.') ||
      host.startsWith('169.254.') ||
      host.startsWith('fc') ||
      host.startsWith('fd') ||
      host.startsWith('fe80:')) {
    return false;
  }
  final rfc172 = RegExp(r'^172\.(\d{1,3})\.').firstMatch(host);
  if (rfc172 != null) {
    final octet = int.tryParse(rfc172.group(1) ?? '');
    if (octet != null && octet >= 16 && octet <= 31) {
      return false;
    }
  }
  return true;
}

bool isPendingOAuthFresh(
  PendingOAuthRequest? pending, {
  int? nowMs,
  int ttlMs = kPendingOAuthTtlMs,
}) {
  if (pending == null) return false;
  if (pending.state.isEmpty || pending.redirectUri.isEmpty) return false;
  final current = nowMs ?? DateTime.now().millisecondsSinceEpoch;
  final age = current - pending.createdAtMs;
  return age >= 0 && age <= ttlMs;
}

class OAuthCallbackValidationResult {
  const OAuthCallbackValidationResult.success({
    required this.provider,
    required this.code,
    required this.redirectUri,
  })  : ok = true,
        error = null;

  const OAuthCallbackValidationResult.failure(String this.error)
      : ok = false,
        provider = null,
        code = null,
        redirectUri = null;

  final bool ok;
  final OAuthProvider? provider;
  final String? code;
  final String? redirectUri;
  final String? error;
}

OAuthCallbackValidationResult validateOAuthCallbackInput({
  String? code,
  String? state,
  String? error,
  String? errorDescription,
  PendingOAuthRequest? pending,
  int? nowMs,
}) {
  final err = error?.trim() ?? '';
  final errDesc = errorDescription?.trim() ?? '';
  if (err.isNotEmpty) {
    return OAuthCallbackValidationResult.failure(
      err == 'access_denied'
          ? 'Sign-in was cancelled before completion.'
          : (errDesc.isNotEmpty ? errDesc : err),
    );
  }

  final rawCode = code ?? '';
  final cleanState = state?.trim() ?? '';
  if (rawCode.trim().isEmpty || cleanState.isEmpty) {
    return const OAuthCallbackValidationResult.failure(
      'Missing authorization code or state parameter.',
    );
  }

  if (!isPendingOAuthFresh(pending, nowMs: nowMs)) {
    return const OAuthCallbackValidationResult.failure(
      'Authentication session expired. Please try again.',
    );
  }

  final pendingProvider = pending!.provider;
  if (pendingProvider != OAuthProvider.google &&
      pendingProvider != OAuthProvider.linkedin) {
    return const OAuthCallbackValidationResult.failure(
      'Invalid OAuth provider for authorization code login.',
    );
  }

  if (pending.state != cleanState) {
    return const OAuthCallbackValidationResult.failure(
      'OAuth state mismatch. Please retry signing in.',
    );
  }

  return OAuthCallbackValidationResult.success(
    provider: pendingProvider,
    code: rawCode,
    redirectUri: pending.redirectUri,
  );
}

class TelegramWidgetUser {
  const TelegramWidgetUser({
    required this.id,
    this.firstName,
    this.lastName,
    this.username,
    this.photoUrl,
    required this.authDate,
    required this.hash,
  });

  final int id;
  final String? firstName;
  final String? lastName;
  final String? username;
  final String? photoUrl;
  final int authDate;
  final String hash;

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'id': id,
      'auth_date': authDate,
      'hash': hash,
    };
    if (firstName != null && firstName!.isNotEmpty) {
      map['first_name'] = firstName;
    }
    if (lastName != null && lastName!.isNotEmpty) {
      map['last_name'] = lastName;
    }
    if (username != null && username!.isNotEmpty) {
      map['username'] = username;
    }
    if (photoUrl != null && photoUrl!.isNotEmpty) {
      map['photo_url'] = photoUrl;
    }
    return map;
  }
}

String? _readOptionalWidgetText(Object? raw) {
  if (raw == null) return null;
  final text = raw.toString();
  return text.isNotEmpty ? text : null;
}

int? _parsePositiveInt(Object? raw) {
  if (raw is int) return raw > 0 ? raw : null;
  if (raw is num) {
    final val = raw.toInt();
    return val > 0 ? val : null;
  }
  final parsed = int.tryParse(raw?.toString().trim() ?? '');
  if (parsed == null || parsed <= 0) return null;
  return parsed;
}

TelegramWidgetUser? normalizeTelegramWidgetPayload(Object? raw) {
  if (raw is! Map) return null;
  final id = _parsePositiveInt(raw['id']);
  final authDate = _parsePositiveInt(raw['auth_date']);
  final hash = raw['hash']?.toString().trim() ?? '';
  if (id == null || authDate == null || hash.isEmpty) return null;

  return TelegramWidgetUser(
    id: id,
    firstName: _readOptionalWidgetText(raw['first_name']),
    lastName: _readOptionalWidgetText(raw['last_name']),
    username: _readOptionalWidgetText(raw['username']),
    photoUrl: _readOptionalWidgetText(raw['photo_url']),
    authDate: authDate,
    hash: hash,
  );
}

TelegramWidgetUser? parseTelegramWidgetFromQueryParams(
  Map<String, String> params,
) {
  final id = params['id'];
  final authDate = params['auth_date'];
  final hash = params['hash'];
  if (id == null || authDate == null || hash == null) return null;
  return normalizeTelegramWidgetPayload({
    'id': id,
    'first_name': params['first_name'],
    'last_name': params['last_name'],
    'username': params['username'],
    'photo_url': params['photo_url'],
    'auth_date': authDate,
    'hash': hash,
  });
}

TelegramWidgetUser? parseTelegramAuthResultFromUri(Uri uri) {
  final fromQuery = parseTelegramWidgetFromQueryParams(uri.queryParameters);
  if (fromQuery != null) return fromQuery;

  String? token = uri.queryParameters['tgAuthResult'];
  if ((token == null || token.isEmpty) && uri.fragment.isNotEmpty) {
    try {
      final fragParams = Uri.splitQueryString(uri.fragment);
      token = fragParams['tgAuthResult'];
    } catch (_) {
      // Ignore malformed fragment and fall back to regex below.
    }
  }
  if (token == null || token.isEmpty) {
    final full = uri.toString();
    final match =
        RegExp(r'[#?&]tgAuthResult=([A-Za-z0-9\-_=%+/]+)').firstMatch(full);
    final rawMatch = match?.group(1);
    if (rawMatch != null && rawMatch.isNotEmpty) {
      try {
        token = Uri.decodeQueryComponent(rawMatch);
      } catch (_) {
        token = rawMatch;
      }
    }
  }
  if (token == null || token.isEmpty) return null;
  try {
    final normalized = token
        .replaceAll(RegExp(r'\s+'), '')
        .replaceAll('+', '-')
        .replaceAll('/', '_');
    final padded = base64Url.normalize(normalized);
    final jsonStr = utf8.decode(base64Url.decode(padded));
    final decoded = jsonDecode(jsonStr);
    return normalizeTelegramWidgetPayload(decoded);
  } catch (_) {
    return null;
  }
}

Uri buildTelegramWidgetAuthUri({
  required String botId,
  required String origin,
  required String returnTo,
}) {
  return Uri.https('oauth.telegram.org', '/auth', {
    'bot_id': botId.trim(),
    'origin': origin.trim(),
    'request_access': 'write',
    'return_to': returnTo.trim(),
  });
}
