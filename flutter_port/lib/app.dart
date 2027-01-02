import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/app_theme.dart';
import 'core/translations.dart';
import 'models/models.dart';
import 'screens/agent_screen.dart';
import 'screens/article_detail_screen.dart';
import 'screens/auth_callback_screen.dart';
import 'screens/for_fun_screen.dart';
import 'screens/home_screen.dart';
import 'screens/markets_screen.dart';
import 'screens/meeting_screen.dart';
import 'screens/memory_screen.dart';
import 'screens/more_screen.dart';
import 'screens/not_found_screen.dart';
import 'screens/results_screen.dart';
import 'screens/setting_screen.dart';
import 'screens/settings_screens.dart';
import 'screens/telegram_support_screen.dart';
import 'state/app_state.dart';
import 'widgets/app_shell.dart';
import 'widgets/splash_screen.dart';

/// Enables smooth drag scrolling with touch, mouse, trackpad, and stylus
/// across mobile, desktop (macOS/Windows/Linux), and web.
class _AppScrollBehavior extends MaterialScrollBehavior {
  const _AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.invertedStylus,
      };
}

class ReleaseTodayApp extends StatefulWidget {
  const ReleaseTodayApp({super.key});

  @override
  State<ReleaseTodayApp> createState() => _ReleaseTodayAppState();
}

class _ReleaseTodayAppState extends State<ReleaseTodayApp> {
  late final AppState _state;

  @override
  void initState() {
    super.initState();
    _state = AppState()..init();
  }

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: _state,
      child: AnimatedBuilder(
        animation: _state,
        builder: (context, _) {
          return MaterialApp(
            title: _state.language == LanguageCode.km
                ? 'Release Today – ស្វែងរកព័ត៌មាន AI និងព័ត៌មានទាន់ហេតុការណ៍'
                : 'Release Today – AI News Search & Breaking Headlines',
            debugShowCheckedModeBanner: false,
            scrollBehavior: const _AppScrollBehavior(),
            theme: AppTheme.light(christmas: _state.christmasTheme),
            darkTheme: AppTheme.dark(christmas: _state.christmasTheme),
            themeMode: _state.themeMode,
            builder: (ctx, child) {
              final isDark = Theme.of(ctx).brightness == Brightness.dark;
              final overlay = SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness:
                    isDark ? Brightness.light : Brightness.dark,
                statusBarBrightness:
                    isDark ? Brightness.dark : Brightness.light,
                systemNavigationBarColor: Colors.transparent,
                systemNavigationBarDividerColor: Colors.transparent,
                systemNavigationBarIconBrightness:
                    isDark ? Brightness.light : Brightness.dark,
              );
              final mq = MediaQuery.of(ctx);
              return AnnotatedRegion<SystemUiOverlayStyle>(
                value: overlay,
                child: MediaQuery(
                  data: mq.copyWith(
                    textScaler: mq.textScaler.clamp(
                      minScaleFactor: 0.85,
                      maxScaleFactor: 1.3,
                    ),
                  ),
                  child: child ?? const SizedBox.shrink(),
                ),
              );
            },
            home: BrandSplashOverlay(
              enabled: _state.currentRoute.type != AppRouteType.authCallback,
              child: const _RootRouter(),
            ),
          );
        },
      ),
    );
  }
}

class _RootRouter extends StatelessWidget {
  const _RootRouter();

  @override
  Widget build(BuildContext context) {
    final state = context.appState;
    final route = state.currentRoute;

    Widget page;
    var showBottomSearch = false;

    switch (route.type) {
      case AppRouteType.home:
        page = const HomeScreen();
        showBottomSearch = true;
        break;
      case AppRouteType.markets:
        page = const MarketsScreen();
        break;
      case AppRouteType.more:
        page = const MoreScreen();
        showBottomSearch = true;
        break;
      case AppRouteType.results:
        page = ResultsScreen(
          key: ValueKey(route.routeId),
          initialQuery: route.query,
          topicId: route.topicId,
          topicName: route.topicName,
        );
        break;
      case AppRouteType.articleDetail:
        page = ArticleDetailScreen(
          article: route.article ??
              ArticleData(
                id: route.articleId,
                title: route.articleId != null
                    ? state.t('article_number', {'id': route.articleId!})
                    : state.t('article'),
              ),
        );
        showBottomSearch = true;
        break;
      case AppRouteType.agent:
        page = const AgentScreen();
        break;
      case AppRouteType.forFun:
        page = const ForFunScreen();
        break;
      case AppRouteType.meeting:
        page = const MeetingScreen();
        break;
      case AppRouteType.memory:
        page = const MemoryScreen();
        break;
      case AppRouteType.settings:
        page = const SettingScreen();
        break;
      case AppRouteType.about:
        page = const AboutScreen();
        break;
      case AppRouteType.whatWeDo:
        page = const WhatWeDoScreen();
        break;
      case AppRouteType.terms:
        page = const TermsScreen();
        break;
      case AppRouteType.privacy:
        page = const PrivacyScreen();
        break;
      case AppRouteType.telegram:
        page = const TelegramSupportScreen();
        break;
      case AppRouteType.authCallback:
        return AuthCallbackScreen(
          key: ValueKey(route.routeId),
          callbackUri: route.callbackUri,
        );
      case AppRouteType.notFound:
        page = const NotFoundScreen();
        showBottomSearch = true;
        break;
    }

    return AppShell(
      showBottomSearch: showBottomSearch,
      child: page,
    );
  }
}
