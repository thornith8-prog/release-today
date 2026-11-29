import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';

import 'core/app_binding.dart';
import 'core/navigation.dart';
import 'core/scroll_behavior.dart';
import 'core/theme.dart';
import 'core/translations.dart';
import 'controllers/app_controller.dart';
import 'router.dart';

class NewsAiApp extends StatefulWidget {
  const NewsAiApp({super.key});

  @override
  State<NewsAiApp> createState() => _NewsAiAppState();
}

class _NewsAiAppState extends State<NewsAiApp> {
  // Created once so rebuilds never reset navigation.
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _router = buildRouter();
    AppNav.router = _router;
  }

  @override
  Widget build(BuildContext context) {
    final languageCode = AppController.storedLanguageCode();

    return Obx(
      () => GetMaterialApp.router(
      title: 'Release Today',
      debugShowCheckedModeBanner: false,
      translations: AppTranslations(),
      locale: Locale(languageCode, languageCode == 'km' ? 'KH' : 'US'),
      fallbackLocale: const Locale('en', 'US'),
      theme: buildTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: switch (AppController.themeMode.value) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      scrollBehavior: const AppScrollBehavior(),
      initialBinding: AppBinding(),
      routeInformationParser: _router.routeInformationParser,
      routerDelegate: _router.routerDelegate,
      routeInformationProvider: _router.routeInformationProvider,
      backButtonDispatcher: _router.backButtonDispatcher,
      ),
    );
  }
}
