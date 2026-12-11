import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sportsprediction_mobile/core/api_client.dart';
import 'package:sportsprediction_mobile/core/app_theme.dart';
import 'package:sportsprediction_mobile/core/storage_service.dart';
import 'package:sportsprediction_mobile/models/app_models.dart';
import 'package:sportsprediction_mobile/repositories/member_repository.dart';
import 'package:sportsprediction_mobile/screens/sports_screen.dart';
import 'package:sportsprediction_mobile/state/app_providers.dart';
import 'package:sportsprediction_mobile/state/auth_controller.dart';
import 'package:sportsprediction_mobile/state/bet_slip_controller.dart';
import 'package:sportsprediction_mobile/widgets/bet_slip_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'single and round limits block stake overflow without changing input',
    () async {
      SharedPreferences.setMockInitialValues({});
      final storage = StorageService();
      await storage.init();
      final repository = MemberRepository(ApiClient(storage: storage));
      final auth = _FakeAuthController(
        repository,
        storage,
        const MemberUser(
          id: 9,
          account: 'member',
          nickname: 'Member',
          balance: 10000,
          currency: 'CNY',
          playLimits: [
            MemberPlayLimit(
              gameId: 1,
              playGroupId: 76,
              singleBetLimit: 1000,
              singleRoundLimit: 1000,
            ),
          ],
        ),
      );
      final controller = BetSlipController(
        auth: auth,
        repository: repository,
        storage: storage,
      );
      final first = _selection('first', 10, 76);
      final second = _selection('second', 10, 76);
      controller.toggleSelection(first);
      controller.toggleSelection(second);

      controller.setSingleStake(first.key, 1200);
      expect(controller.stakeOf(first.key), 1200);
      expect(
        controller.stakeIssues[first.key]?.type,
        StakeLimitIssueType.single,
      );

      controller.setSingleStake(first.key, 600);
      expect(controller.stakeIssues[first.key], isNull);
      controller.setSingleStake(second.key, 600);
      expect(
        controller.stakeIssues[first.key]?.type,
        StakeLimitIssueType.round,
      );
      expect(
        controller.stakeIssues[second.key]?.type,
        StakeLimitIssueType.round,
      );
    },
  );

  test('live selections follow latest handicap score and odds', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = StorageService();
    await storage.init();
    final repository = MemberRepository(ApiClient(storage: storage));
    final auth = _FakeAuthController(
      repository,
      storage,
      const MemberUser(
        id: 9,
        account: 'member',
        nickname: 'Member',
        balance: 10000,
        currency: 'CNY',
      ),
    );
    final controller = BetSlipController(
      auth: auth,
      repository: repository,
      storage: storage,
    );
    final selection = _selection(
      '10:100:HOME:-0.5',
      10,
      76,
      playCode: 'handicap',
      playName: 'Handicap',
    );
    controller.toggleSelection(selection);
    controller.syncLiveSelections([
      _liveMatch(10, home: 2, away: 1, live: true, odds: 2.35),
    ]);

    expect(controller.selections.single.liveScore, '2:1');
    expect(controller.selections.single.liveHomeScore, 2);
    expect(controller.selections.single.liveAwayScore, 1);
    expect(controller.selections.single.odds, 2.35);

    final overUnder = _selection(
      '11:110:HOME:-0.5',
      11,
      76,
      playCode: 'ou',
      playName: 'Over Under',
    );
    controller.toggleSelection(overUnder);
    controller.syncLiveSelections([
      _liveMatch(11, home: 3, away: 2, live: true),
    ]);
    expect(controller.selections.last.liveScore, isEmpty);
  });

  test('stopped live selections are removed from the bet slip', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = StorageService();
    await storage.init();
    final repository = MemberRepository(ApiClient(storage: storage));
    final auth = _FakeAuthController(
      repository,
      storage,
      const MemberUser(
        id: 9,
        account: 'member',
        nickname: 'Member',
        balance: 10000,
        currency: 'CNY',
      ),
    );
    final controller = BetSlipController(
      auth: auth,
      repository: repository,
      storage: storage,
    );
    controller.toggleSelection(
      _selection(
        '10:100:HOME:-0.5',
        10,
        76,
        playCode: 'handicap',
        playName: 'Handicap',
      ),
    );

    controller.syncLiveSelections([
      _liveMatch(10, home: 2, away: 1, live: true, optionStatus: 0),
    ]);

    expect(controller.selections, isEmpty);
    expect(controller.lastError, contains('停盘'));
  });

  test('selection captures score only for live handicap markets', () {
    final match = _liveMatch(12, home: 1, away: 0, live: true);
    const option = OddsOption(
      key: 'home',
      code: 'HOME',
      name: 'Home',
      odds: 1.9,
      status: 1,
      optionFullName: 'Home -0.5',
    );
    const handicap = Market(
      key: 'handicap',
      marketId: 20,
      playCode: 'handicap',
      playName: 'Handicap',
      period: 'ft',
      lineText: '-0.5',
      options: [option],
    );
    const overUnder = Market(
      key: 'over-under',
      marketId: 21,
      playCode: 'ou',
      playName: 'Over Under',
      period: 'ft',
      lineText: '2.5',
      options: [option],
    );

    final liveHandicap = selectionFrom(match, handicap, option);
    final liveOverUnder = selectionFrom(match, overUnder, option);

    expect(liveHandicap.liveScore, '1:0');
    expect(liveHandicap.liveHomeScore, 1);
    expect(liveHandicap.liveAwayScore, 0);
    expect(liveOverUnder.liveScore, isEmpty);
  });

  testWidgets('bet slip renders score at bet and latest odds', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = StorageService();
    await storage.init();
    final repository = MemberRepository(ApiClient(storage: storage));
    final auth = _FakeAuthController(
      repository,
      storage,
      const MemberUser(
        id: 9,
        account: 'member',
        nickname: 'Member',
        balance: 10000,
        currency: 'CNY',
      ),
    );
    final controller = BetSlipController(
      auth: auth,
      repository: repository,
      storage: storage,
    );
    controller.toggleSelection(
      _selection(
        '10:100:HOME:-0.5',
        10,
        76,
        playCode: 'handicap',
        playName: 'Handicap',
        optionFullName: '-0.5',
        teamSide: 'T1',
      ).copyWithMarketSnapshot(odds: 2.35, liveHomeScore: 2, liveAwayScore: 1),
    );
    controller.setSingleStake('10:100:HOME:-0.5', 100);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith((ref) => auth),
          betSlipControllerProvider.overrideWith((ref) => controller),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SizedBox(width: 420, height: 760, child: BetSlipSheet()),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.textContaining('下注时比分：2:1'), findsOneWidget);
    expect(
      find.textContaining('Home -0.5', findRichText: true),
      findsOneWidget,
    );
    expect(find.textContaining('@ 2.35', findRichText: true), findsOneWidget);

    final selectionTextFinder = find.byWidgetPredicate(
      (widget) =>
          widget is Text &&
          widget.textSpan?.toPlainText().contains('@ 2.35') == true,
    );
    final selectionText = tester.widget<Text>(selectionTextFinder);
    expect(selectionText.maxLines, 1);
    expect(selectionText.softWrap, isFalse);
    expect(
      find.ancestor(of: selectionTextFinder, matching: find.byType(FittedBox)),
      findsOneWidget,
    );
    final rootSpan = selectionText.textSpan! as TextSpan;
    final redParts = rootSpan.children!
        .whereType<TextSpan>()
        .where((span) => span.style?.color == AppTheme.brand)
        .map((span) => span.text)
        .toList(growable: false);
    expect(redParts, ['@ ', '2.35']);
  });
}

class _FakeAuthController extends AuthController {
  _FakeAuthController(super._repository, super._storage, this._user);

  final MemberUser? _user;

  @override
  MemberUser? get user => _user;
}

BetSelection _selection(
  String key,
  int matchId,
  int playGroupId, {
  String playCode = '4',
  String playName = 'Handicap',
  String optionFullName = '',
  String teamSide = '',
}) {
  return BetSelection(
    key: key,
    matchId: matchId,
    matchText: 'Home vs Away',
    leagueName: 'League',
    marketText: playName,
    optionCode: 'HOME',
    optionText: 'Home',
    optionFullName: optionFullName,
    teamSide: teamSide,
    odds: 2,
    startTime: '2026-10-30T12:00:00Z',
    playCode: playCode,
    playName: playName,
    marketName: playName,
    marketValue: '-0.5',
    homeName: 'Home',
    awayName: 'Away',
    playGroupId: playGroupId,
    marketId: matchId * 10,
    optionId: matchId * 10 + 1,
  );
}

SportMatch _liveMatch(
  int id, {
  required int home,
  required int away,
  required bool live,
  double odds = 2,
  int optionStatus = 1,
  bool salable = true,
}) {
  final option = OddsOption(
    key: 'HOME',
    code: 'HOME',
    name: 'Home',
    odds: odds,
    status: optionStatus,
  );
  return SportMatch(
    id: id,
    competitionId: 1,
    competitionName: 'League',
    competitionFullName: 'League Full',
    homeTeam: const TeamBrief(id: 1, name: 'Home'),
    awayTeam: const TeamBrief(id: 2, name: 'Away'),
    startTime: '2026-10-30T12:00:00Z',
    startAt: 1793361600000,
    stage: live ? 'live' : 'prematch',
    salable: salable,
    score: ScoreInfo(home: home, away: away, progress: "60'"),
    markets: [
      Market(
        key: 'handicap',
        marketId: id * 10,
        playCode: 'handicap',
        playName: 'Handicap',
        period: 'ft',
        lineText: '-0.5',
        options: [option],
      ),
    ],
  );
}
