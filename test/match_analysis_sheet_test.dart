import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sportsprediction_mobile/core/api_client.dart';
import 'package:sportsprediction_mobile/core/storage_service.dart';
import 'package:sportsprediction_mobile/models/app_models.dart';
import 'package:sportsprediction_mobile/repositories/member_repository.dart';
import 'package:sportsprediction_mobile/screens/match_insight_screens.dart';
import 'package:sportsprediction_mobile/state/app_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('analysis sheet renders in modal layout without a page app bar', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final storage = StorageService();
    await storage.init();
    final repository = _AnalysisRepository(ApiClient(storage: storage));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [memberRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(
          home: Scaffold(
            body: MatchAnalysisScreen(
              eventId: 10,
              initialMatch: _match(),
              inSheet: true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(AppBar), findsNothing);
    expect(find.text('赛事分析'), findsOneWidget);
    expect(find.byIcon(Icons.close), findsOneWidget);
    expect(find.byIcon(Icons.schedule), findsOneWidget);
    expect(find.text('全部事件'), findsOneWidget);
    expect(find.text('全部回放'), findsOneWidget);
  });

  testWidgets('scoreboard sheet renders in modal layout', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = StorageService();
    await storage.init();
    final repository = _AnalysisRepository(ApiClient(storage: storage));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [memberRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(
          home: Scaffold(
            body: ScoreboardScreen(
              eventId: 10,
              initialMatch: _match(),
              inSheet: true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(AppBar), findsNothing);
    expect(find.text('比分板'), findsOneWidget);
    expect(find.byIcon(Icons.close), findsOneWidget);
    expect(find.byIcon(Icons.schedule), findsOneWidget);
    expect(find.text('主队'), findsOneWidget);
    expect(find.text('客队'), findsOneWidget);
  });
}

class _AnalysisRepository extends MemberRepository {
  _AnalysisRepository(super.api);

  @override
  Future<SportMatch?> getMatchDetail(int eventId) async => _match();

  @override
  Future<List<MemberEventIncident>> getEventIncidents(int eventId) async {
    return const [];
  }
}

SportMatch _match() {
  return const SportMatch(
    id: 10,
    competitionId: 1,
    competitionName: '联赛',
    competitionFullName: '测试联赛',
    homeTeam: TeamBrief(id: 1, name: '主队'),
    awayTeam: TeamBrief(id: 2, name: '客队'),
    startTime: '2026-11-05T12:00:00+08:00',
    startAt: 1793851200000,
    stage: 'live',
    salable: true,
    score: ScoreInfo(home: 1, away: 0, progress: "60'"),
    markets: [],
  );
}
