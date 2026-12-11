import 'package:flutter_test/flutter_test.dart';
import 'package:sportsprediction_mobile/models/app_models.dart';

void main() {
  test('member user parses play limits and computes credit amount', () {
    final user = MemberUser.fromJson({
      'id': 7,
      'account': 'member01',
      'nickname': 'Member',
      'balance': 20,
      'currency': 'CNY',
      'accountKind': 'credit',
      'creditLimit': 3000,
      'creditUsed': 1000,
      'playLimits': [
        {
          'gameId': 1,
          'playGroupId': 76,
          'playGroupName': '让球 & 大小',
          'singleBetLimit': 500,
          'singleRoundLimit': 1500,
        },
      ],
    });

    expect(user.isCredit, isTrue);
    expect(user.amountValue, 2000);
    expect(user.playLimits.single, isA<MemberPlayLimit>());
    expect(user.playLimits.single.displayName, '让球 & 大小');
    expect(user.playLimits.single.singleBetLimit, 500);
  });

  test('selection round-trips and creates backend request item', () {
    const selection = BetSelection(
      key: '10:20:HOME',
      matchId: 10,
      matchText: 'Home vs Away',
      leagueName: 'League',
      marketText: 'Handicap -0.5',
      optionCode: 'HOME',
      optionText: 'Home',
      optionFullName: 'Home -0.5',
      odds: 1.92,
      startTime: '2026-10-30T12:00:00Z',
      playCode: '4',
      playName: 'Handicap',
      marketName: 'Handicap',
      marketValue: '-0.5',
      homeName: 'Home',
      awayName: 'Away',
      playGroupId: 76,
      marketId: 20,
      optionId: 30,
      liveScore: '1:0',
      liveHomeScore: 1,
      liveAwayScore: 0,
    );

    final decoded = BetSelection.fromJson(selection.toJson());
    final request = decoded.toRequestItem(500);

    expect(decoded.playGroupId, 76);
    expect(request['eventId'], 10);
    expect(request['stake'], 500);
    expect(request['marketId'], 20);
    expect(request['optionId'], 30);
    expect(decoded.liveScore, '1:0');
    expect(decoded.liveHomeScore, 1);
    expect(decoded.liveAwayScore, 0);
  });

  test('member notice parses backend id and context fields', () {
    final notice = MemberNotice.fromJson({
      'id': 18,
      'title': 'System notice',
      'context': '<p>Maintenance window</p>',
      'sendTime': '2026-10-30T09:00:00+08:00',
    });

    expect(notice.id, 18);
    expect(notice.title, 'System notice');
    expect(notice.content, '<p>Maintenance window</p>');
  });

  test('handicap selection display includes the selected team', () {
    const selection = BetSelection(
      key: '10:20:HOME:-2',
      matchId: 10,
      matchText: '中央海岸 vs 古普塔',
      leagueName: 'League',
      marketText: '全场让球 -2',
      optionCode: 'HOME',
      optionText: '-2',
      optionFullName: '-2',
      odds: 2,
      startTime: '2026-10-30T12:00:00Z',
      playCode: '4',
      playName: '全场让球',
      marketName: '全场让球',
      marketValue: '-2',
      homeName: '中央海岸',
      awayName: '古普塔',
      teamSide: 'T1',
    );

    expect(selection.displayOption, '中央海岸 -2');
  });

  test('handicap odds option display includes team and line', () {
    final match = SportMatch.fromJson({
      'id': 10,
      'competitionId': 1,
      'competitionName': 'League',
      'competitionFullName': 'League',
      'homeTeam': {'id': 1, 'name': '山西喜华(女)'},
      'awayTeam': {'id': 2, 'name': '广东体彩粤湛(女)'},
      'startTime': '2026-11-04T12:00:00+08:00',
      'startAt': 1793764800000,
      'stage': 'live',
      'salable': true,
      'markets': const [],
    });
    const market = Market(
      key: 'handicap',
      marketId: 20,
      playCode: 'handicap',
      playName: '全场让球',
      period: 'ft',
      lineText: '',
      options: [],
    );
    const homeOption = OddsOption(
      key: '+1/1.5',
      code: 'HOME',
      name: '+1/1.5',
      odds: 1.78,
      status: 1,
      teamSide: 'T1',
    );

    expect(oddsOptionDisplayName(match, market, homeOption), '山西喜华(女) +1/1.5');
  });

  test('over under order item shows direction before the line', () {
    const item = BetItem(
      id: 1,
      eventId: 10,
      playCode: '2',
      playName: '全场大小',
      marketName: '全场大小',
      marketValue: '8.5',
      optionCode: 'OVER',
      optionName: '8.5',
      optionValue: '大 8.5',
      teamSideName: '兄弟WA',
      odds: 2.25,
      betAmount: 100,
      winAmount: 0,
      settlementStatus: 0,
      settlementResult: '',
    );

    expect(item.isOverUnder, isTrue);
    expect(item.overUnderSelection, '大 8.5');
  });

  test('over under selection never prefixes a team name', () {
    const selection = BetSelection(
      key: '10:20:OVER:8.5',
      matchId: 10,
      matchText: '兄弟WA vs 斯科斯特',
      leagueName: 'League',
      marketText: '全场大小 8.5',
      optionCode: 'OVER',
      optionText: '8.5',
      optionFullName: '大 8.5',
      odds: 2.25,
      startTime: '2026-11-04T16:08:01+08:00',
      playCode: '2',
      playName: '全场大小',
      marketName: '全场大小',
      marketValue: '8.5',
      homeName: '兄弟WA',
      awayName: '斯科斯特',
      teamSide: 'T1',
    );

    expect(selection.isOverUnder, isTrue);
    expect(selection.displayOption, '大 8.5');
  });

  test('match parses broadcast links, score stats and incidents', () {
    final match = SportMatch.fromJson({
      'id': 99,
      'competitionId': 10,
      'competitionName': 'League',
      'competitionFullName': 'League Full',
      'homeTeam': {'id': 1, 'name': 'Home', 'logo': '/home.png'},
      'awayTeam': {'id': 2, 'name': 'Away', 'logo': '/away.png'},
      'startTime': '2026-10-31T12:00:00+08:00',
      'startAt': 1793428800000,
      'stage': 'live',
      'salable': true,
      'animationUrl': 'https://example.com/animation',
      'referUrl': 'https://example.com/live',
      'liveVideoUrl': 'https://example.com/video',
      'score': {
        'home': 1,
        'away': 0,
        'progress': "35'",
        'stats': [
          {'code': 'S5', 'name': '角球', 'home': 3, 'away': 1},
        ],
        'possession': {'home': 58, 'away': 42},
      },
      'markets': const [],
    });
    final incident = MemberEventIncident.fromJson({
      'id': 1,
      'incidentType': 1,
      'eventCode': 'goal',
      'eventName': '进球',
      'minute': 32,
      'addedMinute': 2,
      'teamType': 1,
      'teamName': 'Home',
      'flag': 1,
      'occurredAt': '2026-10-31T12:32:00+08:00',
      'sort': 1,
    });

    expect(match.animationUrl, 'https://example.com/animation');
    expect(match.liveVideoUrl, 'https://example.com/video');
    expect(match.score?.stats.single.code, 'S5');
    expect(match.score?.possession?.home, 58);
    expect(incident.minuteText, "32+2'");
  });
}
