import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/app_localizations.dart';
import 'core/app_theme.dart';
import 'state/app_providers.dart';

class SportsPredictionApp extends ConsumerWidget {
  const SportsPredictionApp({super.key, required this.router});

  final GoRouter router;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeControllerProvider).locale;
    final appTheme = ref.watch(themeControllerProvider);
    final theme = AppTheme.build(appTheme.themeId);
    return MaterialApp.router(
      title: 'SportsPrediction',
      debugShowCheckedModeBanner: false,
      theme: theme,
      darkTheme: theme,
      themeMode: theme.brightness == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light,
      themeAnimationDuration: const Duration(milliseconds: 280),
      themeAnimationCurve: Curves.easeOutCubic,
      locale: locale,
      supportedLocales: const [
        Locale('zh', 'CN'),
        Locale('zh', 'TW'),
        Locale('en'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        AppStringsDelegate(),
      ],
      routerConfig: router,
      builder: (context, child) {
        final media = MediaQuery.of(context);
        final localizedChild = KeyedSubtree(
          key: ValueKey(locale.toLanguageTag()),
          child: child ?? const SizedBox.shrink(),
        );
        return MediaQuery(
          data: media.copyWith(
            textScaler: media.textScaler.clamp(
              minScaleFactor: 0.9,
              maxScaleFactor: 1.25,
            ),
          ),
          child: localizedChild,
        );
      },
    );
  }
}
