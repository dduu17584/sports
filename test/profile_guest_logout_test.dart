import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sportsprediction_mobile/core/api_client.dart';
import 'package:sportsprediction_mobile/core/storage_service.dart';
import 'package:sportsprediction_mobile/models/app_models.dart';
import 'package:sportsprediction_mobile/repositories/member_repository.dart';
import 'package:sportsprediction_mobile/screens/profile_screens.dart';
import 'package:sportsprediction_mobile/state/app_providers.dart';
import 'package:sportsprediction_mobile/state/auth_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('guest profile exposes logout and exits to login', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final storage = StorageService();
    await storage.init();
    final repository = MemberRepository(ApiClient(storage: storage));
    final auth = _GuestAuthController(repository, storage);
    final router = GoRouter(
      initialLocation: '/profile',
      refreshListenable: auth,
      redirect: (context, state) {
        if (!auth.isSignedIn && state.uri.path != '/login') return '/login';
        if (auth.isSignedIn && state.uri.path == '/login') return '/profile';
        return null;
      },
      routes: [
        GoRoute(
          path: '/profile',
          builder: (_, _) => const Scaffold(body: ProfileScreen()),
        ),
        GoRoute(
          path: '/login',
          builder: (_, _) => const Scaffold(body: Text('Login page')),
        ),
        GoRoute(
          path: '/records',
          builder: (_, _) => const Scaffold(body: Text('Records page')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith((ref) => auth),
          storageProvider.overrideWithValue(storage),
          memberRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('投注记录'), findsOneWidget);
    await tester.tap(find.text('投注记录'));
    await tester.pumpAndSettle();
    expect(find.text('Records page'), findsOneWidget);

    router.go('/profile');
    await tester.pumpAndSettle();
    expect(find.text('退出游客模式'), findsOneWidget);
    await tester.tap(find.text('退出游客模式'));
    await tester.pumpAndSettle();

    expect(auth.logoutCalled, isTrue);
    expect(find.text('Login page'), findsOneWidget);
  });
}

class _GuestAuthController extends AuthController {
  _GuestAuthController(super._repository, super._storage);

  bool logoutCalled = false;
  bool _signedIn = true;

  @override
  MemberUser? get user => _signedIn
      ? const MemberUser(
          id: 0,
          account: '',
          nickname: '游客',
          balance: 100000,
          currency: 'CNY',
        )
      : null;

  @override
  bool get isSignedIn => _signedIn;

  @override
  bool get isGuest => _signedIn;

  @override
  bool get needsPasswordChange => false;

  @override
  Future<void> logout() async {
    logoutCalled = true;
    _signedIn = false;
    notifyListeners();
  }
}
