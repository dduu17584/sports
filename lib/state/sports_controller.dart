import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/storage_service.dart';
import '../models/app_models.dart';
import '../repositories/member_repository.dart';

class SportsController extends ChangeNotifier {
  factory SportsController(
    MemberRepository repository, {
    StorageService? storage,
    String cacheScope = 'anonymous',
  }) {
    return SportsController._(repository, storage, cacheScope);
  }

  SportsController._(this._repository, this._storage, this._cacheScope);

  static const _detailBatchSize = 20;
  static const _firstDetailBatchSize = 8;
  static const _detailConcurrency = 4;
  static const _persistedMatchLimit = 60;
  static const _cacheMaxAge = Duration(hours: 24);

  final MemberRepository _repository;
  final StorageService? _storage;
  final String _cacheScope;
  final Map<String, _SportsTabCache> _tabCache = {};
  final Map<String, Future<void>> _cacheWrites = {};
  Timer? _timer;
  int _loadVersion = 0;
  int _activeLoads = 0;
  String _tab = 'live';
  String _selectedNavKey = '';
  bool _loading = false;
  String? _error;

  String get tab => _tab;
  String get selectedNavKey => _selectedNavKey;
  bool get loading => _loading;
  String? get error => _error;
  bool get hasNetworkMatches => _currentCache.hasNetworkMatches;
  List<SportMatch> get matches => _currentCache.matches;
  List<LeagueNav> get navs => _currentCache.navs;
  SportSections? get sections => _currentCache.sections;

  _SportsTabCache get _currentCache =>
      _tabCache.putIfAbsent(_tab, _SportsTabCache.new);

  List<SportMatch> get visibleMatches {
    LeagueNav? selected;
    for (final nav in navs) {
      if (nav.key == _selectedNavKey) {
        selected = nav;
        break;
      }
    }
    if (selected == null || selected.leagueIds.isEmpty) return matches;
    final ids = selected.leagueIds.toSet();
    return matches
        .where((match) => ids.contains(match.competitionId))
        .toList(growable: false);
  }

  bool _isCurrent(String tab, int version) =>
      version == _loadVersion && tab == _tab;

  void restoreCache() {
    _restoreCachedTab(_tab);
  }

  void _restoreCachedTab(String tab) {
    final cache = _tabCache.putIfAbsent(tab, _SportsTabCache.new);
    if (cache.restored) return;
    cache.restored = true;
    final storage = _storage;
    if (storage == null) return;
    final snapshot = storage.readSportsCache(scope: _cacheScope, tab: tab);
    if (snapshot == null) return;
    final savedAt = snapshot['savedAt'];
    if (savedAt is num) {
      final age = DateTime.now().difference(
        DateTime.fromMillisecondsSinceEpoch(savedAt.toInt()),
      );
      if (age > _cacheMaxAge) return;
    }
    try {
      final sections = _stringMap(snapshot['sections']);
      final navs = snapshot['navs'];
      final matches = snapshot['matches'];
      if (sections != null) {
        cache.sections = SportSections.fromJson(sections);
      }
      if (navs is List<dynamic>) {
        cache.navs = List.unmodifiable(
          navs
              .map(_stringMap)
              .whereType<Map<String, dynamic>>()
              .map(LeagueNav.fromJson),
        );
      }
      if (matches is List<dynamic>) {
        cache.matches = List.unmodifiable(
          matches
              .map(_stringMap)
              .whereType<Map<String, dynamic>>()
              .map(SportMatch.fromJson),
        );
      }
    } catch (_) {
      cache
        ..sections = null
        ..navs = const []
        ..matches = const [];
    }
  }

  Future<void> load({bool silent = false}) async {
    restoreCache();
    final tab = _tab;
    final cache = _tabCache.putIfAbsent(tab, _SportsTabCache.new);
    final version = ++_loadVersion;
    _activeLoads += 1;
    final hasCachedData = _hasUsableCache(cache);
    final keepVisible = silent || hasCachedData;
    if (keepVisible) {
      _loading = false;
    } else {
      _loading = true;
      _error = null;
      notifyListeners();
    }
    try {
      final sectionsFuture = _repository.getSportSections(tab);
      final navsFuture = _repository
          .getLeagueNavs(tab)
          .then<void>(
            (navs) {
              if (!_isCurrent(tab, version)) return;
              cache.navs = List.unmodifiable(navs);
              _normalizeSelectedNav(cache);
              _persistCache(tab, cache);
              notifyListeners();
            },
            onError: (Object _, StackTrace _) {
              // Sections and details can still render when league navigation fails.
            },
          );
      final sections = await sectionsFuture;
      if (!_isCurrent(tab, version)) return;
      cache.sections = sections;
      _normalizeSelectedNav(cache);
      _persistCache(tab, cache);
      // 每个 Tab 始终缓存完整赛事集合；联赛导航只在 visibleMatches 中本地过滤。
      // 若按当前导航裁剪后再覆盖缓存，切回“全部”时会丢失其它联赛，直到下一轮网络刷新。
      final eventIds = sections.eventIds;
      if (eventIds.isEmpty) {
        cache.matches = const [];
        _error = null;
        _persistCache(tab, cache);
        unawaited(navsFuture);
        return;
      }
      final wanted = eventIds.toSet();
      final seeded = <int, SportMatch>{
        for (final match in cache.matches)
          if (wanted.contains(match.id)) match.id: match,
      };
      final detailsFuture = _loadDetails(
        eventIds,
        tab: tab,
        version: version,
        cache: cache,
        silent: silent,
        seeded: seeded,
      );
      unawaited(navsFuture);
      final loaded = await detailsFuture;
      if (!_isCurrent(tab, version)) return;
      cache.matches = List.unmodifiable(loaded);
      _persistCache(tab, cache);
      _error = null;
    } on ApiException catch (error) {
      if (_isCurrent(tab, version)) _error = error.message;
    } catch (error) {
      if (_isCurrent(tab, version)) _error = '$error';
    } finally {
      _activeLoads -= 1;
      if (_isCurrent(tab, version)) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<List<SportMatch>> _loadDetails(
    List<int> eventIds, {
    required String tab,
    required int version,
    required _SportsTabCache cache,
    required bool silent,
    required Map<int, SportMatch> seeded,
  }) async {
    final batches = <List<int>>[];
    var start = 0;
    while (start < eventIds.length) {
      final batchSize = batches.isEmpty
          ? _firstDetailBatchSize
          : _detailBatchSize;
      final end = math.min(start + batchSize, eventIds.length);
      batches.add(eventIds.sublist(start, end));
      start = end;
    }
    final loadedById = Map<int, SportMatch>.of(seeded);
    final errors = <Object>[];
    var nextBatch = 0;

    List<SportMatch> orderedMatches() => [
      for (final id in eventIds) ?loadedById[id],
    ];

    void publish() {
      if (!_isCurrent(tab, version)) return;
      cache.matches = List.unmodifiable(orderedMatches());
      if (!silent) notifyListeners();
    }

    Future<void> worker() async {
      while (true) {
        final index = nextBatch;
        nextBatch += 1;
        if (index >= batches.length || !_isCurrent(tab, version)) return;
        try {
          final batch = await _repository.getMatchDetails(batches[index]);
          if (!_isCurrent(tab, version)) return;
          for (final match in batch) {
            loadedById[match.id] = match;
          }
          cache.hasNetworkMatches = true;
          publish();
        } catch (error) {
          errors.add(error);
        }
      }
    }

    final workerCount = math.min(_detailConcurrency, batches.length);
    await Future.wait(
      List<Future<void>>.generate(workerCount, (_) => worker()),
    );
    if (!_isCurrent(tab, version)) return const [];
    if (errors.isNotEmpty && loadedById.isEmpty) throw errors.first;
    return orderedMatches();
  }

  void _normalizeSelectedNav(_SportsTabCache cache) {
    if (_selectedNavKey.isNotEmpty &&
        !cache.navs.any((nav) => nav.key == _selectedNavKey)) {
      _selectedNavKey = '';
    }
  }

  bool _hasUsableCache(_SportsTabCache cache) {
    final sections = cache.sections;
    if (sections == null) return false;
    return sections.eventIds.isEmpty || cache.matches.isNotEmpty;
  }

  void _persistCache(String tab, _SportsTabCache cache) {
    final storage = _storage;
    final sections = cache.sections;
    if (storage == null || sections == null) return;
    final snapshot = <String, dynamic>{
      'savedAt': DateTime.now().millisecondsSinceEpoch,
      'sections': _sectionsToJson(sections),
      'navs': cache.navs.map(_navToJson).toList(growable: false),
      'matches': cache.matches
          .take(_persistedMatchLimit)
          .map(_matchToJson)
          .toList(growable: false),
    };
    final previous = _cacheWrites[tab] ?? Future<void>.value();
    _cacheWrites[tab] = () async {
      await previous;
      try {
        await storage.writeSportsCache(
          scope: _cacheScope,
          tab: tab,
          value: snapshot,
        );
      } catch (_) {
        // Cache persistence is best-effort; live data remains authoritative.
      }
    }();
  }

  Future<void> setTab(String value) async {
    if (_tab == value) return;
    _loadVersion += 1;
    _tab = value;
    _selectedNavKey = '';
    _error = null;
    _restoreCachedTab(value);
    final cache = _tabCache[value];
    final hasCachedData = cache != null && _hasUsableCache(cache);
    _loading = !hasCachedData;
    notifyListeners();
    await load(silent: hasCachedData);
    if (_timer != null) startPolling();
  }

  Future<void> selectNav(String key) async {
    _selectedNavKey = _selectedNavKey == key ? '' : key;
    notifyListeners();
    if (_currentCache.sections == null) {
      await load();
    }
  }

  void startPolling() {
    _timer?.cancel();
    final interval = _tab == 'live'
        ? const Duration(seconds: 3)
        : const Duration(seconds: 12);
    _timer = Timer.periodic(interval, (_) {
      if (_activeLoads > 0) return;
      load(silent: true);
    });
  }

  void stopPolling() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _loadVersion += 1;
    stopPolling();
    super.dispose();
  }

  Map<String, dynamic> _sectionsToJson(SportSections sections) {
    return {
      'live': sections.live
          .map(
            (league) => {
              'id': league.id,
              'name': league.name,
              'logoUrl': league.logoUrl,
              'eventIds': league.eventIds,
            },
          )
          .toList(growable: false),
      'pre': sections.pre
          .map(
            (league) => {
              'id': league.id,
              'name': league.name,
              'logoUrl': league.logoUrl,
              'eventIds': league.eventIds,
            },
          )
          .toList(growable: false),
    };
  }

  Map<String, dynamic> _navToJson(LeagueNav nav) {
    return {
      'key': nav.key,
      'navName': nav.name,
      'navType': nav.type,
      'leagueIds': nav.leagueIds,
      'count': nav.count,
    };
  }

  Map<String, dynamic> _matchToJson(SportMatch match) {
    final score = match.score;
    return {
      'id': match.id,
      'competitionId': match.competitionId,
      'competitionName': match.competitionName,
      'competitionFullName': match.competitionFullName,
      'homeTeam': _teamToJson(match.homeTeam),
      'awayTeam': _teamToJson(match.awayTeam),
      'startTime': match.startTime,
      'startAt': match.startAt,
      'stage': match.stage,
      'salable': match.salable,
      'gameMaintenance': match.gameMaintenance,
      if (score != null)
        'score': {
          'home': score.home,
          'away': score.away,
          'progress': score.progress,
          'phase': score.phase,
          'clock': score.clock,
          if (score.addedMinute != null) 'addedMinute': score.addedMinute,
          if (score.mmp != null) 'mmp': score.mmp,
          if (score.mst != null) 'mst': score.mst,
          'rate': score.rate,
          'virtual': score.virtual,
        },
      'animationUrl': match.animationUrl,
      'referUrl': match.referUrl,
      'liveVideoUrl': match.liveVideoUrl,
    };
  }

  Map<String, dynamic> _teamToJson(TeamBrief team) {
    return {
      'id': team.id,
      'name': team.name,
      'nameRaw': team.nameRaw,
      'logo': team.logo,
    };
  }
}

class _SportsTabCache {
  SportSections? sections;
  List<LeagueNav> navs = const [];
  List<SportMatch> matches = const [];
  bool restored = false;
  bool hasNetworkMatches = false;
}

Map<String, dynamic>? _stringMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map<dynamic, dynamic>) {
    return Map<String, dynamic>.from(value);
  }
  return null;
}
