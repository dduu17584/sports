import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../core/api_client.dart';
import '../core/storage_service.dart';
import '../models/app_models.dart';
import '../repositories/member_repository.dart';
import 'auth_controller.dart';

enum StakeLimitIssueType { single, round, parlay }

class StakeLimitIssue {
  const StakeLimitIssue({required this.type, required this.limit});

  final StakeLimitIssueType type;
  final double limit;
}

class BetSlipController extends ChangeNotifier {
  BetSlipController({
    required this._auth,
    required this._repository,
    required this._storage,
  });

  static const maxSelections = 10;
  static const defaultSingleBetLimit = 1000.0;
  static const defaultSingleRoundLimit = 3000.0;
  static const _uuid = Uuid();

  final AuthController _auth;
  final MemberRepository _repository;
  final StorageService _storage;

  final List<BetSelection> _selections = [];
  final Map<String, double> _singleStakes = {};
  final Map<String, StakeLimitIssue> _stakeIssues = {};
  String _mode = 'single';
  double _parlayStake = 100;
  StakeLimitIssue? _parlayIssue;
  bool _submitting = false;
  String? _lastError;
  String? _idempotencyKey;

  List<BetSelection> get selections => List.unmodifiable(_selections);
  Map<String, double> get singleStakes => Map.unmodifiable(_singleStakes);
  Map<String, StakeLimitIssue> get stakeIssues =>
      Map.unmodifiable(_stakeIssues);
  String get mode => _mode;
  double get parlayStake => _parlayStake;
  StakeLimitIssue? get parlayIssue => _parlayIssue;
  bool get submitting => _submitting;
  String? get lastError => _lastError;
  bool get hasLimitIssues => _parlayIssue != null || _stakeIssues.isNotEmpty;

  double stakeOf(String key) => _singleStakes[key] ?? 0;

  bool isSelected(String key) {
    return _selections.any((selection) => selection.key == key);
  }

  void syncLiveSelections(Iterable<SportMatch> matches) {
    final latest = {for (final match in matches) match.id: match};
    final latestOdds = <String, double>{};
    final latestOptions = <String, OddsOption>{};
    for (final match in matches) {
      for (final market in match.markets) {
        for (final option in market.options) {
          final key = betSelectionKey(match.id, market, option);
          latestOptions[key] = option;
          if (option.odds > 0) {
            latestOdds[key] = option.odds;
          }
        }
      }
    }
    var changed = false;
    var removedStopped = false;
    for (var index = _selections.length - 1; index >= 0; index--) {
      final selection = _selections[index];
      final match = latest[selection.matchId];
      final latestOption = latestOptions[selection.key];
      final stopped =
          match != null &&
          (!match.salable ||
              (latestOption != null && latestOption.status == 0));
      if (stopped) {
        _selections.removeAt(index);
        _singleStakes.remove(selection.key);
        _stakeIssues.remove(selection.key);
        _idempotencyKey = null;
        removedStopped = true;
        changed = true;
        continue;
      }
      final nextOdds = latestOdds[selection.key];
      final oddsChanged =
          nextOdds != null && nextOdds > 0 && nextOdds != selection.odds;
      var nextHome = selection.liveHomeScore;
      var nextAway = selection.liveAwayScore;
      if (selection.isHandicap && match?.stage == 'live') {
        nextHome = match?.score?.home ?? nextHome;
        nextAway = match?.score?.away ?? nextAway;
      }
      final scoreChanged =
          nextHome != selection.liveHomeScore ||
          nextAway != selection.liveAwayScore;
      if (!oddsChanged && !scoreChanged) continue;
      _selections[index] = selection.copyWithMarketSnapshot(
        odds: oddsChanged ? nextOdds : null,
        liveHomeScore: scoreChanged ? nextHome : null,
        liveAwayScore: scoreChanged ? nextAway : null,
      );
      changed = true;
    }
    if (!changed) return;
    if (removedStopped) {
      _lastError = '部分投注项已停盘或游戏维护，已自动移除';
      validateLimits();
    }
    notifyListeners();
    _persist();
  }

  Future<void> restore() async {
    _selections
      ..clear()
      ..addAll(_storage.readBetSelections());
    validateLimits();
    notifyListeners();
  }

  void setMode(String value) {
    if (value != 'single' && value != 'parlay') return;
    _mode = value;
    _idempotencyKey = null;
    validateLimits();
    notifyListeners();
    _persist();
  }

  bool toggleSelection(BetSelection selection) {
    _lastError = null;
    _idempotencyKey = null;
    final index = _selections.indexWhere((item) => item.key == selection.key);
    if (index >= 0) {
      _selections.removeAt(index);
      _singleStakes.remove(selection.key);
      _stakeIssues.remove(selection.key);
      validateLimits();
      notifyListeners();
      _persist();
      return false;
    }
    if (_selections.length >= maxSelections) {
      _lastError = '投注数量不能超过$maxSelections注';
      notifyListeners();
      return false;
    }
    _selections.add(selection);
    validateLimits();
    notifyListeners();
    _persist();
    return true;
  }

  void remove(String key) {
    _lastError = null;
    _idempotencyKey = null;
    _selections.removeWhere((selection) => selection.key == key);
    _singleStakes.remove(key);
    _stakeIssues.remove(key);
    validateLimits();
    notifyListeners();
    _persist();
  }

  void setSingleStake(String key, double value) {
    _idempotencyKey = null;
    _singleStakes[key] = double.parse(
      value.clamp(0, double.infinity).toStringAsFixed(2),
    );
    validateLimits();
    notifyListeners();
    _persist();
  }

  void setParlayStake(double value) {
    _idempotencyKey = null;
    _parlayStake = double.parse(
      value.clamp(0, double.infinity).toStringAsFixed(2),
    );
    validateLimits();
    notifyListeners();
    _persist();
  }

  PlayLimit effectiveLimit(BetSelection selection) {
    final user = _auth.user;
    if (user == null || user.isGuest) {
      return const PlayLimit(
        singleBetLimit: double.infinity,
        singleRoundLimit: double.infinity,
      );
    }
    MemberPlayLimit? configured;
    for (final item in user.playLimits) {
      if (item.playGroupId == selection.playGroupId) {
        configured = item;
        break;
      }
    }
    final single = configured != null && configured.singleBetLimit > 0
        ? configured.singleBetLimit
        : defaultSingleBetLimit;
    final round = configured != null && configured.singleRoundLimit > 0
        ? configured.singleRoundLimit
        : defaultSingleRoundLimit;
    return PlayLimit(
      singleBetLimit: single,
      singleRoundLimit: round < single ? single : round,
    );
  }

  double roundUsedExcluding(BetSelection selection) {
    return _selections
        .where(
          (item) =>
              item.key != selection.key &&
              item.matchId == selection.matchId &&
              item.playGroupId == selection.playGroupId,
        )
        .fold(0, (total, item) => total + stakeOf(item.key));
  }

  StakeLimitIssue? validateValue(BetSelection selection, double value) {
    final limit = effectiveLimit(selection);
    if (!limit.singleBetLimit.isFinite) return null;
    if (value > limit.singleBetLimit) {
      return StakeLimitIssue(
        type: StakeLimitIssueType.single,
        limit: limit.singleBetLimit,
      );
    }
    final roundTotal =
        roundUsedExcluding(selection) + value.clamp(0, double.infinity);
    if (roundTotal > limit.singleRoundLimit) {
      return StakeLimitIssue(
        type: StakeLimitIssueType.round,
        limit: limit.singleRoundLimit,
      );
    }
    return null;
  }

  double maxStakeFor(BetSelection selection) {
    final limit = effectiveLimit(selection);
    final remaining = limit.singleRoundLimit - roundUsedExcluding(selection);
    final amount = _auth.user?.amountValue ?? double.infinity;
    return <double>[limit.singleBetLimit, remaining, amount]
        .reduce((min, value) => value < min ? value : min)
        .clamp(0, double.infinity)
        .toDouble();
  }

  bool validateLimits() {
    _stakeIssues.clear();
    _parlayIssue = null;
    if (_auth.user == null || _auth.user!.isGuest) return false;

    if (_mode == 'parlay') {
      if (_selections.isEmpty) return false;
      var cap = double.infinity;
      for (final selection in _selections) {
        final limit = effectiveLimit(selection);
        if (limit.singleBetLimit < cap) cap = limit.singleBetLimit;
        if (limit.singleRoundLimit < cap) cap = limit.singleRoundLimit;
      }
      if (_parlayStake > cap) {
        _parlayIssue = StakeLimitIssue(
          type: StakeLimitIssueType.parlay,
          limit: cap,
        );
      }
      return _parlayIssue != null;
    }

    final groups = <String, List<BetSelection>>{};
    for (final selection in _selections) {
      final value = stakeOf(selection.key);
      final issue = validateValue(selection, value);
      if (issue != null) _stakeIssues[selection.key] = issue;
      final key = '${selection.matchId}:${selection.playGroupId}';
      groups.putIfAbsent(key, () => []).add(selection);
    }
    for (final group in groups.values) {
      if (group.isEmpty) continue;
      final limit = effectiveLimit(group.first);
      final total = group.fold<double>(
        0,
        (sum, item) => sum + stakeOf(item.key),
      );
      if (total <= limit.singleRoundLimit) continue;
      for (final selection in group) {
        _stakeIssues.putIfAbsent(
          selection.key,
          () => StakeLimitIssue(
            type: StakeLimitIssueType.round,
            limit: limit.singleRoundLimit,
          ),
        );
      }
    }
    return _stakeIssues.isNotEmpty;
  }

  double get totalStake {
    if (_mode == 'parlay') return _parlayStake;
    return _selections.fold(0, (sum, item) => sum + stakeOf(item.key));
  }

  double get totalPotentialWin {
    if (_mode == 'parlay') {
      final odds = _selections.fold<double>(
        1,
        (value, selection) => value * selection.odds,
      );
      return odds * _parlayStake;
    }
    return _selections.fold(
      0,
      (sum, item) => sum + stakeOf(item.key) * item.odds,
    );
  }

  Future<bool> submit() async {
    _lastError = null;
    if (_selections.isEmpty) {
      _lastError = '请先选择投注项';
      notifyListeners();
      return false;
    }
    if (validateLimits()) {
      _lastError = '存在超过玩法限额的投注项';
      notifyListeners();
      return false;
    }
    if (_mode == 'parlay') {
      if (_selections.length < 2) {
        _lastError = '串关至少需要 2 个投注项';
        notifyListeners();
        return false;
      }
      if (_parlayStake <= 0) {
        _lastError = '请输入竞猜豆';
        notifyListeners();
        return false;
      }
    } else if (_selections.any((item) => stakeOf(item.key) <= 0)) {
      _lastError = '请填写每一注的竞猜豆';
      notifyListeners();
      return false;
    }
    final available = _auth.user?.amountValue ?? 0;
    if (totalStake > available) {
      _lastError = '可用竞猜豆不足';
      notifyListeners();
      return false;
    }

    _submitting = true;
    _idempotencyKey ??= _uuid.v4();
    notifyListeners();
    try {
      final result = await _repository.placeBet(
        mode: _mode,
        selections: _selections,
        singleStakes: _singleStakes,
        parlayStake: _parlayStake,
        idempotencyKey: _idempotencyKey!,
      );
      _auth.applyBalanceFromBet(result);
      await _auth.refreshProfile();
      _clearInternal();
      return true;
    } on ApiException catch (error) {
      _lastError = error.message;
      return false;
    } catch (error) {
      _lastError = '$error';
      return false;
    } finally {
      _submitting = false;
      notifyListeners();
    }
  }

  void clear() {
    _clearInternal();
    notifyListeners();
  }

  void _clearInternal() {
    _selections.clear();
    _singleStakes.clear();
    _stakeIssues.clear();
    _parlayIssue = null;
    _idempotencyKey = null;
    _parlayStake = 100;
    _persist();
  }

  void clearError() {
    _lastError = null;
    notifyListeners();
  }

  Future<void> _persist() {
    return _storage.writeBetSelections(_selections);
  }
}

class PlayLimit {
  const PlayLimit({
    required this.singleBetLimit,
    required this.singleRoundLimit,
  });

  final double singleBetLimit;
  final double singleRoundLimit;
}
