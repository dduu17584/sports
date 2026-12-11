import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportsprediction_mobile/models/app_models.dart';
import 'package:sportsprediction_mobile/screens/match_insight_screens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('event tabs follow web filtering rules', () {
    final incidents = [
      _incident(1, 'goal', '进球', videoUrl: 'https://example.com/goal.mp4'),
      _incident(2, 'corner', '角球', videoUrl: 'https://example.com/corner.mp4'),
      _incident(
        3,
        'yellow_card',
        '黄牌',
        videoUrl: 'https://example.com/card.mp4',
      ),
      _incident(4, 'attack', '进攻'),
    ];

    expect(
      matchEventTabs(hasNonZeroScore: true),
      containsAll([
        MatchEventTab.allEvents,
        MatchEventTab.allReplays,
        MatchEventTab.cornerReplays,
        MatchEventTab.cardReplays,
        MatchEventTab.goalReplays,
      ]),
    );
    expect(
      matchEventTabs(hasNonZeroScore: false),
      isNot(contains(MatchEventTab.goalReplays)),
    );
    expect(matchEventsForTab(incidents, MatchEventTab.allEvents).length, 4);
    expect(matchEventsForTab(incidents, MatchEventTab.allReplays).length, 3);
    expect(
      matchEventsForTab(
        incidents,
        MatchEventTab.cornerReplays,
      ).single.eventCode,
      'corner',
    );
    expect(
      matchEventsForTab(incidents, MatchEventTab.cardReplays).single.eventCode,
      'yellow_card',
    );
    expect(
      matchEventsForTab(incidents, MatchEventTab.goalReplays).single.eventCode,
      'goal',
    );
  });

  testWidgets('event tabs can switch to replay categories', (tester) async {
    final incidents = [
      _incident(1, 'goal', '进球', videoUrl: 'https://example.com/goal.mp4'),
      _incident(2, 'corner', '角球', videoUrl: 'https://example.com/corner.mp4'),
      _incident(
        3,
        'yellow_card',
        '黄牌',
        videoUrl: 'https://example.com/card.mp4',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MatchAnalysisEventsPanel(
            incidents: incidents,
            hasNonZeroScore: true,
          ),
        ),
      ),
    );

    expect(find.text('全部事件'), findsOneWidget);
    expect(find.text('角球回放'), findsOneWidget);
    expect(find.text('罚牌回放'), findsOneWidget);
    expect(find.text('进球回放'), findsOneWidget);

    await tester.tap(find.text('角球回放'));
    await tester.pumpAndSettle();

    expect(find.text("角球 62'"), findsOneWidget);
    expect(find.textContaining('黄牌'), findsNothing);
    expect(find.textContaining("进球 61'"), findsNothing);
  });
}

MemberEventIncident _incident(
  int id,
  String code,
  String name, {
  String videoUrl = '',
}) {
  return MemberEventIncident(
    id: id,
    incidentType: 1,
    eventCode: code,
    eventName: name,
    teamName: '主队',
    flag: 0,
    occurredAt: '2026-11-04T17:00:00+08:00',
    sort: id,
    videoUrl: videoUrl,
    minute: 60 + id,
    teamType: 1,
  );
}
