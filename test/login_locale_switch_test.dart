import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sportsprediction_mobile/core/api_client.dart';
import 'package:sportsprediction_mobile/core/app_localizations.dart';
import 'package:sportsprediction_mobile/core/app_update.dart';
import 'package:sportsprediction_mobile/core/storage_service.dart';
import 'package:sportsprediction_mobile/repositories/member_repository.dart';
import 'package:sportsprediction_mobile/screens/auth_screens.dart';
import 'package:sportsprediction_mobile/state/app_providers.dart';
import 'package:sportsprediction_mobile/state/auth_controller.dart';
import 'package:sportsprediction_mobile/widgets/locale_switcher.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('login page replaces guest and registration with locale switch', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final storage = StorageService();
    await storage.init();
    final api = ApiClient(storage: storage);
    final repository = MemberRepository(api);
    final auth = AuthController(repository, storage);
    final locale = AppLocaleController(storage);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith((ref) => auth),
          localeControllerProvider.overrideWith((ref) => locale),
          storageProvider.overrideWithValue(storage),
          memberRepositoryProvider.overrideWithValue(repository),
          appUpdateServiceProvider.overrideWithValue(AppUpdateService(api)),
        ],
        child: const _LocalizedLoginHost(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('登录'), findsNWidgets(2));
    expect(find.textContaining('游客进入'), findsNothing);
    expect(find.text('注册 SportsPrediction'), findsNothing);
    expect(find.byType(LocaleSwitcher), findsOneWidget);

    await tester.tap(find.byType(LocaleSwitcher));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    expect(find.text('Sign in'), findsNWidgets(2));
    expect(find.text('Account'), findsOneWidget);
    expect(storage.localeCode, 'en');
  });
}

class _LocalizedLoginHost extends ConsumerWidget {
  const _LocalizedLoginHost();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeControllerProvider).locale;
    return MaterialApp(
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
      home: const LoginScreen(),
    );
  }
}
