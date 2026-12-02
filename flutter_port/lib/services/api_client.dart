import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../core/env.dart';
import '../core/storage.dart';

class ApiResponse {
  const ApiResponse({
    required this.statusCode,
    required this.ok,
    required this.body,
    required this.statusText,
  });

  final int? statusCode;
  final bool ok;
  final dynamic body;
  final String statusText;

  /// Extracts backend `detail` or `message` from JSON error payloads.
  String extractError(String fallback) {
    if (body is Map<String, dynamic>) {
      final map = body as Map<String, dynamic>;
      final detail = map['detail'];
      if (detail is String && detail.trim().isNotEmpty) return detail.trim();
      final message = map['message'];
      if (message is String && message.trim().isNotEmpty) return message.trim();
      if (detail is List && detail.isNotEmpty) {
        final msgs = detail
            .whereType<Map>()
            .map((e) => (e['msg'] ?? '').toString().trim())
            .where((s) => s.isNotEmpty)
            .toList();
        if (msgs.isNotEmpty) return msgs.join('. ');
      }
    }
    if (statusText.trim().isNotEmpty) return statusText.trim();
    return fallback;
  }
}

/// Centralized API client with Bearer token injection, `X-User-Id` forwarding,
/// automatic refresh token retry, and session-expired UI synchronization.
class ApiClient {
  ApiClient({http.Client? httpClient}) : _client = httpClient ?? http.Client();

  final http.Client _client;
  String? _authToken = AuthStorage.accessToken;
  Future<bool>? _refreshFuture;
  String? Function()? _userIdGetter;
  VoidCallback? _onSessionExpired;

  void setAuthToken(String? token) {
    _authToken = (token != null && token.isNotEmpty) ? token : null;
  }

  void setUserIdGetter(String? Function()? getter) {
    _userIdGetter = getter;
  }

  void setSessionExpiredHandler(VoidCallback? handler) {
    _onSessionExpired = handler;
  }

  String? _currentUserId() {
    final fromState = _userIdGetter?.call();
    if (fromState != null && fromState.isNotEmpty) return fromState;
    final stored = AuthStorage.user?.userId;
    return (stored != null && stored.isNotEmpty) ? stored : null;
  }

  bool _isPublicAuthEndpoint(String path) {
    return path.endsWith(Env.refreshPath) ||
        path.endsWith(Env.loginPath) ||
        path.endsWith(Env.registerPath) ||
        path.endsWith(Env.verifyEmailPath) ||
        path.endsWith(Env.resendOtpPath);
  }

  Uri _buildUri(String path, [Map<String, dynamic>? query]) {
    final base = Env.baseUrl.endsWith('/')
        ? Env.baseUrl.substring(0, Env.baseUrl.length - 1)
        : Env.baseUrl;
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$base$normalizedPath');
    if (query == null || query.isEmpty) return uri;
    final cleaned = <String, String>{};
    query.forEach((k, v) {
      if (v != null) cleaned[k] = '$v';
    });
    return uri.replace(queryParameters: cleaned);
  }

  Future<bool> _refreshAccessToken() async {
    final refreshToken = AuthStorage.refreshToken;
    if (refreshToken == null || refreshToken.isEmpty) return false;
    if (_refreshFuture != null) return _refreshFuture!;

    _refreshFuture = () async {
      try {
        final res = await _rawRequest(
          'POST',
          Env.refreshPath,
          body: {'refresh_token': refreshToken},
          skipAuthHeaders: true,
        );
        if (!res.ok || res.body is! Map<String, dynamic>) return false;
        final json = res.body as Map<String, dynamic>;
        final data = json['data'] is Map<String, dynamic>
            ? json['data'] as Map<String, dynamic>
            : json;
        final newAccess = (data['access_token'] ?? json['access_token'] ?? '')
            .toString();
        final newRefresh = (data['refresh_token'] ?? refreshToken).toString();
        final rawExpires = data['expires_in'] ?? json['expires_in'] ?? 300;
        final expiresIn =
            rawExpires is int ? rawExpires : int.tryParse('$rawExpires') ?? 300;
        if (newAccess.isEmpty) return false;

        _authToken = newAccess;
        AuthStorage.saveToken(
          accessToken: newAccess,
          refreshToken: newRefresh.isNotEmpty ? newRefresh : null,
          expiresInSeconds: expiresIn,
        );
        return true;
      } catch (_) {
        return false;
      } finally {
        _refreshFuture = null;
      }
    }();

    return _refreshFuture!;
  }

  void _clearExpiredToken() {
    final hadSession =
        (_authToken != null && _authToken!.isNotEmpty) ||
        (AuthStorage.accessToken != null &&
            AuthStorage.accessToken!.isNotEmpty) ||
        AuthStorage.user != null;
    _authToken = null;
    AuthStorage.clearTokens();
    if (hadSession) {
      _onSessionExpired?.call();
    }
  }

  Future<void> _ensureFreshTokenIfNeeded(String path) async {
    if (_isPublicAuthEndpoint(path)) return;
    if (_authToken != null &&
        AuthStorage.expiresAt != null &&
        AuthStorage.isAccessTokenExpired) {
      final refreshed = await _refreshAccessToken();
      if (!refreshed) {
        _clearExpiredToken();
      }
    }
  }

  Future<ApiResponse> _rawRequest(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Object? body,
    bool skipAuthHeaders = false,
  }) async {
    final uri = _buildUri(path, query);
    final headers = <String, String>{'Accept': 'application/json'};

    if (method == 'POST' && body != null) {
      headers['Content-Type'] = 'application/json';
    }

    final skipAuth = skipAuthHeaders || _isPublicAuthEndpoint(path);
    if (!skipAuth) {
      if (_authToken != null && _authToken!.isNotEmpty) {
        headers['Authorization'] = 'Bearer $_authToken';
      }
      final uid = _currentUserId();
      if (uid != null && uid.isNotEmpty) {
        headers['X-User-Id'] = uid;
      }
    }

    try {
      final timeout = Duration(milliseconds: Env.timeoutMs);
      late final http.Response response;
      switch (method) {
        case 'POST':
          response = await _client
              .post(uri, headers: headers, body: body != null ? jsonEncode(body) : null)
              .timeout(timeout);
          break;
        case 'DELETE':
          response = await _client.delete(uri, headers: headers).timeout(timeout);
          break;
        default:
          response = await _client.get(uri, headers: headers).timeout(timeout);
      }

      dynamic parsed;
      if (response.body.trim().isNotEmpty) {
        try {
          parsed = jsonDecode(response.body);
        } catch (_) {
          parsed = response.body;
        }
      }

      return ApiResponse(
        statusCode: response.statusCode,
        ok: response.statusCode >= 200 && response.statusCode < 300,
        body: parsed,
        statusText: response.reasonPhrase ?? '',
      );
    } on TimeoutException {
      return const ApiResponse(
        statusCode: null,
        ok: false,
        body: null,
        statusText: 'Request timed out.',
      );
    } catch (_) {
      return const ApiResponse(
        statusCode: null,
        ok: false,
        body: null,
        statusText:
            'Unable to reach server. Please check your connection and try again.',
      );
    }
  }

  Future<ApiResponse> _requestWithRetry(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Object? body,
  }) async {
    await _ensureFreshTokenIfNeeded(path);
    final hadToken = _authToken != null && _authToken!.isNotEmpty;

    final res = await _rawRequest(method, path, query: query, body: body);

    if (res.statusCode == 401 && !_isPublicAuthEndpoint(path)) {
      final refreshed = await _refreshAccessToken();
      if (refreshed) {
        return _rawRequest(method, path, query: query, body: body);
      }
      if (hadToken) {
        _clearExpiredToken();
        return _rawRequest(method, path, query: query, body: body);
      }
    }
    return res;
  }

  Future<ApiResponse> get(String path, {Map<String, dynamic>? query}) =>
      _requestWithRetry('GET', path, query: query);

  Future<ApiResponse> post(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
  }) =>
      _requestWithRetry('POST', path, body: body, query: query);

  Future<ApiResponse> delete(String path, {Map<String, dynamic>? query}) =>
      _requestWithRetry('DELETE', path, query: query);
}
