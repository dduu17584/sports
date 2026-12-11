import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sportsprediction_mobile/core/api_client.dart';
import 'package:sportsprediction_mobile/core/storage_service.dart';
import 'package:sportsprediction_mobile/models/app_models.dart';
import 'package:sportsprediction_mobile/repositories/member_repository.dart';
import 'package:sportsprediction_mobile/state/sports_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'tab switch shows cached matches before background refresh finishes',
    () async {
      SharedPreferences.setMockInitialValues({});
      final storage = StorageService();
      await storage.init();
      final repository = _TabRepository(ApiClient(storage: storage));
      final controller = SportsController(repository);

      await controller.load();
      expect(controller.matches.map((match) => match.id), [1]);

      await controller.setTab('today');
      expect(controller.tab, 'today');
      expect(controller.matches.map((match) => match.id), [101, 102]);

      final detailRequestsBeforeNav = repository.detailRequests;
      await controller.selectNav('league:20');
      expect(controller.visibleMatches.map((match) => match.id), [101]);
      expect(repository.detailRequests, detailRequestsBeforeNav);
      await controller.load(silent: true);
      expect(controller.matches.map((match) => match.id), [101, 102]);
      expect(controller.visibleMatches.map((match) => match.id), [101]);

      final gate = Completer<void>();
      repository.liveDetailGate = gate;
      final switchingBack = controller.setTab('live');
      await Future<void>.delayed(Duration.zero);

      expect(controller.tab, 'live');
      expect(controller.loading, isFalse);
      expect(controller.matches.map((match) => match.id), [1]);

      gate.complete();
      await switchingBack;
      controller.dispose();
    },
  );

  test('detail batches load concurrently but keep section order', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = StorageService();
    await storage.init();
    final repository = _ConcurrentRepository(ApiClient(storage: storage));
    final controller = SportsController(repository);

    final stopwatch = Stopwatch()..start();
    await controller.load();
    stopwatch.stop();

    expect(controller.matches.length, 80);
    expect(
      controller.matches.map((match) => match.id).toList(),
      List<int>.generate(80, (index) => index + 1),
    );
    expect(repository.maxActiveRequests, greaterThan(1));
    expect(repository.maxActiveRequests, lessThanOrEqualTo(4));
    expect(repository.requestedBatchSizes.first, lessThanOrEqualTo(8));
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 2)));
    controller.dispose();
  });

  test('cold controller restores persisted matches without network', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = StorageService();
    await storage.init();
    final firstRepository = _TabRepository(ApiClient(storage: storage));
    final firstController = SportsController(
      firstRepository,
      storage: storage,
      cacheScope: 'member:1',
    );

    await firstController.load();
    await Future<void>.delayed(const Duration(milliseconds: 80));
    firstController.dispose();

    final coldRepository = _TabRepository(ApiClient(storage: storage));
    final coldController = SportsController(
      coldRepository,
      storage: storage,
      cacheScope: 'member:1',
    );
    coldController.restoreCache();

    expect(coldController.matches.map((match) => match.id), [1]);
    expect(coldController.loading, isFalse);
    expect(coldController.hasNetworkMatches, isFalse);
    expect(coldRepository.detailRequests, 0);
    coldController.dispose();
  });
}

class _TabRepository extends MemberRepository {
  _TabRepository(super.api);

  Completer<void>? liveDetailGate;
  int detailRequests = 0;

  @override
  Future<SportSections> getSportSections(String tab) async {
    final ids = tab == 'live' ? const [1] : const [101, 102];
    return SportSections(
      live: tab == 'live'
          ? [SportSectionLeague(id: 10, name: 'Live', eventIds: ids)]
          : const [],
      pre: tab == 'live'
          ? const []
          : [
              SportSectionLeague(id: 20, name: 'Today', eventIds: [ids.first]),
              SportSectionLeague(id: 30, name: 'Other', eventIds: [ids.last]),
            ],
    );
  }

  @override
  Future<List<LeagueNav>> getLeagueNavs(String tab) async {
    if (tab == 'today') {
      return const [
        LeagueNav(
          key: 'league:20',
          name: 'Today',
          type: 'league',
          leagueIds: [20],
        ),
      ];
    }
    return const [];
  }

  @override
  Future<List<SportMatch>> getMatchDetails(List<int> eventIds) async {
    detailRequests += 1;
    if (eventIds.contains(1) && liveDetailGate != null) {
      await liveDetailGate!.future;
    }
    return [
      for (final id in eventIds)
        _match(
          id,
          competitionId: switch (id) {
            1 => 10,
            101 => 20,
            _ => 30,
          },
        ),
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ConcurrentRepository extends MemberRepository {
  _ConcurrentRepository(super.api);

  int activeRequests = 0;
  int maxActiveRequests = 0;
  final List<int> requestedBatchSizes = [];

  @override
  Future<SportSections> getSportSections(String tab) async {
    return SportSections(
      live: [
        SportSectionLeague(
          id: 1,
          name: 'Concurrent',
          eventIds: List<int>.generate(80, (index) => index + 1),
        ),
      ],
      pre: const [],
    );
  }

  @override
  Future<List<LeagueNav>> getLeagueNavs(String tab) async => const [];

  @override
  Future<List<SportMatch>> getMatchDetails(List<int> eventIds) async {
    requestedBatchSizes.add(eventIds.length);
    activeRequests += 1;
    if (activeRequests > maxActiveRequests) {
      maxActiveRequests = activeRequests;
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
    activeRequests -= 1;
    return [for (final id in eventIds) _match(id, competitionId: 1)];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

SportMatch _match(int id, {required int competitionId}) {
  return SportMatch(
    id: id,
    competitionId: competitionId,
    competitionName: 'League',
    competitionFullName: 'League',
    homeTeam: TeamBrief(id: id * 2, name: 'Home $id'),
    awayTeam: TeamBrief(id: id * 2 + 1, name: 'Away $id'),
    startTime: '2026-11-08T12:00:00+08:00',
    startAt: 0,
    stage: 'live',
    salable: true,
    score: const ScoreInfo(home: 0, away: 0, progress: ''),
    markets: const [],
  );
}
