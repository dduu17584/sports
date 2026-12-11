import 'package:uuid/uuid.dart';

import '../core/api_client.dart';
import '../models/app_models.dart';

class MemberRepository {
  MemberRepository(this._api);

  final ApiClient _api;
  final Uuid _uuid = const Uuid();

  Future<LoginResult> login(String account, String password) async {
    final data = await _api.post(
      '/member/login',
      data: {'account': account, 'password': password},
    );
    return LoginResult.fromJson(_map(data));
  }

  Future<LoginResult> guestLogin() async {
    final data = await _api.post('/member/guest-login');
    return LoginResult.fromJson(_map(data));
  }

  Future<void> logout() async {
    await _api.post('/member/logout');
  }

  Future<MemberUser> getInfo() async {
    final data = await _api.get('/member/info');
    return MemberUser.fromJson(_map(data));
  }

  Future<void> changePassword({
    required String password,
    required String newPassword,
  }) async {
    await _api.post(
      '/member/change-password',
      data: {'password': password, 'newPassword': newPassword},
    );
  }

  Future<List<LeagueNav>> getLeagueNavs(String tab) async {
    final data = await _api.get(
      '/member/sport/league-navs',
      query: {'tab': tab},
    );
    return parseList(_rawList(data), LeagueNav.fromJson);
  }

  Future<List<SportMatch>> getMatches(String tab) async {
    final data = await _api.get('/member/sport/matches', query: {'tab': tab});
    return parseList(_rawList(data), SportMatch.fromJson);
  }

  Future<SportSections> getSportSections(String tab) async {
    final data = await _api.get('/member/sport/sections', query: {'tab': tab});
    return SportSections.fromJson(_map(data));
  }

  Future<List<SportMatch>> getMatchDetails(List<int> eventIds) async {
    if (eventIds.isEmpty) return const [];
    final data = await _api.post(
      '/member/sport/matches/detail',
      data: {'eventIds': eventIds, 'categoryName': '', 'pids': ''},
    );
    return parseList(_rawList(data), SportMatch.fromJson);
  }

  Future<List<SportMatch>> searchMatches(String keyword) async {
    final data = await _api.get(
      '/member/sport/search',
      query: {'kw': keyword, 'limit': 30},
    );
    return parseList(_rawList(data), SportMatch.fromJson);
  }

  Future<SportMatch?> getMatchDetail(int eventId) async {
    final data = await _api.post(
      '/member/sport/matches/detail',
      data: {
        'eventIds': [eventId],
        'categoryName': '',
        'pids': '',
      },
    );
    final list = parseList(_rawList(data), SportMatch.fromJson);
    return list.isEmpty ? null : list.first;
  }

  Future<List<EventCategory>> getEventCategories(int eventId) async {
    final data = await _api.get(
      '/member/sport/event-categories',
      query: {'eventId': eventId},
    );
    return parseList(_rawList(data), EventCategory.fromJson);
  }

  Future<List<EventMarket>> getEventMarkets(int eventId) async {
    final data = await _api.get(
      '/member/sport/event-markets',
      query: {'eventId': eventId},
    );
    return parseList(_rawList(data), EventMarket.fromJson);
  }

  Future<List<MemberEventIncident>> getEventIncidents(int eventId) async {
    final data = await _api.get(
      '/member/sport/event-incidents',
      query: {'eventId': eventId},
    );
    return parseList(_rawList(data), MemberEventIncident.fromJson);
  }

  Future<BetPlacementResult> placeBet({
    required String mode,
    required List<BetSelection> selections,
    required Map<String, double> singleStakes,
    required double parlayStake,
    required String idempotencyKey,
  }) async {
    final data = await _api.post(
      '/member/bet/place',
      data: {
        'mode': mode,
        'items': selections
            .map(
              (selection) => selection.toRequestItem(
                mode == 'single' ? (singleStakes[selection.key] ?? 0) : 0,
              ),
            )
            .toList(growable: false),
        if (mode == 'parlay') 'parlayStake': parlayStake,
        'idempotencyKey': idempotencyKey,
      },
    );
    return BetPlacementResult.fromJson(_map(data));
  }

  Future<List<BetOrder>> getOrders({
    String status = '',
    int page = 1,
    String startTime = '',
    String endTime = '',
    String keyword = '',
  }) async {
    final data = await _api.get(
      '/member/bet/orders',
      query: {
        'page': page,
        'pageSize': 50,
        if (status.isNotEmpty) 'status': status,
        if (startTime.isNotEmpty) 'startTime': startTime,
        if (endTime.isNotEmpty) 'endTime': endTime,
        if (keyword.isNotEmpty) 'keyword': keyword,
      },
    );
    final map = _map(data);
    return parseList(map['list'], BetOrder.fromJson);
  }

  Future<MallHome> getMallHome({int? categoryId}) async {
    final data = await _api.get(
      '/member/mall/home',
      query: categoryId == null ? null : {'categoryId': categoryId},
    );
    return MallHome.fromJson(_map(data));
  }

  Future<MallRedeemResult> redeemMallProduct({
    required MallProduct product,
    MallSku? sku,
    required int quantity,
    required String receiverName,
    required String receiverPhone,
    required String receiverAddress,
    String remark = '',
  }) async {
    final data = await _api.post(
      '/member/mall/redeem',
      data: {
        'productId': product.id,
        if (sku != null) 'skuId': sku.id,
        'quantity': quantity,
        'receiverName': receiverName,
        'receiverPhone': receiverPhone,
        'receiverAddress': receiverAddress,
        'remark': remark,
        'clientRequestId': _uuid.v4(),
      },
    );
    return MallRedeemResult.fromJson(_map(data));
  }

  Future<List<MemberNotice>> getNotices() async {
    final data = await _api.get('/member/sport/notices/all');
    return parseList(_rawList(data), MemberNotice.fromJson);
  }

  Map<String, dynamic> _map(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    return const {};
  }

  dynamic _rawList(dynamic value) {
    if (value is Map<String, dynamic>) {
      return value['data'] ?? value['list'] ?? value;
    }
    return value;
  }
}
