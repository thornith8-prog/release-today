import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode, kIsWeb;
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../core/env.dart';
import '../core/storage.dart';
import '../models/models.dart';
import '../utils/auth_flow_utils.dart';
import '../utils/network_utils.dart';

class MultipartUploadFile {
  const MultipartUploadFile({
    required this.field,
    required this.bytes,
    required this.filename,
    this.mimeType,
  });

  final String field;
  final Uint8List bytes;
  final String filename;
  final String? mimeType;
}

class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.body,
    this.code,
    this.isNetworkError = false,
    this.isPasswordChangeRequired = false,
    this.isTokenExpired = false,
  });

  final String message;
  final int? statusCode;
  final Object? body;
  final String? code;
  final bool isNetworkError;
  final bool isPasswordChangeRequired;
  final bool isTokenExpired;

  @override
  String toString() => message;
}

class _CachedGetResponse {
  const _CachedGetResponse({
    required this.data,
    required this.storedAtMs,
  });

  final Object? data;
  final int storedAtMs;
}

class ApiClient {
  ApiClient._();

  static const int _getCacheTtlMs = 20000;
  static const int _getCacheMaxEntries = 48;

  static final http.Client _http = http.Client();
  static final Map<String, Future<Object?>> _inFlightGets = {};
  static final Map<String, _CachedGetResponse> _getCache = {};
  static Future<Object?>? _inFlightBotStatus;
  static Future<bool>? _refreshFuture;

  static String _languageCode = 'en';

  static String get languageCode => _languageCode;

  static void setLanguage(String code) {
    _languageCode = code.trim().toLowerCase() == 'km' ? 'km' : 'en';
  }

  static void Function({bool tokenExpiredHint})? onSessionExpired;
  static void Function()? onAuthUnavailable;
  static void Function()? onPasswordChangeRequired;
  static void Function(bool online)? onNetworkStatus;

  static Future<void> _clearSessionForAuthUnavailableIfNeeded() async {
    final hadSession = AuthStorage.isAuthenticated ||
        AuthStorage.refreshToken != null ||
        AuthStorage.userSummary != null;
    if (!hadSession) return;
    await AuthStorage.clear();
    onAuthUnavailable?.call();
  }

  static void clearGetCache() {
    _getCache.clear();
  }

  static bool _isCacheableGetPath(String rawPath) {
    final clean = rawPath.split('?').first.trim().toLowerCase();
    return clean == Env.latestPath.toLowerCase() ||
        clean.startsWith('${Env.latestPath.toLowerCase()}/') ||
        clean == Env.partnersPath.toLowerCase() ||
        clean.startsWith('${Env.partnersPath.toLowerCase()}/') ||
        clean == Env.settingsPath.toLowerCase() ||
        clean.startsWith('${Env.settingsPath.toLowerCase()}/') ||
        clean == Env.adsPath.toLowerCase();
  }

  static void _putGetCache(String key, Object? data) {
    _getCache.remove(key);
    if (_getCache.length >= _getCacheMaxEntries) {
      _getCache.remove(_getCache.keys.first);
    }
    _getCache[key] = _CachedGetResponse(
      data: data,
      storedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
  }

  static Uri buildUri(String path, [Map<String, Object?>? query]) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final base = Uri.parse('${Env.apiUrl}$normalizedPath');
    if (query == null || query.isEmpty) return base;
    final params = <String, String>{};
    query.forEach((key, value) {
      if (value != null && value.toString().isNotEmpty) {
        params[key] = value.toString();
      }
    });
    return base.replace(
      queryParameters: {
        ...base.queryParameters,
        ...params,
      },
    );
  }

  static Map<String, String> _buildHeaders({
    bool includeAuth = true,
    bool jsonBody = false,
    Map<String, String>? extra,
  }) {
    final headers = <String, String>{
      'Accept': 'application/json',
      'Accept-Language': _languageCode,
      if (jsonBody) 'Content-Type': 'application/json',
    };
    if (includeAuth) {
      final token = AuthStorage.accessToken;
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
      final uid = AuthStorage.userId;
      if (uid != null && uid.isNotEmpty) {
        headers['X-User-Id'] = uid;
      }
    }
    if (extra != null) {
      headers.addAll(extra);
    }
    return headers;
  }

  static Object? _decodeBody(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    try {
      return jsonDecode(trimmed);
    } catch (_) {
      return trimmed;
    }
  }

  static String extractErrorMessage(
    Object? body, {
    int? statusCode,
    String fallback = 'Request failed. Please try again.',
  }) {
    if (body is String && body.trim().isNotEmpty) {
      final trimmed = body.trim();
      final lower = trimmed.toLowerCase();
      final looksLikeHtml =
          lower.startsWith('<!doctype html') || lower.startsWith('<html');
      if (!looksLikeHtml) {
        return trimmed.length > 240 ? '${trimmed.substring(0, 240)}…' : trimmed;
      }
    }
    final map = asMap(body);
    if (map != null) {
      final detail = map['detail'];
      if (detail is String && detail.trim().isNotEmpty) {
        return detail.trim();
      }
      if (detail is List && detail.isNotEmpty) {
        final msgs = <String>[];
        for (final item in detail) {
          final entry = asMap(item);
          final msg = toStr(entry?['msg'] ?? entry?['message'])?.trim();
          if (msg != null && msg.isNotEmpty) {
            msgs.add(msg);
          }
        }
        if (msgs.isNotEmpty) return msgs.join('. ');
      }
      if (detail is Map) {
        final dMap = asMap(detail);
        final msg = toStr(dMap?['message'] ?? dMap?['detail'] ?? dMap?['error']);
        if (msg != null && msg.trim().isNotEmpty) return msg.trim();
      }
      final direct = toStr(map['message'] ?? map['error']);
      if (direct != null && direct.trim().isNotEmpty) return direct.trim();
      final data = asMap(map['data']);
      final nested = toStr(data?['message'] ?? data?['detail']);
      if (nested != null && nested.trim().isNotEmpty) return nested.trim();
    }
    if (statusCode != null) {
      return '$fallback ($statusCode)';
    }
    return fallback;
  }

  static bool _isAuthNoRetryPath(String path) {
    final clean = path.split('?').first.toLowerCase();
    return clean == Env.loginPath.toLowerCase() ||
        clean == Env.registerPath.toLowerCase() ||
        clean == Env.verifyEmailPath.toLowerCase() ||
        clean == Env.resendOtpPath.toLowerCase() ||
        clean == Env.refreshPath.toLowerCase() ||
        clean == Env.googleLoginPath.toLowerCase() ||
        clean == Env.linkedinLoginPath.toLowerCase() ||
        clean == Env.telegramLoginPath.toLowerCase();
  }

  static Future<bool> refreshAccessToken() {
    if (_refreshFuture != null) return _refreshFuture!;
    final future = _performRefresh();
    _refreshFuture = future;
    future.whenComplete(() {
      if (identical(_refreshFuture, future)) {
        _refreshFuture = null;
      }
    });
    return future;
  }

  static Future<bool> _performRefresh() async {
    final refreshToken = AuthStorage.refreshToken;
    if (refreshToken == null || refreshToken.isEmpty) {
      return false;
    }
    if (AuthStorage.mustChangePassword) {
      return false;
    }

    try {
      final uri = buildUri(Env.refreshPath);
      final response = await _http
          .post(
            uri,
            headers: _buildHeaders(includeAuth: false, jsonBody: true),
            body: jsonEncode({'refresh_token': refreshToken}),
          )
          .timeout(Env.timeout);

      onNetworkStatus?.call(true);
      final decoded = _decodeBody(response.body);

      if (response.statusCode == 403 &&
          isPasswordChangeRequiredResponse(response.statusCode, decoded)) {
        await AuthStorage.setMustChangePassword(true);
        onPasswordChangeRequired?.call();
        return false;
      }

      if (isKeycloakNotConfiguredResponse(response.statusCode, decoded)) {
        await _clearSessionForAuthUnavailableIfNeeded();
        return false;
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final root = asMap(decoded);
        final data = asMap(root?['data']) ?? root;
        final nextAccess =
            toStr(data?['access_token'] ?? data?['accessToken'])?.trim();
        final nextRefresh =
            toStr(data?['refresh_token'] ?? data?['refreshToken'])?.trim();
        if (nextAccess != null && nextAccess.isNotEmpty) {
          await AuthStorage.updateTokens(
            accessToken: nextAccess,
            refreshToken: nextRefresh,
          );
          if (extractMustChangePassword(decoded)) {
            await AuthStorage.setMustChangePassword(true);
            onPasswordChangeRequired?.call();
          }
          return true;
        }
      }
      return false;
    } catch (err) {
      if (isLikelyNetworkError(err)) {
        onNetworkStatus?.call(false);
      }
      return false;
    }
  }

  static Future<Object?> get(
    String path, {
    Map<String, Object?>? query,
    bool includeAuth = true,
    bool deduplicate = true,
    bool useCache = true,
    Map<String, String>? headers,
    Duration? timeout,
  }) {
    final uri = buildUri(path, query);
    final activeLang = headers?['Accept-Language'] ?? _languageCode;
    final dedupKey =
        '${uri.toString()}|auth:${includeAuth ? (AuthStorage.userId ?? 'anon') : 'none'}|lang:$activeLang';
    final cacheable = useCache && deduplicate && _isCacheableGetPath(path);

    if (cacheable) {
      final cached = _getCache[dedupKey];
      if (cached != null) {
        final age = DateTime.now().millisecondsSinceEpoch - cached.storedAtMs;
        if (age >= 0 && age < _getCacheTtlMs) {
          return Future<Object?>.value(cached.data);
        }
        _getCache.remove(dedupKey);
      }
    }

    if (deduplicate && _inFlightGets.containsKey(dedupKey)) {
      return _inFlightGets[dedupKey]!;
    }

    final future = _send(
      method: 'GET',
      path: path,
      uri: uri,
      includeAuth: includeAuth,
      headers: headers,
      timeout: timeout,
    ).then((result) {
      if (cacheable) {
        _putGetCache(dedupKey, result);
      }
      return result;
    });

    if (deduplicate) {
      _inFlightGets[dedupKey] = future;
      future.whenComplete(() => _inFlightGets.remove(dedupKey));
    }
    return future;
  }

  static Future<Object?> post(
    String path, {
    Object? body,
    Map<String, Object?>? query,
    bool includeAuth = true,
    Map<String, String>? headers,
    bool silentNetworkError = false,
  }) {
    return _send(
      method: 'POST',
      path: path,
      uri: buildUri(path, query),
      body: body,
      includeAuth: includeAuth,
      headers: headers,
      silentNetworkError: silentNetworkError,
    );
  }

  static Future<Object?> put(
    String path, {
    Object? body,
    Map<String, Object?>? query,
    bool includeAuth = true,
    Map<String, String>? headers,
  }) {
    return _send(
      method: 'PUT',
      path: path,
      uri: buildUri(path, query),
      body: body,
      includeAuth: includeAuth,
      headers: headers,
    );
  }

  static Future<Object?> delete(
    String path, {
    Object? body,
    Map<String, Object?>? query,
    bool includeAuth = true,
    Map<String, String>? headers,
  }) {
    return _send(
      method: 'DELETE',
      path: path,
      uri: buildUri(path, query),
      body: body,
      includeAuth: includeAuth,
      headers: headers,
    );
  }

  static Future<Object?> postMultipart(
    String path, {
    Map<String, String> fields = const {},
    List<MultipartUploadFile> files = const [],
    Map<String, Object?>? query,
    bool includeAuth = true,
    Map<String, String>? headers,
  }) {
    return _sendMultipart(
      method: 'POST',
      path: path,
      uri: buildUri(path, query),
      fields: fields,
      files: files,
      includeAuth: includeAuth,
      headers: headers,
    );
  }

  static Future<Object?> putMultipart(
    String path, {
    Map<String, String> fields = const {},
    List<MultipartUploadFile> files = const [],
    Map<String, Object?>? query,
    bool includeAuth = true,
    Map<String, String>? headers,
  }) {
    return _sendMultipart(
      method: 'PUT',
      path: path,
      uri: buildUri(path, query),
      fields: fields,
      files: files,
      includeAuth: includeAuth,
      headers: headers,
    );
  }

  static Future<Object?> _send({
    required String method,
    required String path,
    required Uri uri,
    Object? body,
    required bool includeAuth,
    Map<String, String>? headers,
    Duration? timeout,
    bool isRetry = false,
    bool silentNetworkError = false,
  }) async {
    final reqHeaders = _buildHeaders(
      includeAuth: includeAuth,
      jsonBody: body != null,
      extra: headers,
    );
    final encodedBody = body != null ? jsonEncode(body) : null;
    final effectiveTimeout = timeout ?? Env.timeout;

    http.Response response;
    try {
      switch (method) {
        case 'GET':
          response = await _http
              .get(uri, headers: reqHeaders)
              .timeout(effectiveTimeout);
          break;
        case 'POST':
          response = await _http
              .post(uri, headers: reqHeaders, body: encodedBody)
              .timeout(effectiveTimeout);
          break;
        case 'PUT':
          response = await _http
              .put(uri, headers: reqHeaders, body: encodedBody)
              .timeout(effectiveTimeout);
          break;
        case 'DELETE':
          response = await _http
              .delete(uri, headers: reqHeaders, body: encodedBody)
              .timeout(effectiveTimeout);
          break;
        default:
          throw UnsupportedError('Unsupported HTTP method: $method');
      }
    } on TimeoutException catch (err) {
      if (kDebugMode) {
        debugPrint('[ApiClient] $method $uri timed out after ${effectiveTimeout.inSeconds}s: $err');
      }
      throw const ApiException(
        message: 'Request timed out. Please try again.',
        isNetworkError: false,
      );
    } catch (err) {
      if (kDebugMode) {
        debugPrint('[ApiClient] $method $uri failed: $err');
      }
      final networkErr = isLikelyNetworkError(err);
      if (networkErr && !silentNetworkError) {
        onNetworkStatus?.call(false);
      }
      throw ApiException(
        message: networkErr
            ? 'Network error. Please check your internet connection.'
            : err.toString(),
        isNetworkError: networkErr,
      );
    }

    if (!silentNetworkError) {
      onNetworkStatus?.call(true);
    }
    final decoded = _decodeBody(response.body);
    final status = response.statusCode;

    if (isKeycloakNotConfiguredResponse(status, decoded)) {
      await _clearSessionForAuthUnavailableIfNeeded();
      throw ApiException(
        statusCode: status,
        body: decoded,
        code: 'KEYCLOAK_NOT_CONFIGURED',
        message: extractErrorMessage(
          decoded,
          statusCode: status,
          fallback: 'Keycloak authentication is not configured.',
        ),
      );
    }

    if (status >= 200 && status < 300) {
      return decoded;
    }

    // 403 PASSWORD_CHANGE_REQUIRED gate
    if (status == 403 && isPasswordChangeRequiredResponse(status, decoded)) {
      await AuthStorage.setMustChangePassword(true);
      onPasswordChangeRequired?.call();
      throw ApiException(
        statusCode: status,
        body: decoded,
        code: 'PASSWORD_CHANGE_REQUIRED',
        isPasswordChangeRequired: true,
        message: extractErrorMessage(
          decoded,
          statusCode: status,
          fallback: 'Password change required before continuing.',
        ),
      );
    }

    // 401 unauthorized / expired token flow
    if (status == 401 && includeAuth && !_isAuthNoRetryPath(path)) {
      final hadToken = AuthStorage.accessToken != null;
      if (!isRetry && hadToken && !AuthStorage.mustChangePassword) {
        final refreshed = await refreshAccessToken();
        if (refreshed) {
          return _send(
            method: method,
            path: path,
            uri: uri,
            body: body,
            includeAuth: includeAuth,
            headers: headers,
            timeout: timeout,
            isRetry: true,
            silentNetworkError: silentNetworkError,
          );
        }
      }

      if (hadToken) {
        final tokenExpired = isTokenExpiredResponse(status, decoded);
        await AuthStorage.clear();
        onSessionExpired?.call(tokenExpiredHint: tokenExpired);
      }

      throw ApiException(
        statusCode: status,
        body: decoded,
        code: 'TOKEN_EXPIRED',
        isTokenExpired: true,
        message: extractErrorMessage(
          decoded,
          statusCode: status,
          fallback: 'Your session expired. Please sign in again.',
        ),
      );
    }

    throw ApiException(
      statusCode: status,
      body: decoded,
      message: extractErrorMessage(decoded, statusCode: status),
    );
  }

  static Future<Object?> _sendMultipart({
    required String method,
    required String path,
    required Uri uri,
    required Map<String, String> fields,
    required List<MultipartUploadFile> files,
    required bool includeAuth,
    Map<String, String>? headers,
    bool isRetry = false,
  }) async {
    final reqHeaders = _buildHeaders(
      includeAuth: includeAuth,
      jsonBody: false,
      extra: headers,
    );
    reqHeaders.remove('Content-Type');

    http.Response response;
    try {
      final request = http.MultipartRequest(method, uri);
      request.headers.addAll(reqHeaders);
      request.fields.addAll(fields);
      for (final file in files) {
        MediaType? parsedType;
        if (file.mimeType != null && file.mimeType!.trim().isNotEmpty) {
          try {
            parsedType = MediaType.parse(file.mimeType!.trim());
          } catch (_) {
            parsedType = null;
          }
        }
        request.files.add(
          http.MultipartFile.fromBytes(
            file.field,
            file.bytes,
            filename: file.filename,
            contentType: parsedType,
          ),
        );
      }
      final streamed = await _http.send(request).timeout(Env.timeout);
      response = await http.Response.fromStream(streamed);
    } catch (err) {
      final networkErr = isLikelyNetworkError(err);
      if (networkErr) {
        onNetworkStatus?.call(false);
      }
      throw ApiException(
        message: networkErr
            ? 'Network error. Please check your internet connection.'
            : err.toString(),
        isNetworkError: networkErr,
      );
    }

    onNetworkStatus?.call(true);
    final decoded = _decodeBody(response.body);
    final status = response.statusCode;

    if (isKeycloakNotConfiguredResponse(status, decoded)) {
      await _clearSessionForAuthUnavailableIfNeeded();
      throw ApiException(
        statusCode: status,
        body: decoded,
        code: 'KEYCLOAK_NOT_CONFIGURED',
        message: extractErrorMessage(
          decoded,
          statusCode: status,
          fallback: 'Keycloak authentication is not configured.',
        ),
      );
    }

    if (status >= 200 && status < 300) {
      return decoded;
    }

    if (status == 403 && isPasswordChangeRequiredResponse(status, decoded)) {
      await AuthStorage.setMustChangePassword(true);
      onPasswordChangeRequired?.call();
      throw ApiException(
        statusCode: status,
        body: decoded,
        code: 'PASSWORD_CHANGE_REQUIRED',
        isPasswordChangeRequired: true,
        message: extractErrorMessage(
          decoded,
          statusCode: status,
          fallback: 'Password change required before continuing.',
        ),
      );
    }

    if (status == 401 && includeAuth && !_isAuthNoRetryPath(path)) {
      final hadToken = AuthStorage.accessToken != null;
      if (!isRetry && hadToken && !AuthStorage.mustChangePassword) {
        final refreshed = await refreshAccessToken();
        if (refreshed) {
          return _sendMultipart(
            method: method,
            path: path,
            uri: uri,
            fields: fields,
            files: files,
            includeAuth: includeAuth,
            headers: headers,
            isRetry: true,
          );
        }
      }

      if (hadToken) {
        final tokenExpired = isTokenExpiredResponse(status, decoded);
        await AuthStorage.clear();
        onSessionExpired?.call(tokenExpiredHint: tokenExpired);
      }

      throw ApiException(
        statusCode: status,
        body: decoded,
        code: 'TOKEN_EXPIRED',
        isTokenExpired: true,
        message: extractErrorMessage(
          decoded,
          statusCode: status,
          fallback: 'Your session expired. Please sign in again.',
        ),
      );
    }

    throw ApiException(
      statusCode: status,
      body: decoded,
      message: extractErrorMessage(decoded, statusCode: status),
    );
  }

  static String? _botActionFromPath(String normalizedPath) {
    final clean = normalizedPath.split('?').first.trim().toLowerCase();
    if (clean == Env.botStatusPath.toLowerCase() || clean.endsWith('/status')) {
      return 'status';
    }
    if (clean == Env.botJoinPath.toLowerCase() || clean.endsWith('/join')) {
      return 'join';
    }
    if (clean == Env.botLeavePath.toLowerCase() || clean.endsWith('/leave')) {
      return 'leave';
    }
    return null;
  }

  static String _resolveBotProxyBase() {
    final apiUsesProxy = Env.apiUrl.toLowerCase().endsWith('/api');
    if (apiUsesProxy) return Env.apiUrl;
    if (kIsWeb && Uri.base.scheme.startsWith('http')) {
      return '${Uri.base.origin}/api';
    }
    return '${Env.shareBaseUrl}/api';
  }

  static Uri _resolveBotUri(
    String normalizedPath, {
    required bool captureRedirect,
    bool forceProxy = false,
    bool useLegacyBotPath = false,
  }) {
    final action = _botActionFromPath(normalizedPath);
    final apiUsesProxy = Env.apiUrl.toLowerCase().endsWith('/api');
    if ((forceProxy || apiUsesProxy || (captureRedirect && kIsWeb)) &&
        action != null) {
      final base = _resolveBotProxyBase();
      final prefix = useLegacyBotPath ? '/bot' : '/v1';
      return Uri.parse('$base$prefix/$action');
    }
    return Uri.parse('${Env.telegramBotUrl}$normalizedPath');
  }

  static Future<Object?> getBotEndpoint(
    String path, {
    bool captureRedirect = false,
    bool allowAnonymous = false,
    bool isRetry = false,
    bool forceProxy = false,
    bool useLegacyBotPath = false,
  }) async {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final action = _botActionFromPath(normalizedPath);
    final isStatusPath = action == 'status';
    final isInitialStatus =
        isStatusPath && !captureRedirect && !isRetry && !forceProxy && !useLegacyBotPath;
    if (isInitialStatus && _inFlightBotStatus != null) {
      return _inFlightBotStatus!;
    }

    Future<Object?> execute() async {
      var token = AuthStorage.accessToken;
      if (token == null || token.isEmpty) {
        if (!isRetry &&
            AuthStorage.refreshToken != null &&
            !AuthStorage.mustChangePassword) {
          final refreshed = await refreshAccessToken();
          if (refreshed) {
            token = AuthStorage.accessToken;
          }
        }
      }
      final hadToken = token != null && token.isNotEmpty;
      if (!hadToken && !allowAnonymous) {
        throw const ApiException(
          statusCode: 401,
          isTokenExpired: true,
          message: 'Your session expired. Please sign in again.',
        );
      }

      final apiUsesProxy = Env.apiUrl.toLowerCase().endsWith('/api');
      final usingProxy = forceProxy || apiUsesProxy || (captureRedirect && kIsWeb);

      final uri = _resolveBotUri(
        normalizedPath,
        captureRedirect: captureRedirect,
        forceProxy: forceProxy,
        useLegacyBotPath: useLegacyBotPath,
      );

      final reqHeaders = _buildHeaders(
        includeAuth: false,
        jsonBody: false,
        extra: {
          if (hadToken) 'Authorization': 'Bearer $token',
          if (hadToken &&
              AuthStorage.userId != null &&
              AuthStorage.userId!.isNotEmpty)
            'X-User-Id': AuthStorage.userId!,
        },
      );

      int status;
      String bodyText;
      String? locationHeader;
      String? redirectUrlHeader;

      try {
        if (captureRedirect && !kIsWeb) {
          final request = http.Request('GET', uri)..followRedirects = false;
          request.headers.addAll(reqHeaders);
          final streamed = await _http.send(request).timeout(Env.timeout);
          status = streamed.statusCode;
          locationHeader = streamed.headers['location'] ??
              streamed.headers['Location'];
          redirectUrlHeader = streamed.headers['x-redirect-url'] ??
              streamed.headers['X-Redirect-Url'];
          bodyText = await streamed.stream.bytesToString();
        } else {
          final response =
              await _http.get(uri, headers: reqHeaders).timeout(Env.timeout);
          status = response.statusCode;
          locationHeader = response.headers['location'] ??
              response.headers['Location'];
          redirectUrlHeader = response.headers['x-redirect-url'] ??
              response.headers['X-Redirect-Url'];
          bodyText = response.body;
        }
      } catch (err) {
        final networkErr = isLikelyNetworkError(err);
        if (networkErr && kIsWeb && !usingProxy && action != null) {
          return getBotEndpoint(
            path,
            captureRedirect: captureRedirect,
            allowAnonymous: allowAnonymous,
            isRetry: isRetry,
            forceProxy: true,
          );
        }
        if (networkErr) {
          onNetworkStatus?.call(false);
        }
        throw ApiException(
          message: networkErr
              ? 'Network error. Please check your internet connection.'
              : err.toString(),
          isNetworkError: networkErr,
        );
      }

      onNetworkStatus?.call(true);

      if (status == 404 && action != null) {
        if (!usingProxy) {
          return getBotEndpoint(
            path,
            captureRedirect: captureRedirect,
            allowAnonymous: allowAnonymous,
            isRetry: isRetry,
            forceProxy: true,
          );
        }
        if (!useLegacyBotPath) {
          return getBotEndpoint(
            path,
            captureRedirect: captureRedirect,
            allowAnonymous: allowAnonymous,
            isRetry: isRetry,
            forceProxy: true,
            useLegacyBotPath: true,
          );
        }
      }

      final resolvedRedirect = (locationHeader?.trim().isNotEmpty == true)
          ? locationHeader!.trim()
          : (redirectUrlHeader?.trim().isNotEmpty == true
              ? redirectUrlHeader!.trim()
              : null);

      if (captureRedirect &&
          status >= 300 &&
          status < 400 &&
          resolvedRedirect != null) {
        return {'redirect_url': resolvedRedirect};
      }

      if (status == 204) {
        return <String, dynamic>{};
      }

      final decoded = _decodeBody(bodyText);

      if (isKeycloakNotConfiguredResponse(status, decoded)) {
        await _clearSessionForAuthUnavailableIfNeeded();
        throw ApiException(
          statusCode: status,
          body: decoded,
          code: 'KEYCLOAK_NOT_CONFIGURED',
          message: extractErrorMessage(
            decoded,
            statusCode: status,
            fallback: 'Keycloak authentication is not configured.',
          ),
        );
      }

      if (status >= 200 && status < 300) {
        if (captureRedirect && redirectUrlHeader?.trim().isNotEmpty == true) {
          final safeHeaderUrl = redirectUrlHeader!.trim();
          final decodedMap = asMap(decoded);
          if (decodedMap != null) {
            final nested = asMap(decodedMap['data']);
            final hasUrl = toStr(decodedMap['redirect_url'] ??
                        decodedMap['redirectUrl'] ??
                        decodedMap['url'])
                    ?.isNotEmpty ==
                true ||
                toStr(nested?['redirect_url'] ??
                        nested?['redirectUrl'] ??
                        nested?['url'])
                    ?.isNotEmpty ==
                true;
            if (!hasUrl) {
              return <String, dynamic>{
                ...decodedMap,
                'redirect_url': safeHeaderUrl,
              };
            }
          } else {
            return <String, dynamic>{'redirect_url': safeHeaderUrl};
          }
        }
        return decoded;
      }

      if (status == 401) {
        if (hadToken && !isRetry && !AuthStorage.mustChangePassword) {
          final refreshed = await refreshAccessToken();
          if (refreshed) {
            return getBotEndpoint(
              path,
              captureRedirect: captureRedirect,
              allowAnonymous: allowAnonymous,
              isRetry: true,
              forceProxy: forceProxy,
              useLegacyBotPath: useLegacyBotPath,
            );
          }
        }

        if (hadToken) {
          final tokenExpired = isTokenExpiredResponse(status, decoded);
          await AuthStorage.clear();
          onSessionExpired?.call(tokenExpiredHint: tokenExpired);
        }

        throw ApiException(
          statusCode: status,
          body: decoded,
          code: hadToken ? 'TOKEN_EXPIRED' : null,
          isTokenExpired: hadToken,
          message: extractErrorMessage(
            decoded,
            statusCode: status,
            fallback: 'Your session expired. Please sign in again.',
          ),
        );
      }

      throw ApiException(
        statusCode: status,
        body: decoded,
        message: extractErrorMessage(decoded, statusCode: status),
      );
    }

    if (isInitialStatus) {
      final future = execute();
      _inFlightBotStatus = future;
      try {
        return await future;
      } finally {
        if (identical(_inFlightBotStatus, future)) {
          _inFlightBotStatus = null;
        }
      }
    }

    return execute();
  }

  static Future<bool> probeConnection() async {
    try {
      final uri = buildUri(Env.adsPath);
      final response = await _http
          .get(uri, headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 6));
      final ok = response.statusCode > 0;
      onNetworkStatus?.call(ok);
      return ok;
    } catch (_) {
      onNetworkStatus?.call(false);
      return false;
    }
  }
}
