import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sportsprediction_mobile/core/api_client.dart';
import 'package:sportsprediction_mobile/core/app_localizations.dart';
import 'package:sportsprediction_mobile/core/app_theme.dart';
import 'package:sportsprediction_mobile/core/app_update.dart';
import 'package:sportsprediction_mobile/core/storage_service.dart';
import 'package:sportsprediction_mobile/models/app_models.dart';
import 'package:sportsprediction_mobile/repositories/member_repository.dart';
import 'package:sportsprediction_mobile/screens/sports_screen.dart';
import 'package:sportsprediction_mobile/state/app_providers.dart';
import 'package:sportsprediction_mobile/state/auth_controller.dart';
import 'package:sportsprediction_mobile/state/sports_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('all league toggle collapses and expands every league', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final storage = StorageService();
    await storage.init();
    final api = ApiClient(storage: storage);
    final repository = _LeagueRepository(api);
    final sports = SportsController(repository);
    await sports.load();
    final auth = AuthController(repository, storage);
    final locale = AppLocaleController(storage);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageProvider.overrideWithValue(storage),
          apiClientProvider.overrideWithValue(api),
          memberRepositoryProvider.overrideWithValue(repository),
          authControllerProvider.overrideWith((ref) => auth),
          localeControllerProvider.overrideWith((ref) => locale),
          sportsControllerProvider.overrideWith((ref) => sports),
          appUpdateServiceProvider.overrideWithValue(AppUpdateService(api)),
        ],
        child: MaterialApp(
          locale: locale.locale,
          supportedLocales: const [
            Locale('zh', 'CN'),
            Locale('zh', 'TW'),
            Locale('en'),
          ],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            AppStringsDelegate(),
          ],
          theme: AppTheme.current,
          home: const Scaffold(body: SportsScreen()),
        ),
      ),
    );
    await tester.pump();

    final toggle = find.byKey(const ValueKey('league-collapse-all-toggle'));
    expect(toggle, findsOneWidget);
    expect(find.text('全部折叠'), findsOneWidget);
    expect(find.text('主队 A'), findsOneWidget);
    expect(find.text('主队 B'), findsOneWidget);

    await tester.tap(toggle);
    await tester.pump();

    expect(find.text('全部展开'), findsOneWidget);
    expect(find.text('主队 A'), findsNothing);
    expect(find.text('主队 B'), findsNothing);

    await tester.tap(toggle);
    await tester.pump();

    expect(find.text('全部折叠'), findsOneWidget);
    expect(find.text('主队 A'), findsOneWidget);
    expect(find.text('主队 B'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}

class _LeagueRepository extends MemberRepository {
  _LeagueRepository(super.api);

  final matches = [
    SportMatch(
      id: 1,
      competitionId: 10,
      competitionName: '联赛 A',
      competitionFullName: '联赛 A',
      homeTeam: const TeamBrief(id: 1, name: '主队 A'),
      awayTeam: const TeamBrief(id: 2, name: '客队 A'),
      startTime: '2026-11-05T18:00:00+08:00',
      startAt: 0,
      stage: 'today',
      salable: true,
      score: const ScoreInfo(home: 0, away: 0, progress: ''),
      markets: const [],
    ),
    SportMatch(
      id: 2,
      competitionId: 20,
      competitionName: '联赛 B',
      competitionFullName: '联赛 B',
      homeTeam: const TeamBrief(id: 3, name: '主队 B'),
      awayTeam: const TeamBrief(id: 4, name: '客队 B'),
      startTime: '2026-11-05T20:00:00+08:00',
      startAt: 0,
      stage: 'today',
      salable: true,
      score: const ScoreInfo(home: 0, away: 0, progress: ''),
      markets: const [],
    ),
  ];

  @override
  Future<SportSections> getSportSections(String tab) async {
    return const SportSections(
      live: [],
      pre: [
        SportSectionLeague(id: 10, name: '联赛 A', eventIds: [1]),
        SportSectionLeague(id: 20, name: '联赛 B', eventIds: [2]),
      ],
    );
  }

  @override
  Future<List<LeagueNav>> getLeagueNavs(String tab) async => const [];

  @override
  Future<List<SportMatch>> getMatchDetails(List<int> eventIds) async {
    return matches
        .where((match) => eventIds.contains(match.id))
        .toList(growable: false);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
