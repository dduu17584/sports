import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sportsprediction_mobile/core/api_client.dart';
import 'package:sportsprediction_mobile/core/storage_service.dart';
import 'package:sportsprediction_mobile/models/app_models.dart';
import 'package:sportsprediction_mobile/repositories/member_repository.dart';
import 'package:sportsprediction_mobile/state/auth_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'bootstrap shows cached profile before profile refresh completes',
    () async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final storage = StorageService();
      await storage.init();
      await storage.writeToken('stored-token');
      await storage.writeCachedUser(_user(nickname: 'Cached', balance: 100));

      final gate = Completer<MemberUser>();
      final repository = _BootstrapRepository(
        ApiClient(storage: storage),
        gate.future,
      );
      final controller = AuthController(repository, storage);

      final stopwatch = Stopwatch()..start();
      await controller.bootstrap();
      stopwatch.stop();

      expect(stopwatch.elapsed, lessThan(const Duration(milliseconds: 500)));
      expect(controller.user?.nickname, 'Cached');
      expect(controller.user?.balance, 100);
      expect(repository.infoRequests, 1);

      gate.complete(_user(nickname: 'Fresh', balance: 200));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(controller.user?.nickname, 'Fresh');
      expect(controller.user?.balance, 200);
    },
  );
}

class _BootstrapRepository extends MemberRepository {
  _BootstrapRepository(super.api, this.profileFuture);

  final Future<MemberUser> profileFuture;
  int infoRequests = 0;

  @override
  Future<MemberUser> getInfo() {
    infoRequests += 1;
    return profileFuture;
  }
}

MemberUser _user({required String nickname, required double balance}) {
  return MemberUser(
    id: 7,
    account: 'member',
    nickname: nickname,
    balance: balance,
    currency: 'CNY',
  );
}
