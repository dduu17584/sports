import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'app_router.dart';
import 'core/api_client.dart';
import 'core/app_localizations.dart';
import 'core/http_overrides.dart';
import 'core/storage_service.dart';
import 'repositories/member_repository.dart';
import 'state/app_providers.dart';
import 'state/auth_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  installAppHttpOverrides();
  final storage = StorageService();
  await storage.init();
  final api = ApiClient(storage: storage);
  final repository = MemberRepository(api);
  final auth = AuthController(repository, storage);
  api.onUnauthorized = auth.handleSessionExpired;
  final locale = AppLocaleController(storage);
  await auth.bootstrap();
  final router = createAppRouter(auth);

  runApp(
    ProviderScope(
      overrides: [
        storageProvider.overrideWithValue(storage),
        apiClientProvider.overrideWithValue(api),
        authControllerProvider.overrideWith((ref) => auth),
        localeControllerProvider.overrideWith((ref) => locale),
      ],
      child: SportsPredictionApp(router: router),
    ),
  );
}
