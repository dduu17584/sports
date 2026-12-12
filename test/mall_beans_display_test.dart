import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sportsprediction_mobile/core/api_client.dart';
import 'package:sportsprediction_mobile/core/app_localizations.dart';
import 'package:sportsprediction_mobile/core/storage_service.dart';
import 'package:sportsprediction_mobile/models/app_models.dart';
import 'package:sportsprediction_mobile/repositories/member_repository.dart';
import 'package:sportsprediction_mobile/screens/mall_screens.dart';
import 'package:sportsprediction_mobile/state/app_providers.dart';
import 'package:sportsprediction_mobile/state/auth_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('mall header uses the member available prediction beans', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final storage = StorageService();
    await storage.init();
    final api = ApiClient(storage: storage);
    final repository = _MallRepository(api);
    final auth = _MallAuthController(
      repository,
      storage,
      initialUser: _user(limit: 1000, used: 900),
      refreshedUser: _user(limit: 1500, used: 100),
    );
    final locale = AppLocaleController(storage);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageProvider.overrideWithValue(storage),
          memberRepositoryProvider.overrideWithValue(repository),
          authControllerProvider.overrideWith((ref) => auth),
          localeControllerProvider.overrideWith((ref) => locale),
        ],
        child: const MaterialApp(home: Scaffold(body: MallScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1,400 竞猜豆'), findsOneWidget);
    expect(find.textContaining('999'), findsNothing);
  });
}

class _MallRepository extends MemberRepository {
  _MallRepository(super.api);

  @override
  Future<MallHome> getMallHome({int? categoryId}) async {
    return const MallHome(
      beans: 999,
      banners: [],
      categories: [],
      products: [],
    );
  }
}

class _MallAuthController extends AuthController {
  _MallAuthController(
    super._repository,
    super._storage, {
    required MemberUser initialUser,
    required this.refreshedUser,
  }) : _currentUser = initialUser;

  MemberUser? _currentUser;
  final MemberUser refreshedUser;

  @override
  MemberUser? get user => _currentUser;

  @override
  Future<void> refreshProfile() async {
    await Future<void>.delayed(Duration.zero);
    _currentUser = refreshedUser;
    notifyListeners();
  }
}

MemberUser _user({required double limit, required double used}) {
  return MemberUser(
    id: 7,
    account: 'member',
    nickname: 'Member',
    balance: 0,
    currency: 'CNY',
    accountKind: 'credit',
    creditLimit: limit,
    creditUsed: used,
  );
}
