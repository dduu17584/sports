import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/api_client.dart';
import '../core/app_localizations.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../state/app_providers.dart';
import '../widgets/common_widgets.dart';
import '../widgets/locale_switcher.dart';

class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key, this.recordsMode = false});

  final bool recordsMode;

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  int _tab = 0;
  bool _loading = true;
  String? _error;
  List<BetOrder> _orders = const [];
  final TextEditingController _keywordController = TextEditingController();
  DateTimeRange? _dateRange;
  int _loadVersion = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _keywordController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final version = ++_loadVersion;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final orders = await ref
          .read(memberRepositoryProvider)
          .getOrders(
            status: widget.recordsMode
                ? ''
                : (_tab == 0 ? 'pending' : 'settled'),
            startTime: widget.recordsMode && _dateRange != null
                ? _dateStart(_dateRange!.start)
                : '',
            endTime: widget.recordsMode && _dateRange != null
                ? _dateEnd(_dateRange!.end)
                : '',
            keyword: widget.recordsMode ? _keywordController.text.trim() : '',
          );
      if (mounted && version == _loadVersion) {
        setState(() => _orders = orders);
      }
    } on ApiException catch (error) {
      if (mounted && version == _loadVersion) {
        setState(() => _error = error.message);
      }
    } catch (error) {
      if (mounted && version == _loadVersion) {
        setState(() => _error = '$error');
      }
    } finally {
      if (mounted && version == _loadVersion) {
        setState(() => _loading = false);
      }
    }
  }

  String _dateStart(DateTime value) {
    return DateFormat('yyyy-MM-dd HH:mm:ss')
        .format(DateTime(value.year, value.month, value.day));
  }

  String _dateEnd(DateTime value) {
    return DateFormat('yyyy-MM-dd HH:mm:ss').format(
      DateTime(value.year, value.month, value.day).add(const Duration(days: 1)),
    );
  }

  String _dateRangeText(AppStrings strings) {
    final range = _dateRange;
    if (range == null) return strings.allDates;
    final formatter = DateFormat('yyyy-MM-dd');
    return '${formatter.format(range.start)} ~ ${formatter.format(range.end)}';
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: _dateRange,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year, now.month, now.day),
      helpText: AppStrings.of(context).dateRange,
    );
    if (picked == null || !mounted) return;
    setState(() => _dateRange = picked);
    await _load();
  }

  Future<void> _resetFilters() async {
    _keywordController.clear();
    setState(() => _dateRange = null);
    await _load();
  }

  void _switchTab(int value) {
    if (_tab == value) return;
    setState(() => _tab = value);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.recordsMode ? strings.betRecords : strings.orders,
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              const LocaleSwitcher(width: 84, dense: true),
              const SizedBox(width: 4),
              IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
            ],
          ),
        ),
        if (widget.recordsMode)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Column(
              children: [
                TextField(
                  controller: _keywordController,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: strings.searchLeagueOrEvent,
                    prefixIcon: const Icon(Icons.search),
                    isDense: true,
                  ),
                  onSubmitted: (_) => _load(),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickDateRange,
                        icon: const Icon(Icons.date_range, size: 18),
                        label: Text(
                          _dateRangeText(strings),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: _load,
                      icon: const Icon(Icons.search, size: 18),
                      label: Text(strings.searchAction),
                    ),
                    if (_dateRange != null ||
                        _keywordController.text.trim().isNotEmpty) ...[
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: strings.reset,
                        onPressed: _resetFilters,
                        icon: const Icon(Icons.clear),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<int>(
              segments: [
                ButtonSegment(value: 0, label: Text(strings.pending)),
                ButtonSegment(value: 1, label: Text(strings.settled)),
              ],
              selected: {_tab},
              onSelectionChanged: (value) => _switchTab(value.first),
            ),
          ),
        const SizedBox(height: 8),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? ErrorState(message: _error!, onRetry: _load)
              : _orders.isEmpty
              ? EmptyState(
                  title: strings.noOrders,
                  icon: Icons.receipt_long_outlined,
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 100),
                    itemCount: _orders.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 7),
                    itemBuilder: (context, index) {
                      final order = _orders[index];
                      return _OrderCard(
                        order: order,
                        onTap: () => _showOrder(context, order),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  void _showOrder(BuildContext context, BetOrder order) {
    final strings = AppStrings.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.72,
          maxChildSize: 0.94,
          minChildSize: 0.45,
          builder: (context, scrollController) {
            return ListView(
              controller: scrollController,
              padding: const EdgeInsets.all(18),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        order.orderNo,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    _StatusTag(order: order),
                  ],
                ),
                const SizedBox(height: 12),
                _InfoRow(
                  label: strings.betType,
                  value: order.betType == 3 ? strings.parlay : strings.single,
                ),
                _InfoRow(
                  label: strings.placedAt,
                  value: formatTime(order.placedAt),
                ),
                _InfoRow(
                  label: strings.betAmount,
                  value: '${formatMoney(order.totalAmount)} ${order.currency}',
                ),
                _InfoRow(
                  label: strings.potentialPayout,
                  value: formatMoney(order.potentialWin),
                ),
                _InfoRow(
                  label: strings.actualPayout,
                  value: formatMoney(order.winAmount),
                ),
                _InfoRow(
                  label: strings.profitLoss,
                  value: formatMoney(order.profitAmount),
                ),
                const Divider(height: 28),
                ...order.items.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceHigh,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.matchText.isEmpty
                                ? '赛事 #${item.eventId}'
                                : item.matchText,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 5),
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(text: _orderItemDescription(item)),
                                const TextSpan(text: ' @ '),
                                TextSpan(
                                  text: formatOdds(item.odds),
                                  style: const TextStyle(color: AppTheme.brand),
                                ),
                              ],
                            ),
                            style: const TextStyle(
                              color: Color(0xFF2F74D0),
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              height: 1.35,
                            ),
                          ),
                          if (item.shouldShowLiveScore) ...[
                            const SizedBox(height: 7),
                            _LiveScoreAtBet(score: item.liveScore),
                          ],
                          if (item.score.isNotEmpty &&
                              item.settlementStatus != 0) ...[
                            const SizedBox(height: 5),
                            Text(
                              '赛果：${item.score}',
                              style: const TextStyle(
                                color: AppTheme.warning,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

bool _isPendingOrder(BetOrder order) {
  return order.settlementStatus == 0 &&
      (order.orderStatus == 1 || order.orderStatus == 2);
}

class _OrderStatusInfo {
  const _OrderStatusInfo({
    required this.label,
    required this.shortLabel,
    required this.color,
  });

  final String label;
  final String shortLabel;
  final Color color;
}

_OrderStatusInfo _orderStatusInfo(BetOrder order) {
  if (order.orderStatus == 3) {
    return const _OrderStatusInfo(
      label: '订单已取消',
      shortLabel: '取',
      color: Color(0xFF7B838F),
    );
  }
  if (order.orderStatus == 4) {
    return const _OrderStatusInfo(
      label: '订单已拒绝',
      shortLabel: '拒',
      color: Color(0xFF7B838F),
    );
  }
  if (order.orderStatus == 5) {
    return const _OrderStatusInfo(
      label: '订单已关闭',
      shortLabel: '关',
      color: Color(0xFF7B838F),
    );
  }
  return switch (order.settlementStatus) {
    1 => const _OrderStatusInfo(
      label: '已赢',
      shortLabel: '赢',
      color: AppTheme.positive,
    ),
    2 => const _OrderStatusInfo(
      label: '已输',
      shortLabel: '输',
      color: AppTheme.brand,
    ),
    3 => const _OrderStatusInfo(
      label: '和局',
      shortLabel: '和',
      color: AppTheme.warning,
    ),
    4 => const _OrderStatusInfo(
      label: '已作废',
      shortLabel: '废',
      color: Color(0xFF7B838F),
    ),
    5 => const _OrderStatusInfo(
      label: '部分结算',
      shortLabel: '半',
      color: AppTheme.warning,
    ),
    _ =>
      order.orderStatus == 1
          ? const _OrderStatusInfo(
              label: '等待确认',
              shortLabel: '待',
              color: Color(0xFF2385C7),
            )
          : const _OrderStatusInfo(
              label: '等待结算',
              shortLabel: '待',
              color: Color(0xFF2385C7),
            ),
  };
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.onTap});

  final BetOrder order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final groups = _groupOrderItems(order.items);
    final pending = _isPendingOrder(order);
    final status = _orderStatusInfo(order);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(
            color: status.color.withValues(alpha: pending ? 0.8 : 0.55),
            width: pending ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(9),
          child: ColoredBox(
            color: pending ? const Color(0xFFF0F6FA) : const Color(0xFFF4F2EE),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (groups.isEmpty)
                  _MatchHeader(
                    leagueName: '足球',
                    matchText: '赛事信息暂缺',
                    order: order,
                  )
                else
                  for (var index = 0; index < groups.length; index++) ...[
                    _MatchHeader(
                      leagueName: groups[index].leagueName,
                      matchText: groups[index].matchText,
                      order: order,
                      showStatus: index == 0,
                    ),
                    _MatchBody(items: groups[index].items),
                  ],
                _OrderReceiptFooter(order: order, pending: pending),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OrderMatchGroup {
  const _OrderMatchGroup({
    required this.leagueName,
    required this.matchText,
    required this.items,
  });

  final String leagueName;
  final String matchText;
  final List<BetItem> items;
}

List<_OrderMatchGroup> _groupOrderItems(List<BetItem> items) {
  final groups = <String, List<BetItem>>{};
  for (final item in items) {
    final key =
        '${item.leagueName}\u0000${item.matchText}\u0000${item.eventId}';
    groups.putIfAbsent(key, () => []).add(item);
  }
  return groups.values
      .map((items) {
        final first = items.first;
        return _OrderMatchGroup(
          leagueName: first.leagueName.isEmpty ? '足球' : first.leagueName,
          matchText: first.matchText.isEmpty
              ? '赛事 #${first.eventId}'
              : first.matchText,
          items: List.unmodifiable(items),
        );
      })
      .toList(growable: false);
}

class _MatchHeader extends StatelessWidget {
  const _MatchHeader({
    required this.leagueName,
    required this.matchText,
    required this.order,
    this.showStatus = false,
  });

  final String leagueName;
  final String matchText;
  final BetOrder order;
  final bool showStatus;

  @override
  Widget build(BuildContext context) {
    final pending = _isPendingOrder(order);
    final status = _orderStatusInfo(order);
    return ColoredBox(
      color: pending ? const Color(0xFF17354A) : const Color(0xFF2D2729),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    leagueName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    matchText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFE8E4E2),
                      fontSize: 14,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            if (showStatus) ...[
              if (order.betType == 3)
                Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    '串关',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              Text(
                status.label,
                style: TextStyle(
                  color: pending
                      ? const Color(0xFFB9DFF7)
                      : const Color(0xFFE8E4E2),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 7),
              _OrderStatusCircle(order: order),
            ] else
              Container(
                width: 26,
                height: 26,
                decoration: const BoxDecoration(
                  color: Color(0xFF1B79B8),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.sports_soccer,
                  size: 16,
                  color: Colors.white,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MatchBody extends StatelessWidget {
  const _MatchBody({required this.items});

  final List<BetItem> items;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < items.length; index++) ...[
            if (index > 0)
              const Divider(height: 18, thickness: 1, color: Color(0xFFE1DCD5)),
            _BetItemReceipt(item: items[index]),
          ],
        ],
      ),
    );
  }
}

class _BetItemReceipt extends StatelessWidget {
  const _BetItemReceipt({required this.item});

  final BetItem item;

  @override
  Widget build(BuildContext context) {
    final title = <String>[
      '足球',
      if (item.playName.isNotEmpty) item.playName,
      if (item.score.isNotEmpty) '(${item.score})',
    ].join(' ');
    final selection = betItemSelectionLabel(item);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Color(0xFF171717),
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 7),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: selection),
              const TextSpan(text: ' @ '),
              TextSpan(
                text: formatOdds(item.odds),
                style: const TextStyle(color: Color(0xFFB52A26)),
              ),
            ],
          ),
          style: const TextStyle(
            color: Color(0xFF2F74D0),
            fontSize: 17,
            fontWeight: FontWeight.w700,
            height: 1.35,
          ),
        ),
        if (item.shouldShowLiveScore) ...[
          const SizedBox(height: 7),
          _LiveScoreAtBet(score: item.liveScore),
        ],
      ],
    );
  }
}

class _LiveScoreAtBet extends StatelessWidget {
  const _LiveScoreAtBet({required this.score});

  final String score;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFE1F1FB),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.sports_soccer, size: 14, color: Color(0xFF1D6FA8)),
          const SizedBox(width: 5),
          Text(
            '${strings.scoreAtBet}：$score',
            style: const TextStyle(
              color: Color(0xFF1D6FA8),
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

String _orderItemDescription(BetItem item) {
  final market = [
    item.playName,
    item.marketValue,
  ].where((value) => value.trim().isNotEmpty).join(' ');
  final selection = betItemSelectionLabel(item);
  if (market.isEmpty) return selection;
  if (selection.isEmpty) return market;
  return '$market $selection';
}

String betItemSelectionLabel(BetItem item) {
  final parts = <String>[];
  if (item.isOverUnder) {
    final option = item.overUnderSelection;
    if (option.isNotEmpty) parts.add(option);
  } else if (item.teamSideName.isNotEmpty) {
    parts.add(item.teamSideName);
  } else {
    final option = item.optionValue.isNotEmpty
        ? item.optionValue
        : item.optionName;
    if (option.isNotEmpty) parts.add(option);
  }
  if (!item.isOverUnder && item.marketValue.isNotEmpty) {
    parts.add(item.marketValue);
  }
  if (parts.isEmpty && item.optionCode.isNotEmpty) parts.add(item.optionCode);
  return parts.join(' ');
}

class _OrderReceiptFooter extends StatelessWidget {
  const _OrderReceiptFooter({required this.order, required this.pending});

  final BetOrder order;
  final bool pending;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 11),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(0xFFE1DCD5))),
      ),
      child: Column(
        children: [
          if (pending) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: _AmountPair(
                    label: '投注金额',
                    value: formatMoney(order.totalAmount),
                    valueColor: const Color(0xFFB52A26),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _AmountPair(
                    label: '预计可赢',
                    value: formatMoney(order.potentialWin),
                    alignRight: true,
                    valueColor: const Color(0xFF1D6FA8),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFE1F1FB),
                borderRadius: BorderRadius.circular(5),
              ),
              child: const Row(
                children: [
                  Icon(Icons.schedule, size: 14, color: Color(0xFF1D6FA8)),
                  SizedBox(width: 6),
                  Text(
                    '比赛结束后自动结算',
                    style: TextStyle(
                      color: Color(0xFF1D6FA8),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _SettlementMetric(
                    label: '投注金额',
                    value: formatMoney(order.totalAmount),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SettlementMetric(
                    label: '实际派彩',
                    value: formatMoney(order.winAmount),
                    color: AppTheme.positive,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SettlementMetric(
                    label: '盈亏',
                    value: _signedMoney(order.profitAmount),
                    color: _profitColor(order.profitAmount),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  order.orderNo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF6E6761),
                    fontSize: 11,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${_receiptTime(order.placedAt)}（欧洲盘）',
                style: const TextStyle(color: Color(0xFF5C5550), fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _signedMoney(double value) {
    if (value > 0) return '+${formatMoney(value)}';
    return formatMoney(value);
  }

  Color _profitColor(double value) {
    if (value > 0) return AppTheme.positive;
    if (value < 0) return AppTheme.brand;
    return const Color(0xFF5C5550);
  }

  String _receiptTime(String value) {
    final parsed = DateTime.tryParse(value)?.toLocal();
    if (parsed == null) return value;
    final now = DateTime.now();
    final sameDay =
        parsed.year == now.year &&
        parsed.month == now.month &&
        parsed.day == now.day;
    return DateFormat(sameDay ? 'HH:mm:ss' : 'MM-dd HH:mm').format(parsed);
  }
}

class _SettlementMetric extends StatelessWidget {
  const _SettlementMetric({
    required this.label,
    required this.value,
    this.color = const Color(0xFF171717),
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Color(0xFF6E6761), fontSize: 11),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: color,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _AmountPair extends StatelessWidget {
  const _AmountPair({
    required this.label,
    required this.value,
    this.alignRight = false,
    this.valueColor = const Color(0xFF171717),
  });

  final String label;
  final String value;
  final bool alignRight;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: alignRight
          ? MainAxisAlignment.end
          : MainAxisAlignment.start,
      children: [
        Text(
          '$label: ',
          style: const TextStyle(color: Color(0xFF5C5550), fontSize: 12),
        ),
        Flexible(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: valueColor,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

class _OrderStatusCircle extends StatelessWidget {
  const _OrderStatusCircle({required this.order});

  final BetOrder order;

  @override
  Widget build(BuildContext context) {
    final status = _orderStatusInfo(order);
    return Container(
      width: 26,
      height: 26,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: status.color, shape: BoxShape.circle),
      child: Text(
        status.shortLabel,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _StatusTag extends StatelessWidget {
  const _StatusTag({required this.order});

  final BetOrder order;

  @override
  Widget build(BuildContext context) {
    final status = _orderStatusInfo(order);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: status.color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          color: status.color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const Spacer(),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
