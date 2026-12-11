import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_client.dart';
import '../core/app_localizations.dart';
import '../core/app_update.dart';
import '../core/storage_service.dart';
import '../repositories/member_repository.dart';
import 'auth_controller.dart';
import 'bet_slip_controller.dart';
import 'sports_controller.dart';
import 'theme_controller.dart';

final storageProvider = Provider<StorageService>(
  (ref) => throw UnimplementedError('StorageService must be overridden'),
);

final apiClientProvider = Provider<ApiClient>(
  (ref) => throw UnimplementedError('ApiClient must be overridden'),
);

final authControllerProvider = ChangeNotifierProvider<AuthController>(
  (ref) => throw UnimplementedError('AuthController must be overridden'),
);

final localeControllerProvider = ChangeNotifierProvider<AppLocaleController>(
  (ref) => throw UnimplementedError('AppLocaleController must be overridden'),
);

final themeControllerProvider = ChangeNotifierProvider<AppThemeController>(
  (ref) => AppThemeController(ref.watch(storageProvider)),
);

final memberRepositoryProvider = Provider<MemberRepository>(
  (ref) => MemberRepository(ref.watch(apiClientProvider)),
);

final appUpdateServiceProvider = Provider<AppUpdateService>(
  (ref) => AppUpdateService(ref.watch(apiClientProvider)),
);

final betSlipControllerProvider = ChangeNotifierProvider<BetSlipController>((
  ref,
) {
  final controller = BetSlipController(
    auth: ref.watch(authControllerProvider),
    repository: ref.watch(memberRepositoryProvider),
    storage: ref.watch(storageProvider),
  );
  controller.restore();
  return controller;
});

final sportsControllerProvider =
    ChangeNotifierProvider.autoDispose<SportsController>((ref) {
      final controller = SportsController(
        ref.watch(memberRepositoryProvider),
        storage: ref.watch(storageProvider),
        cacheScope: 'member',
      );
      controller.restoreCache();
      return controller..load();
    });
