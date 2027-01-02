import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../core/analytics.dart';
import '../core/storage.dart';
import '../core/translations.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/repositories.dart';
import '../utils/article_feed_utils.dart';
import '../utils/auth_flow_utils.dart';
import '../utils/image_utils.dart';
import '../utils/oauth_utils.dart';
import '../utils/reading_utils.dart';
import '../utils/region_utils.dart';

enum AppRouteType {
  home,
  markets,
  more,
  results,
  articleDetail,
  agent,
  forFun,
  meeting,
  memory,
  settings,
  about,
  whatWeDo,
  terms,
  privacy,
  telegram,
  authCallback,
  notFound,
}

class AppRoute {
  const AppRoute({
    required this.type,
    required this.navKey,
    this.query,
    this.topicId,
    this.topicName,
    this.article,
    this.articleId,
    this.callbackUri,
  });

  final AppRouteType type;
  final int navKey;
  final String? query;
  final int? topicId;
  final String? topicName;
  final ArticleData? article;
  final int? articleId;
  final Uri? callbackUri;

  String get routeId {
    switch (type) {
      case AppRouteType.results:
        return 'results:${topicId ?? ''}:${query ?? ''}:$navKey';
      case AppRouteType.articleDetail:
        return 'article:${article?.id ?? articleId ?? article?.title ?? ''}:$navKey';
      case AppRouteType.authCallback:
        return 'authCallback:${callbackUri?.toString() ?? ''}:$navKey';
      default:
        return '${type.name}:$navKey';
    }
  }

  String get analyticsPath {
    switch (type) {
      case AppRouteType.home:
        return '/';
      case AppRouteType.markets:
        return '/markets';
      case AppRouteType.more:
        return '/more';
      case AppRouteType.results:
        return topicId != null ? '/topics/$topicId/entries' : '/search';
      case AppRouteType.articleDetail:
        final resolvedId = article?.id ?? articleId;
        return resolvedId != null ? '/article/$resolvedId' : '/article';
      case AppRouteType.agent:
        return '/agent';
      case AppRouteType.forFun:
        return '/for-fun';
      case AppRouteType.meeting:
        return '/meeting';
      case AppRouteType.memory:
        return '/memory';
      case AppRouteType.settings:
        return '/settings';
      case AppRouteType.about:
        return '/about';
      case AppRouteType.whatWeDo:
        return '/what-we-do';
      case AppRouteType.terms:
        return '/terms';
      case AppRouteType.privacy:
        return '/privacy';
      case AppRouteType.telegram:
        return '/telegram-support';
      case AppRouteType.authCallback:
        return '/auth/callback';
      case AppRouteType.notFound:
        return '/404';
    }
  }

  String get analyticsClass {
    switch (type) {
      case AppRouteType.home:
        return 'HomeScreen';
      case AppRouteType.markets:
        return 'MarketsScreen';
      case AppRouteType.more:
        return 'MoreScreen';
      case AppRouteType.results:
        return 'ResultsScreen';
      case AppRouteType.articleDetail:
        return 'ArticleDetailScreen';
      case AppRouteType.agent:
        return 'AgentScreen';
      case AppRouteType.forFun:
        return 'ForFunScreen';
      case AppRouteType.meeting:
        return 'MeetingScreen';
      case AppRouteType.memory:
        return 'MemoryScreen';
      case AppRouteType.settings:
        return 'SettingScreen';
      case AppRouteType.about:
        return 'AboutScreen';
      case AppRouteType.whatWeDo:
        return 'WhatWeDoScreen';
      case AppRouteType.terms:
        return 'TermsScreen';
      case AppRouteType.privacy:
        return 'PrivacyScreen';
      case AppRouteType.telegram:
        return 'TelegramSupportScreen';
      case AppRouteType.authCallback:
        return 'AuthCallbackScreen';
      case AppRouteType.notFound:
        return 'NotFoundScreen';
    }
  }
}

enum AuthDialogMode { signIn, signUp, verifyEmail }

enum ToastType { info, success, error }

class ToastItem {
  const ToastItem({
    required this.id,
    required this.message,
    required this.type,
  });

  final int id;
  final String message;
  final ToastType type;
}

class AppState extends ChangeNotifier {
  AppState();

  static const int _topicsPageSize = 15;

  int _navCounter = 1;
  int _toastCounter = 1;
  bool _initialized = false;
  bool _disposed = false;

  // Navigation stack
  late final List<AppRoute> _routeStack = [
    AppRoute(type: AppRouteType.home, navKey: _navCounter),
  ];

  // User & Auth
  AppUser? _user;
  UserProfile? _userProfile;
  bool _profileLoading = false;
  bool _profileMissing = false;
  String? _profileError;
  int _profileRequestGeneration = 0;
  Future<UserProfile?>? _profileInFlight;
  String? _profileInFlightUserId;
  bool _authDialogOpen = false;
  AuthDialogMode _authDialogMode = AuthDialogMode.signIn;
  bool _authSessionExpiredHint = false;
  String? _authPrefillEmail;

  // Forced password change gate
  bool _forcePasswordDialogOpen = false;
  String _pendingTempPassword = '';

  // Other modals
  bool _profileDialogOpen = false;
  bool _contactDialogOpen = false;

  // Preferences & layout
  LanguageCode _language = LanguageCode.en;
  ThemePreference _themePreference = ThemePreference.system;
  bool _christmasTheme = true;
  ReaderFontSize _readerFontSize = ReaderFontSize.md;
  bool _sidebarOpen = true;
  bool _mobileDrawerOpen = false;

  // Home feeds
  List<ArticleData> _homeArticles = const [];
  bool _homeLoading = false;
  String? _homeError;
  int _homeRequestId = 0;
  List<PartnerItem> _partners = const [];
  bool _partnersLoading = false;
  String? _partnersError;
  int _partnersRequestId = 0;

  // Recent Topics
  List<TopicItem> _topics = const [];
  int _topicsTotal = 0;
  bool _topicsLoading = false;
  bool _topicsLoadingMore = false;

  // Ads
  PublicAdsConfig? _adsConfig;
  bool _adsLoading = false;

  // Connectivity & Auto-recovery
  bool _isOnline = true;
  bool _justReconnected = false;
  bool _isCheckingConnection = false;
  int _onlineRecoveryCount = 0;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  StreamSubscription<Uri>? _deepLinkSub;
  Timer? _offlineProbeTimer;
  Timer? _reconnectedBannerTimer;
  Timer? _deferredSettingsTimer;

  // Toasts
  final List<ToastItem> _toasts = [];
  final Set<Timer> _toastTimers = <Timer>{};

  // Getters
  AppRoute get currentRoute => _routeStack.last;
  bool get canGoBack => _routeStack.length > 1;
  AppUser? get user => _user;
  UserProfile? get userProfile => _userProfile;
  bool get profileLoading => _profileLoading;
  bool get profileMissing => _profileMissing;
  String? get profileError => _profileError;
  bool get isAuthenticated => _user != null && AuthStorage.isAuthenticated;
  bool get mustChangePassword =>
      isAuthenticated &&
      (_user?.mustChangePassword == true || AuthStorage.mustChangePassword);

  bool get authDialogOpen => _authDialogOpen;
  AuthDialogMode get authDialogMode => _authDialogMode;
  bool get authSessionExpiredHint => _authSessionExpiredHint;
  String? get authPrefillEmail => _authPrefillEmail;

  bool get forcePasswordDialogOpen =>
      _forcePasswordDialogOpen || mustChangePassword;
  String get pendingTempPassword => _pendingTempPassword;

  bool get profileDialogOpen => _profileDialogOpen;
  bool get contactDialogOpen => _contactDialogOpen;

  LanguageCode get language => _language;
  ThemePreference get themePreference => _themePreference;
  bool get christmasTheme => _christmasTheme;
  ReaderFontSize get readerFontSize => _readerFontSize;
  ThemeMode get themeMode {
    switch (_themePreference) {
      case ThemePreference.light:
        return ThemeMode.light;
      case ThemePreference.dark:
        return ThemeMode.dark;
      case ThemePreference.system:
        return ThemeMode.system;
    }
  }

  bool get sidebarOpen => _sidebarOpen;
  bool get mobileDrawerOpen => _mobileDrawerOpen;

  List<ArticleData> get homeArticles => _homeArticles;
  bool get homeLoading => _homeLoading;
  String? get homeError => _homeError;

  List<PartnerItem> get partners => _partners;
  bool get partnersLoading => _partnersLoading;
  String? get partnersError => _partnersError;

  List<TopicItem> get topics => _topics;
  int get topicsTotal => _topicsTotal;
  bool get topicsLoading => _topicsLoading;
  bool get topicsLoadingMore => _topicsLoadingMore;
  bool get hasMoreTopics => _topics.length < _topicsTotal;

  PublicAdsConfig? get adsConfig => _adsConfig;
  bool get adsLoading => _adsLoading;

  bool get isOnline => _isOnline;
  bool get justReconnected => _justReconnected;
  bool get isCheckingConnection => _isCheckingConnection;
  int get onlineRecoveryCount => _onlineRecoveryCount;

  List<ToastItem> get toasts => List.unmodifiable(_toasts);

  String t(String key, [Map<String, Object>? params]) {
    return translateText(_language, key, params);
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    // Wire ApiClient global callbacks
    ApiClient.onSessionExpired = _handleSessionExpired;
    ApiClient.onAuthUnavailable = _handleAuthUnavailable;
    ApiClient.onPasswordChangeRequired = _handlePasswordChangeRequired;
    ApiClient.onNetworkStatus = _handleNetworkStatusSignal;

    // Hydrate preferences & stored auth session
    _language = AppPrefsStorage.language;
    ApiClient.setLanguage(_language.code);
    _themePreference = AppPrefsStorage.theme;
    _christmasTheme = AppPrefsStorage.christmasTheme;
    _readerFontSize = AppPrefsStorage.readerFontSize;
    _sidebarOpen = AppPrefsStorage.sidebarOpen;
    _user = AuthStorage.currentAppUser;
    if (_user != null) {
      _userProfile = ProfileStorage.read(_user?.userId);
    }
    if (_user?.mustChangePassword == true) {
      _forcePasswordDialogOpen = true;
    }

    if (kIsWeb) {
      final path = Uri.base.path.toLowerCase();
      final params = Uri.base.queryParameters;
      final isOAuthCallbackPath =
          path == '/auth/callback' ||
          path == '/auth/callback/' ||
          path == '/auth/telegram/callback' ||
          path == '/auth/telegram/callback/' ||
          path == '/auth/google/callback' ||
          path == '/auth/google/callback/' ||
          path == '/auth/linkedin/callback' ||
          path == '/auth/linkedin/callback/';
      final hasOAuthStateParams = params.containsKey('code') &&
          parseOAuthProviderFromState(params['state']) != null;
      final hasTelegramWidgetParams =
          parseTelegramAuthResultFromUri(Uri.base) != null;
      if (isOAuthCallbackPath ||
          hasOAuthStateParams ||
          hasTelegramWidgetParams) {
        _navCounter += 1;
        _routeStack
          ..clear()
          ..add(AppRoute(type: AppRouteType.authCallback, navKey: _navCounter));
      }
    }

    // SWR instant hydration from language-scoped local cache
    final cachedArticles = FeedCacheStorage.readHomeArticles(
      userId: _user?.userId,
      language: _language,
    );
    if (cachedArticles != null && cachedArticles.data.isNotEmpty) {
      _homeArticles = cachedArticles.data;
    }
    final cachedPartners = FeedCacheStorage.readPartners();
    if (cachedPartners != null && cachedPartners.data.isNotEmpty) {
      _partners = cachedPartners.data;
    }
    if (!isAuthenticated) {
      final cachedAds = FeedCacheStorage.readAnonAdsConfig();
      if (cachedAds != null) {
        _adsConfig = cachedAds.data;
      }
    }
    _safeNotify();
    _trackCurrentScreen();

    // Start connectivity monitoring (connectivity_plus v6 List<ConnectivityResult>)
    _startConnectivityMonitoring();

    // Listen for native iOS/Android OAuth deep-link callbacks (Google, LinkedIn, Telegram)
    if (!kIsWeb) {
      _initDeepLinks();
    }

    // Parallel startup tasks
    unawaited(_syncRegionLanguage());
    unawaited(refreshHomeData(silent: _homeArticles.isNotEmpty));
    unawaited(refreshPartners(silent: _partners.isNotEmpty));
    unawaited(refreshAds(silent: _adsConfig != null));
    if (SettingsStorage.hasAnyCached()) {
      _deferredSettingsTimer?.cancel();
      _deferredSettingsTimer = Timer(const Duration(milliseconds: 1500), () {
        if (!_disposed && _isOnline) {
          unawaited(NewsRepository.syncAllSettings());
        }
      });
    } else {
      unawaited(NewsRepository.syncAllSettings());
    }

    if (isAuthenticated) {
      unawaited(_verifySessionOnStartup());
    }
  }

  void _initDeepLinks() {
    try {
      final appLinks = AppLinks();
      appLinks.getInitialLink().then((uri) {
        if (uri != null && !_disposed) {
          handleIncomingAuthUri(uri);
        }
      }).catchError((_) {});

      _deepLinkSub?.cancel();
      _deepLinkSub = appLinks.uriLinkStream.listen(
        (uri) {
          if (!_disposed) {
            handleIncomingAuthUri(uri);
          }
        },
        onError: (_) {},
      );
    } catch (_) {
      // Unsupported platform runner; ignore safely.
    }
  }

  void handleIncomingAuthUri(Uri uri) {
    if (!isAuthCallbackUri(uri)) return;
    _authDialogOpen = false;
    _mobileDrawerOpen = false;
    _navCounter += 1;
    _routeStack
      ..clear()
      ..add(
        AppRoute(
          type: AppRouteType.authCallback,
          navKey: _navCounter,
          callbackUri: uri,
        ),
      );
    _safeNotify();
    _trackCurrentScreen();
  }

  void _startConnectivityMonitoring() {
    final connectivity = Connectivity();
    connectivity.checkConnectivity().then((results) {
      final hasConn = results.any((r) => r != ConnectivityResult.none);
      if (!hasConn) {
        _handleNetworkStatusSignal(false);
      }
    }).catchError((_) {});

    _connectivitySub = connectivity.onConnectivityChanged.listen((results) {
      final hasConn = results.any((r) => r != ConnectivityResult.none);
      if (!hasConn) {
        _handleNetworkStatusSignal(false);
      } else if (!_isOnline) {
        unawaited(checkConnectionNow());
      }
    });
  }

  void _handleNetworkStatusSignal(bool online) {
    if (_disposed) return;
    if (!online) {
      if (_isOnline) {
        _isOnline = false;
        _justReconnected = false;
        _reconnectedBannerTimer?.cancel();
        _startOfflineProbe();
        _safeNotify();
      }
      return;
    }

    if (!_isOnline) {
      _isOnline = true;
      _offlineProbeTimer?.cancel();
      _offlineProbeTimer = null;
      _justReconnected = true;
      _onlineRecoveryCount += 1;
      clearFailedImages();
      _safeNotify();

      _reconnectedBannerTimer?.cancel();
      _reconnectedBannerTimer = Timer(const Duration(seconds: 3), () {
        _justReconnected = false;
        _safeNotify();
      });

      // Automatically restore failed/empty datasets
      if (_homeError != null || _homeArticles.isEmpty) {
        unawaited(refreshHomeData(silent: _homeArticles.isNotEmpty));
      }
      if (_partnersError != null || _partners.isEmpty) {
        unawaited(refreshPartners(silent: _partners.isNotEmpty));
      }
      if (_adsConfig == null) {
        unawaited(refreshAds(silent: true));
      }
      if (isAuthenticated && !mustChangePassword) {
        if (_topics.isEmpty) {
          unawaited(loadTopics(reset: true));
        }
        if (_userProfile == null && !_profileMissing) {
          unawaited(refreshUserProfile());
        }
      }
    }
  }

  void _startOfflineProbe() {
    _offlineProbeTimer?.cancel();
    _offlineProbeTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (_isOnline || _disposed) {
        _offlineProbeTimer?.cancel();
        _offlineProbeTimer = null;
        return;
      }
      unawaited(ApiClient.probeConnection());
    });
  }

  Future<void> checkConnectionNow() async {
    if (_isCheckingConnection) return;
    _isCheckingConnection = true;
    _safeNotify();
    try {
      await ApiClient.probeConnection();
    } finally {
      _isCheckingConnection = false;
      _safeNotify();
    }
  }

  Future<void> _verifySessionOnStartup() async {
    try {
      final me = await AuthRepository.me();
      _user = AuthStorage.currentAppUser;
      if (me.mustChangePassword) {
        _forcePasswordDialogOpen = true;
        _profileDialogOpen = false;
      } else {
        _forcePasswordDialogOpen = false;
        unawaited(loadTopics(reset: true));
        unawaited(refreshUserProfile());
      }
      _safeNotify();
    } on ApiException catch (e) {
      if (e.isPasswordChangeRequired) {
        _handlePasswordChangeRequired();
      } else if (e.code == 'KEYCLOAK_NOT_CONFIGURED' ||
          isKeycloakNotConfiguredMessage(e.message)) {
        _handleAuthUnavailable();
      }
    } catch (_) {
      // Keep cached user while offline
    }
  }

  void _clearProfileState({bool clearStorage = true}) {
    _profileRequestGeneration += 1;
    _profileInFlight = null;
    _profileInFlightUserId = null;
    _userProfile = null;
    _profileLoading = false;
    _profileMissing = false;
    _profileError = null;
    if (clearStorage) {
      unawaited(ProfileStorage.clear());
    }
  }

  Future<UserProfile?> refreshUserProfile({
    bool force = false,
    String? expectedUserId,
  }) {
    if (!AuthStorage.isAuthenticated || mustChangePassword) {
      return Future<UserProfile?>.value(null);
    }
    final uid = expectedUserId ?? AuthStorage.userId ?? _user?.userId ?? '';
    if (!force && (_userProfile != null || _profileMissing)) {
      return Future<UserProfile?>.value(_userProfile);
    }
    if (_profileInFlight != null && _profileInFlightUserId == uid) {
      return _profileInFlight!;
    }

    final generation = _profileRequestGeneration;
    _profileLoading = true;
    _profileError = null;
    _safeNotify();

    final future = () async {
      try {
        final profile = await ProfileRepository.get();
        if (_disposed || generation != _profileRequestGeneration) return null;
        await syncUserFromProfile(profile);
        return profile;
      } on ApiException catch (e) {
        if (_disposed || generation != _profileRequestGeneration) return null;
        if (e.statusCode == 404) {
          _userProfile = null;
          _profileMissing = true;
          _profileError = null;
          unawaited(ProfileStorage.clear(userId: uid.isNotEmpty ? uid : null));
        } else {
          _profileError = e.message.isNotEmpty
              ? e.message
              : t('profile_load_failed');
        }
        return null;
      } catch (_) {
        if (_disposed || generation != _profileRequestGeneration) return null;
        _profileError = t('profile_load_failed');
        return null;
      } finally {
        if (generation == _profileRequestGeneration) {
          _profileInFlight = null;
          _profileInFlightUserId = null;
          _profileLoading = false;
          _safeNotify();
        }
      }
    }();

    _profileInFlight = future;
    _profileInFlightUserId = uid;
    return future;
  }

  void _handleAuthUnavailable() {
    final hadSession = _user != null || AuthStorage.isAuthenticated;
    unawaited(AuthStorage.clear());
    _clearProfileState();
    _user = null;
    _topics = const [];
    _topicsTotal = 0;
    _forcePasswordDialogOpen = false;
    _pendingTempPassword = '';
    _profileDialogOpen = false;
    _mobileDrawerOpen = false;
    ApiClient.clearGetCache();
    final cached = FeedCacheStorage.readHomeArticles(language: _language);
    if (cached != null &&
        cached.data.isNotEmpty &&
        haveArticlesChanged(_homeArticles, cached.data)) {
      _homeArticles = cached.data;
      _homeLoading = false;
    }
    if (hadSession) {
      showToast(
        t('auth_service_unavailable_logged_out'),
        type: ToastType.error,
      );
    }
    unawaited(refreshHomeData(silent: true));
    unawaited(refreshAds(silent: true));
    _safeNotify();
  }

  void _handleSessionExpired({bool tokenExpiredHint = true}) {
    _clearProfileState();
    _user = null;
    _topics = const [];
    _topicsTotal = 0;
    _forcePasswordDialogOpen = false;
    _pendingTempPassword = '';
    _profileDialogOpen = false;
    _authSessionExpiredHint = tokenExpiredHint;
    _authDialogMode = AuthDialogMode.signIn;
    _authDialogOpen = true;
    ApiClient.clearGetCache();
    showToast(
      t(tokenExpiredHint ? 'session_expired_temp_hint' : 'session_expired'),
      type: ToastType.error,
    );
    unawaited(refreshAds(silent: true));
    _safeNotify();
  }

  void _handlePasswordChangeRequired() {
    if (_user != null) {
      _user = _user!.copyWith(mustChangePassword: true);
    }
    _profileDialogOpen = false;
    _authDialogOpen = false;
    _forcePasswordDialogOpen = true;
    _safeNotify();
  }

  Future<void> _syncRegionLanguage() async {
    if (AppPrefsStorage.explicitLanguage != null) return;
    final info = await NewsRepository.fetchRegion();
    if (_disposed || info == null) return;
    if (AppPrefsStorage.explicitLanguage != null) return;

    final resolved = (info.source == 'header' || info.source == 'query')
        ? info.defaultLanguage
        : detectDeviceRegionLanguage();
    await AppPrefsStorage.setRegionLanguage(resolved);
    if (_disposed) return;
    if (_language != resolved) {
      _language = resolved;
      ApiClient.setLanguage(resolved.code);
      _homeArticles = const [];
      _homeLoading = true;
      _safeNotify();
      unawaited(refreshHomeData(silent: false, overrideLanguage: resolved));
    }
  }

  // Preferences
  Future<void> setLanguage(LanguageCode lang) async {
    if (_language == lang) return;
    _language = lang;
    ApiClient.setLanguage(lang.code);
    _homeArticles = const [];
    _homeLoading = true;
    await AppPrefsStorage.setLanguage(lang);
    _safeNotify();
    unawaited(refreshHomeData(silent: false, overrideLanguage: lang));
  }

  Future<void> setThemePreference(ThemePreference pref) async {
    if (_themePreference == pref) return;
    _themePreference = pref;
    await AppPrefsStorage.setTheme(pref);
    _safeNotify();
  }

  Future<void> setChristmasTheme(bool enabled) async {
    if (_christmasTheme == enabled) return;
    _christmasTheme = enabled;
    await AppPrefsStorage.setChristmasTheme(enabled);
    _safeNotify();
  }

  Future<void> setReaderFontSize(ReaderFontSize size) async {
    if (_readerFontSize == size) return;
    _readerFontSize = size;
    await AppPrefsStorage.setReaderFontSize(size);
    _safeNotify();
  }

  Future<void> toggleSidebar() async {
    _sidebarOpen = !_sidebarOpen;
    await AppPrefsStorage.setSidebarOpen(_sidebarOpen);
    _safeNotify();
  }

  void setMobileDrawerOpen(bool open) {
    if (_mobileDrawerOpen == open) return;
    _mobileDrawerOpen = open;
    _safeNotify();
  }

  // Navigation
  void navigate(AppRoute route, {bool replace = false}) {
    _mobileDrawerOpen = false;
    if (replace && _routeStack.isNotEmpty) {
      _routeStack[_routeStack.length - 1] = route;
    } else {
      _routeStack.add(route);
      if (_routeStack.length > 30) {
        _routeStack.removeAt(1);
      }
    }
    _safeNotify();
    _trackCurrentScreen();
  }

  void _trackCurrentScreen() {
    if (_routeStack.isEmpty) return;
    final route = _routeStack.last;
    AppAnalytics.trackScreenView(
      route.analyticsPath,
      screenClass: route.analyticsClass,
    );
  }

  void goHome() {
    _mobileDrawerOpen = false;
    _navCounter += 1;
    _routeStack
      ..clear()
      ..add(AppRoute(type: AppRouteType.home, navKey: _navCounter));
    _safeNotify();
    _trackCurrentScreen();
  }

  void openPage(AppRouteType type) {
    _navCounter += 1;
    navigate(AppRoute(type: type, navKey: _navCounter));
  }

  void openResults({String? query, int? topicId, String? topicName}) {
    _navCounter += 1;
    navigate(
      AppRoute(
        type: AppRouteType.results,
        navKey: _navCounter,
        query: query,
        topicId: topicId,
        topicName: topicName,
      ),
    );
  }

  void openArticle(ArticleData article) {
    _navCounter += 1;
    navigate(
      AppRoute(
        type: AppRouteType.articleDetail,
        navKey: _navCounter,
        article: article,
        articleId: article.id,
      ),
    );
  }

  bool goBack() {
    if (_routeStack.length <= 1) return false;
    _routeStack.removeLast();
    _safeNotify();
    _trackCurrentScreen();
    return true;
  }

  // Modals
  void openAuthDialog({
    AuthDialogMode mode = AuthDialogMode.signIn,
    bool sessionExpiredHint = false,
    String? prefillEmail,
  }) {
    _mobileDrawerOpen = false;
    _authDialogMode = mode;
    _authSessionExpiredHint = sessionExpiredHint;
    _authPrefillEmail = prefillEmail;
    _authDialogOpen = true;
    _safeNotify();
  }

  void closeAuthDialog() {
    if (!_authDialogOpen) return;
    _authDialogOpen = false;
    _authSessionExpiredHint = false;
    _safeNotify();
  }

  void openProfileDialog() {
    if (mustChangePassword) {
      _forcePasswordDialogOpen = true;
      _safeNotify();
      return;
    }
    _mobileDrawerOpen = false;
    _profileDialogOpen = true;
    _safeNotify();
  }

  void closeProfileDialog() {
    if (!_profileDialogOpen) return;
    _profileDialogOpen = false;
    _safeNotify();
  }

  void openContactDialog() {
    _mobileDrawerOpen = false;
    _contactDialogOpen = true;
    _safeNotify();
  }

  void closeContactDialog() {
    if (!_contactDialogOpen) return;
    _contactDialogOpen = false;
    _safeNotify();
  }

  // Auth transitions
  void handleAuthSuccess(
    AuthTokenResult result, {
    String? usedPassword,
    String? toastMessage,
  }) {
    _user = AuthStorage.currentAppUser;
    _authDialogOpen = false;
    _authSessionExpiredHint = false;
    ApiClient.clearGetCache();
    _profileRequestGeneration += 1;
    _profileInFlight = null;
    _profileInFlightUserId = null;
    _profileMissing = false;
    _profileError = null;

    if (result.mustChangePassword) {
      _userProfile = null;
      _profileLoading = false;
      _pendingTempPassword = usedPassword ?? '';
      _forcePasswordDialogOpen = true;
      showToast(t('temp_password_change_required_toast'), type: ToastType.info);
    } else {
      _userProfile = ProfileStorage.read(_user?.userId);
      _pendingTempPassword = '';
      _forcePasswordDialogOpen = false;
      showToast(
        toastMessage ?? t('signed_in_successfully'),
        type: ToastType.success,
      );
      final cachedForUser = FeedCacheStorage.readHomeArticles(
        userId: _user?.userId,
        language: _language,
      );
      if (cachedForUser != null &&
          cachedForUser.data.isNotEmpty &&
          haveArticlesChanged(_homeArticles, cachedForUser.data)) {
        _homeArticles = cachedForUser.data;
        _homeLoading = false;
      }
      unawaited(refreshHomeData(silent: true));
      unawaited(loadTopics(reset: true));
      unawaited(refreshAds(silent: true));
      unawaited(refreshUserProfile(force: true, expectedUserId: _user?.userId));
    }
    _safeNotify();
  }

  Future<AuthTokenResult> completeOAuthCodeLogin(
    OAuthProvider provider, {
    required String code,
    required String redirectUri,
  }) async {
    final result = provider == OAuthProvider.linkedin
        ? await AuthRepository.exchangeLinkedInCode(
            code: code,
            redirectUri: redirectUri,
          )
        : await AuthRepository.exchangeGoogleCode(
            code: code,
            redirectUri: redirectUri,
          );
    handleAuthSuccess(result);
    goHome();
    return result;
  }

  Future<AuthTokenResult> loginWithTelegramWidget(
    TelegramWidgetUser payload,
  ) async {
    final result = await AuthRepository.loginWithTelegramWidget(payload);
    final displayName = result.user.displayName;
    final toastMsg = (displayName.isNotEmpty && displayName != 'User')
        ? t('telegram_signed_in_as', {'name': displayName})
        : t('telegram_signed_in');
    handleAuthSuccess(result, toastMessage: toastMsg);
    goHome();
    return result;
  }

  void handlePasswordChanged(AuthTokenResult result) {
    _user = AuthStorage.currentAppUser;
    _pendingTempPassword = '';
    _forcePasswordDialogOpen = false;
    _userProfile = ProfileStorage.read(_user?.userId);
    showToast(t('password_updated_unlocked'), type: ToastType.success);
    unawaited(loadTopics(reset: true));
    unawaited(refreshAds(silent: true));
    unawaited(refreshUserProfile(force: true, expectedUserId: _user?.userId));
    _safeNotify();
  }

  Future<void> syncUserFromProfile(UserProfile profile) async {
    final existing = AuthStorage.userSummary;
    final updated = AuthUserSummary(
      userId: profile.userId.isNotEmpty
          ? profile.userId
          : (existing?.userId ?? ''),
      username: profile.username.isNotEmpty
          ? profile.username
          : (existing?.username ?? ''),
      email: profile.email.isNotEmpty ? profile.email : existing?.email,
      role: profile.role,
      isActive: profile.isActive,
      isVerified: profile.isVerified,
      mustChangePassword: AuthStorage.mustChangePassword,
      firstName: profile.firstName,
      lastName: profile.lastName,
      avatarUrl: profile.avatarUrl,
    );
    _userProfile = profile;
    _profileMissing = false;
    _profileError = null;
    await ProfileStorage.save(profile, userId: updated.userId);
    await AuthStorage.updateUser(updated);
    _user = AuthStorage.currentAppUser;
    _safeNotify();
  }

  Future<void> signOut() async {
    _clearProfileState();
    await AuthStorage.clear();
    _user = null;
    _topics = const [];
    _topicsTotal = 0;
    _forcePasswordDialogOpen = false;
    _pendingTempPassword = '';
    _profileDialogOpen = false;
    _mobileDrawerOpen = false;
    ApiClient.clearGetCache();
    final cachedAnon = FeedCacheStorage.readHomeArticles(language: _language);
    if (cachedAnon != null &&
        cachedAnon.data.isNotEmpty &&
        haveArticlesChanged(_homeArticles, cachedAnon.data)) {
      _homeArticles = cachedAnon.data;
      _homeLoading = false;
    }
    unawaited(refreshHomeData(silent: true));
    unawaited(refreshAds(silent: true));
    _safeNotify();
  }

  Future<void> deleteAccount() async {
    final targetUserId = _user?.userId ?? AuthStorage.userSummary?.userId;
    await AuthRepository.deleteAccount();
    if (targetUserId != null && targetUserId.isNotEmpty) {
      await ProfileStorage.clear(userId: targetUserId);
    }
    await signOut();
    showToast(t('profile_account_deleted'), type: ToastType.success);
  }

  // Feeds
  Future<void> refreshHomeData({
    bool silent = false,
    LanguageCode? overrideLanguage,
  }) async {
    final scopeUserId = _user?.userId;
    final activeLang = overrideLanguage ?? _language;
    ApiClient.setLanguage(activeLang.code);
    if (overrideLanguage == null && _homeArticles.isEmpty) {
      final cached = FeedCacheStorage.readHomeArticles(
        userId: scopeUserId,
        language: activeLang,
      );
      if (cached != null && cached.data.isNotEmpty) {
        _homeArticles = cached.data;
        _homeLoading = false;
        silent = true;
        _safeNotify();
      }
    }

    if (!silent) {
      ApiClient.clearGetCache();
      _homeLoading = true;
      _homeError = null;
      _safeNotify();
    }

    final reqId = ++_homeRequestId;
    var changed = !silent;
    try {
      final res = await NewsRepository.latest(
        page: 1,
        limit: 12,
        explain: true,
        languageCode: activeLang.code,
      );
      if (_disposed || reqId != _homeRequestId) return;
      final incoming = res.data;
      _homeError = null;
      if (incoming.isNotEmpty) {
        unawaited(
          FeedCacheStorage.writeHomeArticles(
            incoming,
            userId: scopeUserId,
            language: activeLang,
          ),
        );
        if (haveArticlesChanged(_homeArticles, incoming)) {
          _homeArticles = incoming;
          changed = true;
        }
      } else if (_homeArticles.isEmpty) {
        _homeArticles = const [];
        changed = true;
      }
    } catch (e) {
      if (_disposed || reqId != _homeRequestId) return;
      if (_homeArticles.isEmpty) {
        _homeError = e.toString();
        changed = true;
      }
    } finally {
      if (reqId == _homeRequestId && _homeLoading) {
        _homeLoading = false;
        changed = true;
      }
      if (changed && reqId == _homeRequestId) _safeNotify();
    }
  }

  Future<void> refreshPartners({bool silent = false}) async {
    if (!silent) {
      _partnersLoading = true;
      _partnersError = null;
      _safeNotify();
    }
    final reqId = ++_partnersRequestId;
    var changed = !silent;
    try {
      final res = await NewsRepository.partners(page: 1, limit: 20);
      if (_disposed || reqId != _partnersRequestId) return;
      final items = res.data?.items ?? const <PartnerItem>[];
      _partnersError = null;
      if (items.isNotEmpty) {
        unawaited(FeedCacheStorage.writePartners(items));
        if (havePartnersChanged(_partners, items)) {
          _partners = items;
          changed = true;
        }
      } else if (_partners.isEmpty) {
        _partners = const [];
        changed = true;
      }
    } catch (e) {
      if (_disposed || reqId != _partnersRequestId) return;
      if (_partners.isEmpty) {
        _partnersError = e.toString();
        changed = true;
      }
    } finally {
      if (reqId == _partnersRequestId && _partnersLoading) {
        _partnersLoading = false;
        changed = true;
      }
      if (changed && reqId == _partnersRequestId) _safeNotify();
    }
  }

  // Topics
  Future<void> loadTopics({bool reset = true}) async {
    if (!isAuthenticated || mustChangePassword) return;
    if (reset) {
      _topicsLoading = true;
      _safeNotify();
    } else {
      if (_topicsLoadingMore || !hasMoreTopics) return;
      _topicsLoadingMore = true;
      _safeNotify();
    }

    try {
      final offset = reset ? 0 : _topics.length;
      final res = await TopicRepository.topics(
        limit: _topicsPageSize,
        offset: offset,
      );
      final pageItems = res.data?.items ?? const <TopicItem>[];
      _topicsTotal = res.data?.total ?? (offset + pageItems.length);
      if (reset) {
        _topics = pageItems;
      } else {
        final existingIds = _topics.map((e) => e.id).toSet();
        _topics = [
          ..._topics,
          ...pageItems.where((item) => !existingIds.contains(item.id)),
        ];
      }
    } catch (_) {
      // Silently ignore; topics retry on recovery or next open
    } finally {
      _topicsLoading = false;
      _topicsLoadingMore = false;
      _safeNotify();
    }
  }

  Future<bool> deleteTopic(TopicItem topic) async {
    final id = topic.id;
    if (id == null) return false;
    try {
      await TopicRepository.deleteTopic(id);
      _topics = _topics.where((item) => item.id != id).toList();
      if (_topicsTotal > 0) _topicsTotal -= 1;
      showToast(
        t('topic_deleted', {'topic': topic.displayLabel}),
        type: ToastType.success,
      );
      if (currentRoute.type == AppRouteType.results &&
          currentRoute.topicId == id) {
        goHome();
      } else {
        _safeNotify();
      }
      return true;
    } catch (_) {
      showToast(t('topic_delete_failed'), type: ToastType.error);
      return false;
    }
  }

  // Ads
  Future<void> refreshAds({bool silent = false}) async {
    if (!silent) {
      _adsLoading = true;
      _safeNotify();
    }
    var changed = !silent;
    try {
      final config = await AdsRepository.getConfig();
      _adsConfig = config;
      changed = true;
      if (!isAuthenticated) {
        unawaited(FeedCacheStorage.writeAnonAdsConfig(config));
      }
    } catch (_) {
      // Keep existing or null ads config
    } finally {
      if (_adsLoading) {
        _adsLoading = false;
        changed = true;
      }
      if (changed) _safeNotify();
    }
  }

  Future<UserAdPreference?> updateAdPreference(bool userAdsEnabled) async {
    try {
      final pref = await AdsRepository.updatePreference(
        userAdsEnabled: userAdsEnabled,
      );
      ApiClient.clearGetCache();
      if (_adsConfig != null) {
        _adsConfig = _adsConfig!.copyWith(
          adsEnabled: pref.effectiveAdsEnabled,
          globalAdsEnabled: pref.globalAdsEnabled,
          userAdsEnabled: pref.userAdsEnabled,
          adminAdsDisabled: pref.adminAdsDisabled,
        );
      }
      showToast(t('ads_preference_updated'), type: ToastType.success);
      _safeNotify();
      unawaited(refreshAds(silent: true));
      return pref;
    } catch (_) {
      showToast(t('ads_preference_update_failed'), type: ToastType.error);
      return null;
    }
  }

  // Toasts
  void showToast(String message, {ToastType type = ToastType.info}) {
    final id = _toastCounter++;
    _toasts.add(ToastItem(id: id, message: message, type: type));
    if (_toasts.length > 3) {
      _toasts.removeAt(0);
    }
    _safeNotify();
    late Timer timer;
    timer = Timer(const Duration(seconds: 4), () {
      _toastTimers.remove(timer);
      dismissToast(id);
    });
    _toastTimers.add(timer);
  }

  void dismissToast(int id) {
    final before = _toasts.length;
    _toasts.removeWhere((item) => item.id == id);
    if (_toasts.length != before) {
      _safeNotify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _connectivitySub?.cancel();
    _deepLinkSub?.cancel();
    _offlineProbeTimer?.cancel();
    _reconnectedBannerTimer?.cancel();
    _deferredSettingsTimer?.cancel();
    for (final timer in _toastTimers) {
      timer.cancel();
    }
    _toastTimers.clear();
    super.dispose();
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({
    super.key,
    required AppState state,
    required super.child,
  }) : super(notifier: state);

  static AppState of(BuildContext context, {bool listen = true}) {
    final scope = listen
        ? context.dependOnInheritedWidgetOfExactType<AppScope>()
        : context.getElementForInheritedWidgetOfExactType<AppScope>()?.widget
            as AppScope?;
    assert(scope != null, 'AppScope not found in widget tree.');
    return scope!.notifier!;
  }
}

extension AppStateBuildContext on BuildContext {
  AppState get appState => AppScope.of(this, listen: true);
  AppState get appStateRead => AppScope.of(this, listen: false);
}
