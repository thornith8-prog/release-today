import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugPrint, defaultTargetPlatform, kDebugMode, kIsWeb;

import 'env.dart';

/// Cross-platform Google Analytics 4 (GA4) tracker for Flutter Android & iOS.
///
/// Matches Web (`src/core/analytics.ts`) event names and parameter shapes:
/// - `screen_view` (canonical route path + screen class)
/// - `search` (`search_term`)
/// - `share` (`method`, `content_type: 'article'`, `item_id`, `source`)
/// - `article_open` (`item_id`, `source`, `destination_host`)
///
/// Initialization is non-fatal: if native `google-services.json` (Android) or
/// `GoogleService-Info.plist` (iOS) has not yet been added to the runner
/// project, the app continues running cleanly without crashing.
class AppAnalytics {
  AppAnalytics._();

  static final RegExp _ga4IdPattern = RegExp(r'^G-[A-Z0-9]{6,15}$', caseSensitive: false);

  static FirebaseAnalytics? _analytics;
  static bool _initAttempted = false;
  static bool _initialized = false;
  static String? _lastTrackedScreen;

  /// Returns `true` when running on Android or iOS where native Firebase
  /// Analytics SDKs operate.
  static bool get isSupportedMobilePlatform {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  /// Returns the normalized GA4 Measurement ID (e.g. `G-TR6NPLTXQV`), or `null`
  /// when empty/invalid.
  static String? get measurementId {
    final raw = Env.gaMeasurementId.trim();
    if (raw.isEmpty || !_ga4IdPattern.hasMatch(raw)) {
      return null;
    }
    return raw.toUpperCase();
  }

  static bool get isReady => _initialized && _analytics != null;

  /// Initializes Firebase Core & Google Analytics on Android and iOS.
  /// Safe to call multiple times; never throws.
  static Future<bool> init() async {
    if (_initAttempted) return _initialized;
    _initAttempted = true;

    if (!isSupportedMobilePlatform) {
      return false;
    }

    if (measurementId == null) {
      if (kDebugMode) {
        debugPrint('[AppAnalytics] Skipped init: invalid GA_MEASUREMENT_ID.');
      }
      return false;
    }

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      final instance = FirebaseAnalytics.instance;
      await instance.setAnalyticsCollectionEnabled(true);
      _analytics = instance;
      _initialized = true;
      if (kDebugMode) {
        debugPrint(
          '[AppAnalytics] Ready on ${defaultTargetPlatform.name} '
          '(GA4 $measurementId).',
        );
      }
      return true;
    } catch (e) {
      _analytics = null;
      _initialized = false;
      if (kDebugMode) {
        debugPrint(
          '[AppAnalytics] Firebase/GA4 not configured yet on '
          '${defaultTargetPlatform.name}: $e. '
          'Add google-services.json (Android) and GoogleService-Info.plist (iOS).',
        );
      }
      return false;
    }
  }

  static String _truncate(String value, int maxLen) {
    final trimmed = value.trim();
    if (trimmed.length <= maxLen) return trimmed;
    return trimmed.substring(0, maxLen);
  }

  /// GA4 native SDKs accept only `String` or `num` parameter values (no bool/null),
  /// and cap string values at 100 characters.
  static Map<String, Object> _sanitizeParams(Map<String, Object?> raw) {
    final out = <String, Object>{};
    raw.forEach((key, value) {
      if (value == null) return;
      if (value is String) {
        final cleaned = _truncate(value, 100);
        if (cleaned.isNotEmpty) {
          out[key] = cleaned;
        }
      } else if (value is num && value.isFinite) {
        out[key] = value;
      }
    });
    return out;
  }

  /// Logs a `screen_view` event, deduplicating consecutive identical routes.
  static void trackScreenView(String screenPath, {String? screenClass}) {
    final cleanPath = _truncate(screenPath, 100);
    if (cleanPath.isEmpty || _lastTrackedScreen == cleanPath) return;
    _lastTrackedScreen = cleanPath;

    final analytics = _analytics;
    if (analytics == null) return;

    final cleanClass = screenClass != null && screenClass.trim().isNotEmpty
        ? _truncate(screenClass, 100)
        : null;

    unawaited(
      analytics
          .logScreenView(
            screenName: cleanPath,
            screenClass: cleanClass,
          )
          .catchError((Object e) {
        if (kDebugMode) {
          debugPrint('[AppAnalytics] logScreenView failed: $e');
        }
      }),
    );
  }

  /// Logs a GA4 `search` event matching Web `trackSearch`.
  static void trackSearch(String searchTerm) {
    final trimmed = searchTerm.trim();
    if (trimmed.isEmpty) return;

    final analytics = _analytics;
    if (analytics == null) return;

    unawaited(
      analytics
          .logSearch(
            searchTerm: _truncate(trimmed, 100),
          )
          .catchError((Object e) {
        if (kDebugMode) {
          debugPrint('[AppAnalytics] logSearch failed: $e');
        }
      }),
    );
  }

  /// Logs a GA4 `share` event matching Web `trackArticleShare`.
  static void trackArticleShare(
    String method, {
    int? articleId,
    String? source,
  }) {
    final analytics = _analytics;
    if (analytics == null) return;

    final extra = _sanitizeParams({
      if (source != null) 'source': source,
    });

    unawaited(
      analytics
          .logShare(
            contentType: 'article',
            itemId: articleId != null ? articleId.toString() : 'unknown',
            method: _truncate(method, 100),
            parameters: extra.isNotEmpty ? extra : null,
          )
          .catchError((Object e) {
        if (kDebugMode) {
          debugPrint('[AppAnalytics] logShare failed: $e');
        }
      }),
    );
  }

  /// Logs a GA4 `article_open` event matching Web `trackOutboundArticle`.
  static void trackOutboundArticle({
    int? articleId,
    String? source,
    String? url,
  }) {
    final analytics = _analytics;
    if (analytics == null) return;

    String? destinationHost;
    if (url != null && url.trim().isNotEmpty) {
      final parsed = Uri.tryParse(url.trim());
      if (parsed != null && parsed.host.isNotEmpty) {
        destinationHost = parsed.host;
      }
    }

    final params = _sanitizeParams({
      if (articleId != null) 'item_id': articleId.toString(),
      if (source != null) 'source': source,
      if (destinationHost != null) 'destination_host': destinationHost,
    });

    unawaited(
      analytics
          .logEvent(
            name: 'article_open',
            parameters: params.isNotEmpty ? params : null,
          )
          .catchError((Object e) {
        if (kDebugMode) {
          debugPrint('[AppAnalytics] logEvent(article_open) failed: $e');
        }
      }),
    );
  }
}
