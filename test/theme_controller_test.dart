import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sportsprediction_mobile/core/app_theme.dart';
import 'package:sportsprediction_mobile/core/storage_service.dart';
import 'package:sportsprediction_mobile/state/theme_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('theme defaults to light and persists selected theme', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = StorageService();
    await storage.init();

    final controller = AppThemeController(storage);
    expect(controller.themeId, AppThemeId.light);
    expect(AppTheme.build(controller.themeId).brightness, Brightness.light);

    await controller.setTheme(AppThemeId.warm);
    expect(AppTheme.activeId, AppThemeId.warm);
    expect(storage.themeCode, 'warm');

    final restored = AppThemeController(storage);
    expect(restored.themeId, AppThemeId.warm);

    addTearDown(() => AppTheme.select(AppThemeId.light));
  });

  test('all selectable themes have distinct surfaces', () {
    final surfaces = AppThemeId.values
        .map((id) => AppTheme.paletteFor(id).surface)
        .toSet();

    expect(surfaces.length, AppThemeId.values.length);
  });
}
