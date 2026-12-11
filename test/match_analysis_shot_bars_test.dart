import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportsprediction_mobile/core/app_theme.dart';
import 'package:sportsprediction_mobile/models/app_models.dart';
import 'package:sportsprediction_mobile/repositories/member_repository.dart';
import 'package:sportsprediction_mobile/screens/match_insight_screens.dart';
import 'package:sportsprediction_mobile/state/app_providers.dart';

class _FakeMemberRepository implements MemberRepository {
  _FakeMemberRepository(this.match);

  final SportMatch match;

  @override
  Future<SportMatch?> getMatchDetail(int eventId) async => match;

  @override
  Future<List<MemberEventIncident>> getEventIncidents(int eventId) async {
    return const [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('shot bars render two independent tracks per row', (
    tester,
  ) async {
    final match = SportMatch.fromJson({
      'id': 1,
      'competitionId': 1,
      'competitionName': '测试联赛',
      'homeTeam': {'id': 1, 'name': '主队'},
      'awayTeam': {'id': 2, 'name': '客队'},
      'startTime': '2026-11-01T12:00:00+08:00',
      'stage': 'live',
      'salable': false,
      'score': {
        'home': 1,
        'away': 1,
        'progress': "46'",
        'stats': [
          {'code': 'S104', 'name': '进攻', 'home': 61, 'away': 107},
          {'code': 'S8', 'name': '危险进攻', 'home': 20, 'away': 56},
          {'code': 'S18', 'name': '射正', 'home': 4, 'away': 2},
          {'code': 'S17', 'name': '射偏', 'home': 2, 'away': 1},
        ],
        'possession': {'home': 39, 'away': 61},
      },
      'markets': const [],
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memberRepositoryProvider.overrideWithValue(
            _FakeMemberRepository(match),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.current,
          home: MatchAnalysisScreen(eventId: 1, initialMatch: match),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(FractionallySizedBox), findsNWidgets(4));
    expect(tester.widget<Text>(find.text('射正')).textAlign, TextAlign.center);
    expect(tester.widget<Text>(find.text('射偏')).textAlign, TextAlign.center);
    expect(tester.takeException(), isNull);
  });
}
