import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sportsprediction_mobile/core/api_client.dart';
import 'package:sportsprediction_mobile/core/app_localizations.dart';
import 'package:sportsprediction_mobile/core/storage_service.dart';
import 'package:sportsprediction_mobile/models/app_models.dart';
import 'package:sportsprediction_mobile/repositories/member_repository.dart';
import 'package:sportsprediction_mobile/screens/orders_screen.dart';
import 'package:sportsprediction_mobile/state/app_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('order receipt shows over under direction instead of team name', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final storage = StorageService();
    await storage.init();
    final repository = _OrdersRepository(ApiClient(storage: storage));
    final locale = AppLocaleController(storage);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageProvider.overrideWithValue(storage),
          memberRepositoryProvider.overrideWithValue(repository),
          localeControllerProvider.overrideWith((ref) => locale),
        ],
        child: const MaterialApp(home: Scaffold(body: OrdersScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('大 8.5', findRichText: true), findsOneWidget);
    expect(find.textContaining('兄弟WA 8.5', findRichText: true), findsNothing);
  });

  for (final recordsMode in [false, true]) {
    testWidgets(
      '${recordsMode ? 'records' : 'orders'} show handicap live score at bet',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final storage = StorageService();
        await storage.init();
        final repository = _OrdersRepository(
          ApiClient(storage: storage),
          orders: const [
            BetOrder(
              id: 2,
              orderNo: 'B20261105110000123456',
              betType: 1,
              orderStatus: 2,
              settlementStatus: 0,
              totalAmount: 100,
              potentialWin: 200,
              winAmount: 0,
              profitAmount: 0,
              currency: 'CNY',
              placedAt: '2026-11-05T11:00:00+08:00',
              settledAt: '',
              items: [
                BetItem(
                  id: 2,
                  eventId: 73045,
                  playCode: '4',
                  playName: '全场让球',
                  marketName: '全场让球',
                  marketValue: '-0.5',
                  optionCode: 'HOME',
                  optionName: '-0.5',
                  optionValue: '主队 -0.5',
                  teamSideName: '主队',
                  liveScore: '2:1',
                  odds: 2,
                  betAmount: 100,
                  winAmount: 0,
                  settlementStatus: 0,
                  settlementResult: '',
                  leagueName: '测试联赛',
                  matchText: '主队 vs 客队',
                ),
              ],
            ),
          ],
        );
        final locale = AppLocaleController(storage);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              storageProvider.overrideWithValue(storage),
              memberRepositoryProvider.overrideWithValue(repository),
              localeControllerProvider.overrideWith((ref) => locale),
            ],
            child: MaterialApp(
              home: Scaffold(body: OrdersScreen(recordsMode: recordsMode)),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('下注时比分：2:1'), findsOneWidget);
      },
    );
  }
}

class _OrdersRepository extends MemberRepository {
  _OrdersRepository(super.api, {this.orders});

  final List<BetOrder>? orders;

  @override
  Future<List<BetOrder>> getOrders({
    String status = '',
    int page = 1,
    String startTime = '',
    String endTime = '',
    String keyword = '',
  }) async {
    return orders ??
        const [
          BetOrder(
            id: 1,
            orderNo: 'B20261104160801639338',
            betType: 1,
            orderStatus: 2,
            settlementStatus: 0,
            totalAmount: 100,
            potentialWin: 225,
            winAmount: 0,
            profitAmount: 0,
            currency: 'CNY',
            placedAt: '2026-11-04T16:08:01+08:00',
            settledAt: '',
            items: [
              BetItem(
                id: 357,
                eventId: 73044,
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
                leagueName: '印度孟买超级联赛',
                matchText: '兄弟WA vs 斯科斯特',
              ),
            ],
          ),
        ];
  }
}
