import 'dart:math';

enum OAuthProvider { google, telegram }

extension OAuthProviderX on OAuthProvider {
  String get key => this == OAuthProvider.telegram ? 'telegram' : 'google';

  static OAuthProvider? fromKey(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    if (normalized == 'google') return OAuthProvider.google;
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

String createClientOAuthState(OAuthProvider provider) {
  final prefix =
      provider == OAuthProvider.telegram ? 'rt_telegram_' : 'rt_google_';
  return '$prefix${_randomHex(16)}';
}

OAuthProvider? parseOAuthProviderFromState(String? state) {
  if (state == null || state.isEmpty) return null;
  if (state.startsWith('rt_google_')) return OAuthProvider.google;
  if (state.startsWith('rt_telegram_')) return OAuthProvider.telegram;
  return null;
}

bool isAllowedAuthRedirectUrl(String rawUrl) {
  final trimmed = rawUrl.trim();
  if (trimmed.isEmpty) return false;
  final parsed = Uri.tryParse(trimmed);
  if (parsed == null || parsed.scheme.toLowerCase() != 'https') {
    return false;
  }
  final host = parsed.host.toLowerCase();
  if (host.isEmpty ||
      host == 'localhost' ||
      host == '127.0.0.1' ||
      host.startsWith('10.') ||
      host.startsWith('192.168.') ||
      host.startsWith('169.254.')) {
    return false;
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

  final cleanCode = code?.trim() ?? '';
  final cleanState = state?.trim() ?? '';
  if (cleanCode.isEmpty || cleanState.isEmpty) {
    return const OAuthCallbackValidationResult.failure(
      'Missing authorization code or state parameter.',
    );
  }

  if (!isPendingOAuthFresh(pending, nowMs: nowMs)) {
    return const OAuthCallbackValidationResult.failure(
      'Authentication session expired. Please try again.',
    );
  }

  if (pending!.state != cleanState) {
    return const OAuthCallbackValidationResult.failure(
      'OAuth state mismatch. Please retry signing in.',
    );
  }

  return OAuthCallbackValidationResult.success(
    provider: pending.provider,
    code: cleanCode,
    redirectUri: pending.redirectUri,
  );
}

Uri buildOAuthLoginRedirectUri({
  required String apiBase,
  required String path,
  required String redirectUri,
  required String state,
  String? prompt,
}) {
  final normalizedBase = apiBase.trim().replaceAll(RegExp(r'/+$'), '');
  final normalizedPath = path.startsWith('/') ? path : '/$path';
  final parsed = Uri.parse('$normalizedBase$normalizedPath');
  if (!isAllowedAuthRedirectUrl(parsed.toString())) {
    throw const FormatException('Invalid OAuth endpoint URL.');
  }
  final query = <String, String>{
    ...parsed.queryParameters,
    'redirect_uri': redirectUri,
    'state': state,
    'redirect': 'true',
  };
  if (prompt != null && prompt.trim().isNotEmpty) {
    query['prompt'] = prompt.trim();
  }
  return parsed.replace(queryParameters: query);
}
