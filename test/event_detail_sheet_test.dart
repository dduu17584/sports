import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sportsprediction_mobile/core/api_client.dart';
import 'package:sportsprediction_mobile/core/storage_service.dart';
import 'package:sportsprediction_mobile/models/app_models.dart';
import 'package:sportsprediction_mobile/repositories/member_repository.dart';
import 'package:sportsprediction_mobile/screens/event_detail_screen.dart';
import 'package:sportsprediction_mobile/state/app_providers.dart';
import 'package:sportsprediction_mobile/state/auth_controller.dart';
import 'package:sportsprediction_mobile/state/bet_slip_controller.dart';
import 'package:sportsprediction_mobile/widgets/common_widgets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('event detail sheet renders without a page app bar', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final storage = StorageService();
    await storage.init();
    final repository = _DetailRepository(ApiClient(storage: storage));
    final auth = _FakeAuthController(
      repository,
      storage,
      const MemberUser(
        id: 1,
        account: 'member',
        nickname: 'Member',
        balance: 1000,
        currency: 'CNY',
      ),
    );
    final betSlip = BetSlipController(
      auth: auth,
      repository: repository,
      storage: storage,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memberRepositoryProvider.overrideWithValue(repository),
          authControllerProvider.overrideWith((ref) => auth),
          betSlipControllerProvider.overrideWith((ref) => betSlip),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: EventDetailScreen(
              eventId: 10,
              initialMatch: _match(),
              inSheet: true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(AppBar), findsNothing);
    expect(find.text('赛事详情'), findsOneWidget);
    expect(find.byIcon(Icons.close), findsOneWidget);
    expect(find.byIcon(Icons.schedule), findsOneWidget);
    expect(find.text("60'"), findsOneWidget);
    final badges = tester.widgetList<TeamBadge>(find.byType(TeamBadge));
    expect(badges.length, 2);
    expect(
      badges.map((badge) => badge.team.logo),
      containsAll(['group1/home-team.png', 'group1/away-team.png']),
    );
    expect(find.byKey(const ValueKey('detail-live-button')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('detail-animation-button')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('detail-live-button')));
    await tester.pump();
    expect(find.text('该赛事暂无直播地址'), findsOneWidget);
  });
}

class _DetailRepository extends MemberRepository {
  _DetailRepository(super.api);

  @override
  Future<SportMatch?> getMatchDetail(int eventId) async => _match();

  @override
  Future<List<EventCategory>> getEventCategories(int eventId) async {
    return const [
      EventCategory(categoryId: 'all', name: '所有投注', playCodes: []),
    ];
  }

  @override
  Future<List<EventMarket>> getEventMarkets(int eventId) async {
    return const [
      EventMarket(
        marketId: 20,
        playGroupId: 76,
        playCode: '4',
        playName: '测试盘口',
        playType: 'handicap',
        period: 'ft',
        lineText: '0',
        options: [
          OddsOption(key: 'HOME', code: 'HOME', name: '主队', odds: 2, status: 1),
        ],
      ),
    ];
  }
}

class _FakeAuthController extends AuthController {
  _FakeAuthController(super._repository, super._storage, this._user);

  final MemberUser? _user;

  @override
  MemberUser? get user => _user;
}

SportMatch _match() {
  return const SportMatch(
    id: 10,
    competitionId: 1,
    competitionName: '联赛',
    competitionFullName: '测试联赛',
    homeTeam: TeamBrief(id: 1, name: '主队', logo: 'group1/home-team.png'),
    awayTeam: TeamBrief(id: 2, name: '客队', logo: 'group1/away-team.png'),
    startTime: '2026-11-05T12:00:00+08:00',
    startAt: 1793851200000,
    stage: 'live',
    salable: true,
    score: ScoreInfo(home: 1, away: 0, progress: "60'"),
    markets: [],
  );
}
