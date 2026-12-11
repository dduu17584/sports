import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sportsprediction_mobile/app.dart';
import 'package:sportsprediction_mobile/app_router.dart';
import 'package:sportsprediction_mobile/core/api_client.dart';
import 'package:sportsprediction_mobile/core/app_localizations.dart';
import 'package:sportsprediction_mobile/core/app_update.dart';
import 'package:sportsprediction_mobile/core/storage_service.dart';
import 'package:sportsprediction_mobile/models/app_models.dart';
import 'package:sportsprediction_mobile/repositories/member_repository.dart';
import 'package:sportsprediction_mobile/state/app_providers.dart';
import 'package:sportsprediction_mobile/state/auth_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  test(
    'authenticated 401 clears the session and maps the error to auth expiry',
    () async {
      final storage = StorageService();
      await storage.init();
      final adapter = _UnauthorizedAdapter();
      final api = ApiClient(
        storage: storage,
        baseUrl: 'https://example.test/api',
        httpClientAdapter: adapter,
      );
      final auth = AuthController(_LoginRepository(api), storage);
      expect(await auth.login('member', 'secret'), isTrue);
      expect(auth.isSignedIn, isTrue);

      final callbackDone = Completer<void>();
      var callbackCount = 0;
      api.onUnauthorized = () async {
        callbackCount += 1;
        await auth.handleSessionExpired();
        callbackDone.complete();
      };

      await expectLater(
        api.get('/member/info'),
        throwsA(
          isA<ApiException>()
              .having((error) => error.code, 'code', 401)
              .having((error) => error.message, 'message', '会话已过期，请重新登录'),
        ),
      );
      await callbackDone.future.timeout(const Duration(seconds: 2));

      expect(callbackCount, 1);
      expect(auth.isSignedIn, isFalse);
      expect(await storage.readToken(), isNull);
      expect(
        adapter.requests.single.headers['Authorization'],
        'Bearer authenticated-token',
      );
    },
  );

  test(
    'unauthenticated 401 does not invalidate a signed-out session',
    () async {
      final storage = StorageService();
      await storage.init();
      final api = ApiClient(
        storage: storage,
        baseUrl: 'https://example.test/api',
        httpClientAdapter: _UnauthorizedAdapter(),
      );
      var callbackCount = 0;
      api.onUnauthorized = () async {
        callbackCount += 1;
      };

      await expectLater(
        api.get('/member/info'),
        throwsA(isA<ApiException>().having((error) => error.code, 'code', 401)),
      );
      await Future<void>.delayed(Duration.zero);

      expect(callbackCount, 0);
    },
  );

  test('session expiry cleanup is idempotent', () async {
    final storage = StorageService();
    await storage.init();
    final api = ApiClient(storage: storage);
    final auth = AuthController(_LoginRepository(api), storage);
    expect(await auth.login('member', 'secret'), isTrue);
    var notifications = 0;
    auth.addListener(() => notifications += 1);

    await Future.wait([
      auth.handleSessionExpired(),
      auth.handleSessionExpired(),
    ]);

    expect(auth.isSignedIn, isFalse);
    expect(await storage.readToken(), isNull);
    expect(notifications, 1);
  });

  testWidgets('session expiry refreshes a protected route to login', (
    tester,
  ) async {
    final storage = StorageService();
    await storage.init();
    final api = ApiClient(storage: storage);
    final repository = _LoginRepository(api);
    final auth = AuthController(repository, storage);
    final locale = AppLocaleController(storage);
    expect(await auth.login('member', 'secret'), isTrue);
    final router = createAppRouter(auth);
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageProvider.overrideWithValue(storage),
          apiClientProvider.overrideWithValue(api),
          authControllerProvider.overrideWith((ref) => auth),
          localeControllerProvider.overrideWith((ref) => locale),
          memberRepositoryProvider.overrideWithValue(repository),
          appUpdateServiceProvider.overrideWithValue(_NoUpdateService(api)),
        ],
        child: SportsPredictionApp(router: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(router.routerDelegate.currentConfiguration.uri.path, '/sport');

    await auth.handleSessionExpired();
    await tester.pumpAndSettle();

    expect(router.routerDelegate.currentConfiguration.uri.path, '/login');
  });
}

class _LoginRepository extends MemberRepository {
  _LoginRepository(super.api);

  @override
  Future<LoginResult> login(String account, String password) async {
    return const LoginResult(
      token: 'authenticated-token',
      user: MemberUser(
        id: 7,
        account: 'member',
        nickname: 'Member',
        balance: 100,
        currency: 'CNY',
      ),
    );
  }

  @override
  Future<SportSections> getSportSections(String tab) async {
    return const SportSections(live: [], pre: []);
  }

  @override
  Future<List<LeagueNav>> getLeagueNavs(String tab) async {
    return const [];
  }
}

class _NoUpdateService extends AppUpdateService {
  _NoUpdateService(super.api);

  @override
  Future<AppUpdateInfo?> checkForUpdate() async => null;
}

class _UnauthorizedAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode({'code': 7, 'data': null, 'msg': '会话已过期，请重新登录'}),
      401,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
