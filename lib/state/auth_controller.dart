import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/storage_service.dart';
import '../models/app_models.dart';
import '../repositories/member_repository.dart';

class AuthController extends ChangeNotifier {
  AuthController(this._repository, this._storage);

  final MemberRepository _repository;
  final StorageService _storage;

  MemberUser? _user;
  bool _busy = false;
  String? _error;
  bool _bootstrapped = false;
  Future<void>? _sessionCleanup;

  MemberUser? get user => _user;
  bool get busy => _busy;
  String? get error => _error;
  bool get bootstrapped => _bootstrapped;
  bool get isSignedIn => _user != null;
  bool get isGuest => _user?.isGuest ?? false;
  bool get needsPasswordChange => _user?.needChangePassword ?? false;

  Future<void> bootstrap() async {
    final storedSession = await Future.wait<Object?>([
      _storage.readToken(),
      _storage.readCachedUser(),
    ]);
    final token = storedSession[0] as String?;
    if (token == null || token.isEmpty) {
      _user = null;
      _bootstrapped = true;
      notifyListeners();
      return;
    }
    final cachedUser = storedSession[1] as MemberUser?;
    _user =
        cachedUser ??
        const MemberUser(
          id: 1,
          account: '',
          nickname: '…',
          balance: 0,
          currency: 'CNY',
        );
    _error = null;
    _bootstrapped = true;
    notifyListeners();
    unawaited(_refreshBootstrappedUser());
  }

  Future<void> _refreshBootstrappedUser() async {
    try {
      _user = await _repository.getInfo();
      _error = null;
      await _cacheUser(_user!);
    } on ApiException catch (error) {
      _error = error.message;
      if (error.code == 401 || error.code == 10001) {
        await handleSessionExpired();
      }
    } catch (_) {
      // Keep the stored token on transient network errors so the user can retry.
    } finally {
      notifyListeners();
    }
  }

  Future<bool> login(String account, String password) async {
    await _sessionCleanup;
    return _runAuth(() => _repository.login(account.trim(), password));
  }

  Future<bool> guestLogin() async {
    await _sessionCleanup;
    return _runAuth(_repository.guestLogin);
  }

  Future<bool> _runAuth(Future<LoginResult> Function() action) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      final result = await action();
      if (result.token.isEmpty) {
        throw ApiException('登录响应缺少 token');
      }
      await _storage.writeToken(result.token);
      _user = result.user;
      await _cacheUser(result.user);
      return true;
    } on ApiException catch (error) {
      _error = error.message;
      return false;
    } catch (error) {
      _error = '$error';
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> refreshProfile() async {
    if (_user == null) return;
    try {
      _user = await _repository.getInfo();
      await _cacheUser(_user!);
      notifyListeners();
    } on ApiException catch (error) {
      _error = error.message;
      notifyListeners();
    }
  }

  void applyBalanceFromBet(BetPlacementResult result) {
    final current = _user;
    if (current == null) return;
    _user = current.copyWith(
      balance: result.balance,
      creditLimit: result.creditLimit > 0
          ? result.creditLimit
          : current.creditLimit,
      creditUsed: result.creditUsed,
    );
    unawaited(_cacheUser(_user!));
    notifyListeners();
  }

  Future<void> _cacheUser(MemberUser user) async {
    try {
      await _storage.writeCachedUser(user);
    } catch (_) {
      // Profile acceleration is best-effort and must not block authentication.
    }
  }

  Future<bool> changePassword(String password, String newPassword) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await _repository.changePassword(
        password: password,
        newPassword: newPassword,
      );
      _user = _user?.copyWith(needChangePassword: false);
      await refreshProfile();
      return true;
    } on ApiException catch (error) {
      _error = error.message;
      return false;
    } catch (error) {
      _error = '$error';
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    await _sessionCleanup;
    try {
      await _repository.logout();
    } catch (_) {
      // Local logout must succeed even when the network is unavailable.
    }
    await _storage.clearToken();
    _user = null;
    _error = null;
    notifyListeners();
  }

  Future<void> handleSessionExpired() {
    final cleanup = _sessionCleanup;
    if (cleanup != null) return cleanup;
    if (_user == null) return Future.value();
    final nextCleanup = _clearExpiredSession();
    _sessionCleanup = nextCleanup;
    return nextCleanup;
  }

  Future<void> _clearExpiredSession() async {
    _user = null;
    _error = null;
    _busy = false;
    try {
      await _storage.clearToken();
      await _storage.clearBetSelections();
    } finally {
      _sessionCleanup = null;
      notifyListeners();
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}
