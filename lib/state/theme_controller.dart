import 'package:flutter/foundation.dart';

import '../core/app_theme.dart';
import '../core/storage_service.dart';

class AppThemeController extends ChangeNotifier {
  AppThemeController(this._storage)
    : _themeId = AppTheme.parse(_storage.themeCode) {
    AppTheme.select(_themeId);
  }

  final StorageService _storage;
  AppThemeId _themeId;

  AppThemeId get themeId => _themeId;

  Future<void> setTheme(AppThemeId value) async {
    if (_themeId == value) return;
    _themeId = value;
    AppTheme.select(value);
    notifyListeners();
    await _storage.setThemeCode(value.name);
  }
}
