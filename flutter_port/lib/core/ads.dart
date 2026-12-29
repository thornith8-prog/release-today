import 'package:flutter/foundation.dart'
    show TargetPlatform, debugPrint, defaultTargetPlatform, kDebugMode, kIsWeb;
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Cross-platform Google Mobile Ads (AdMob) initializer for Flutter Android & iOS.
///
/// Initialization is non-fatal and only runs on mobile platforms so Web/desktop
/// builds are unaffected.
class AppAds {
  AppAds._();

  static bool _initAttempted = false;
  static bool _initialized = false;

  static bool get isSupportedMobilePlatform {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  static bool get isReady => _initialized;

  /// Initializes the Google Mobile Ads SDK on Android and iOS.
  /// Safe to call multiple times; never throws.
  static Future<bool> init() async {
    if (_initAttempted) return _initialized;
    _initAttempted = true;

    if (!isSupportedMobilePlatform) {
      return false;
    }

    try {
      await MobileAds.instance.initialize();
      _initialized = true;
      if (kDebugMode) {
        debugPrint('[AppAds] AdMob initialized on ${defaultTargetPlatform.name}.');
      }
      return true;
    } catch (e) {
      _initialized = false;
      if (kDebugMode) {
        debugPrint('[AppAds] AdMob initialization failed: $e');
      }
      return false;
    }
  }
}
