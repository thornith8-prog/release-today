import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../core/storage.dart';
import '../data/models/auth_models.dart';
import '../data/repositories/auth_repository.dart';
import '../services/api_client.dart';
import 'topics_controller.dart';

class VerifyOtpOutcome {
  const VerifyOtpOutcome({
    required this.message,
    required this.signedIn,
  });

  final String message;
  final bool signedIn;
}

/// Global app state controller mirroring all React `AppContext` fixes:
/// - Orphaned session cleanup on boot when tokens are missing
/// - Session-expired callback synced with `ApiClient`
/// - Honest OTP verification (`signedIn: false` if auto-login password unavailable)
/// - Auto-clearing `activeTopicId` outside `/search` & `/topics/*`
/// - Redirecting to `/` if logging out while viewing a private `/topics/*` route
class AppController extends GetxController {
  AppController({
    required this.apiClient,
    required this.authRepository,
  });

  final ApiClient apiClient;
  final AuthRepository authRepository;

  final Rxn<AppUser> user = Rxn<AppUser>();
  final RxnInt activeTopicId = RxnInt();
  final Rx<ThemeMode> themeMode = ThemeMode.system.obs;
  final RxString languageCode = 'km'.obs;
  final RxBool sidebarOpen = true.obs;

  void Function(String query)? _searchSubmitHandler;

  @override
  void onInit() {
    super.onInit();
    _restoreSession();
    apiClient.setUserIdGetter(() => user.value?.userId);
    apiClient.setSessionExpiredHandler(() {
      logout();
      Get.showSnackbar(
        GetSnackBar(
          message: 'session_expired'.tr,
          duration: const Duration(seconds: 3),
        ),
      );
    });
  }

  @override
  void onClose() {
    apiClient.setSessionExpiredHandler(null);
    super.onClose();
  }

  void _restoreSession() {
    final stored = AuthStorage.user;
    final hasToken =
        (AuthStorage.accessToken?.isNotEmpty ?? false) ||
        (AuthStorage.refreshToken?.isNotEmpty ?? false);
    if (stored == null || !hasToken) {
      if (stored != null && !hasToken) {
        AuthStorage.clear();
      }
      user.value = null;
      return;
    }
    user.value = AppUser.fromSummary(stored);
  }

  void setActiveTopicId(int? id) {
    activeTopicId.value = id;
  }

  void onRouteChanged(String pathname) {
    final isChatRoute =
        pathname == '/search' || pathname.startsWith('/topics/');
    if (!isChatRoute) {
      activeTopicId.value = null;
    }
  }

  void registerSearchSubmitHandler(void Function(String query)? handler) {
    _searchSubmitHandler = handler;
  }

  void submitSearch(String rawQuery, {required void Function(String route) navigate}) {
    final q = rawQuery.trim();
    if (q.isEmpty) return;
    if (_searchSubmitHandler != null) {
      _searchSubmitHandler!(q);
      return;
    }
    final topic = activeTopicId.value;
    final params = <String, String>{'q': q};
    if (topic != null) {
      params['topicId'] = '$topic';
    }
    final uri = Uri(path: '/search', queryParameters: params);
    navigate(uri.toString());
  }

  void toggleSidebar() => sidebarOpen.toggle();

  void setThemeMode(ThemeMode mode) {
    themeMode.value = mode;
    Get.changeThemeMode(mode);
  }

  void setLanguage(String code) {
    languageCode.value = code;
    Get.updateLocale(
      code == 'en' ? const Locale('en', 'US') : const Locale('km', 'KH'),
    );
  }

  Future<AuthTokenResult> loginWithEmail(String email, String password) async {
    final tokenResult = await authRepository.login(email, password);
    apiClient.setAuthToken(tokenResult.accessToken);
    AuthStorage.saveToken(
      accessToken: tokenResult.accessToken,
      refreshToken: tokenResult.refreshToken,
      tokenType: tokenResult.tokenType,
      expiresInSeconds: tokenResult.expiresIn,
    );
    AuthStorage.saveUser(tokenResult.user);
    user.value = AppUser.fromSummary(tokenResult.user);
    if (Get.isRegistered<TopicsController>()) {
      Get.find<TopicsController>().loadTopics();
    }
    return tokenResult;
  }

  Future<AuthActionResult> registerWithEmail(String email, String password) {
    return authRepository.register(email, password);
  }

  Future<VerifyOtpOutcome> verifyEmailOtp(
    String email,
    String otpCode, {
    String? password,
  }) async {
    final result = await authRepository.verifyEmail(email, otpCode);
    if (password != null && password.isNotEmpty) {
      try {
        await loginWithEmail(email, password);
        return VerifyOtpOutcome(message: result.message, signedIn: true);
      } catch (_) {
        // Fall through to unauthenticated verified outcome
      }
    }
    return VerifyOtpOutcome(message: result.message, signedIn: false);
  }

  Future<String> resendVerificationOtp(String email) {
    return authRepository.resendOtp(email);
  }

  void logout({String? currentPath, VoidCallback? navigateHome}) {
    apiClient.setAuthToken(null);
    activeTopicId.value = null;
    AuthStorage.clear();
    user.value = null;
    if (Get.isRegistered<TopicsController>()) {
      Get.find<TopicsController>().clear();
    }
    final route = currentPath ?? Get.currentRoute;
    if (route.startsWith('/topics/')) {
      if (navigateHome != null) {
        navigateHome();
      } else {
        Get.offAllNamed('/');
      }
    }
  }
}
