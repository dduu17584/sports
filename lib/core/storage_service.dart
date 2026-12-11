import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_models.dart';

class StorageService {
  StorageService({FlutterSecureStorage? secureStorage})
    : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  static const _tokenKey = 'member_token';
  static const _guestTokenKey = 'member_guest_token';
  static const _localeKey = 'member_locale';
  static const _themeKey = 'member_theme';
  static const _betSlipKey = 'member_bet_slip';
  static const _cachedUserKey = 'member_profile_cache_v1';
  static const _sportsCachePrefix = 'member_sports_cache_v1:';

  final FlutterSecureStorage _secureStorage;
  late SharedPreferences _preferences;

  Future<void> init() async {
    _preferences = await SharedPreferences.getInstance();
  }

  Future<String?> readToken() async {
    return _secureStorage.read(key: _tokenKey);
  }

  Future<void> writeToken(String token) async {
    await _secureStorage.write(key: _tokenKey, value: token);
  }

  Future<void> clearToken() async {
    await _secureStorage.delete(key: _tokenKey);
    await _secureStorage.delete(key: _guestTokenKey);
    await _secureStorage.delete(key: _cachedUserKey);
    final sportsCacheKeys = _preferences
        .getKeys()
        .where((key) => key.startsWith(_sportsCachePrefix))
        .toList(growable: false);
    for (final key in sportsCacheKeys) {
      await _preferences.remove(key);
    }
  }

  Future<MemberUser?> readCachedUser() async {
    final raw = await _secureStorage.read(key: _cachedUserKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return MemberUser.fromJson(decoded);
      }
      if (decoded is Map<dynamic, dynamic>) {
        return MemberUser.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {
      // Ignore an outdated or corrupt profile snapshot.
    }
    return null;
  }

  Future<void> writeCachedUser(MemberUser user) async {
    await _secureStorage.write(
      key: _cachedUserKey,
      value: jsonEncode(user.toJson()),
    );
  }

  Map<String, dynamic>? readSportsCache({
    required String scope,
    required String tab,
  }) {
    final raw = _preferences.getString('$_sportsCachePrefix$scope:$tab');
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map<dynamic, dynamic>) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {
      // Ignore a corrupt cache and continue with the network request.
    }
    return null;
  }

  Future<void> writeSportsCache({
    required String scope,
    required String tab,
    required Map<String, dynamic> value,
  }) async {
    await _preferences.setString(
      '$_sportsCachePrefix$scope:$tab',
      jsonEncode(value),
    );
  }

  String get localeCode => _preferences.getString(_localeKey) ?? 'zh-CN';

  Future<void> setLocaleCode(String value) async {
    await _preferences.setString(_localeKey, value);
  }

  String get themeCode => _preferences.getString(_themeKey) ?? 'light';

  Future<void> setThemeCode(String value) async {
    await _preferences.setString(_themeKey, value);
  }

  List<BetSelection> readBetSelections() {
    final raw = _preferences.getString(_betSlipKey);
    if (raw == null || raw.isEmpty) {
      return const [];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List<dynamic>) {
        return decoded
            .whereType<Map<String, dynamic>>()
            .map(BetSelection.fromJson)
            .toList(growable: false);
      }
    } catch (_) {
      // Corrupt local slip is ignored.
    }
    return const [];
  }

  Future<void> writeBetSelections(List<BetSelection> selections) async {
    await _preferences.setString(
      _betSlipKey,
      jsonEncode(selections.map((selection) => selection.toJson()).toList()),
    );
  }

  Future<void> clearBetSelections() async {
    await _preferences.remove(_betSlipKey);
  }
}
