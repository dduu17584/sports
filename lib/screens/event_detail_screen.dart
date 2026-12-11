import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api_client.dart';
import '../core/app_localizations.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../state/app_providers.dart';
import '../widgets/bet_slip_sheet.dart';
import '../widgets/common_widgets.dart';
import 'broadcast_screen.dart';
import 'sports_screen.dart';

Future<void> showEventDetailSheet(
  BuildContext context, {
  required int eventId,
  SportMatch? initialMatch,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppTheme.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.94,
      child: EventDetailScreen(
        eventId: eventId,
        initialMatch: initialMatch,
        inSheet: true,
      ),
    ),
  );
}

class EventDetailScreen extends ConsumerStatefulWidget {
  const EventDetailScreen({
    super.key,
    required this.eventId,
    this.initialMatch,
    this.inSheet = false,
  });

  final int eventId;
  final SportMatch? initialMatch;
  final bool inSheet;

  @override
  ConsumerState<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends ConsumerState<EventDetailScreen> {
  static const _liveDataRefreshInterval = Duration(seconds: 3);

  SportMatch? _match;
  List<EventCategory> _categories = const [];
  List<EventMarket> _markets = const [];
  String _selectedCategoryId = '';
  String? _error;
  bool _loading = true;
  final Set<String> _collapsedMarketKeys = {};
  Timer? _liveDataTimer;
  bool _refreshingLiveData = false;
  _DetailMediaMode? _activeMedia;

  @override
  void initState() {
    super.initState();
    _match = widget.initialMatch;
    _load();
    _liveDataTimer = Timer.periodic(
      _liveDataRefreshInterval,
      (_) => _refreshLiveData(),
    );
  }

  @override
  void dispose() {
    _liveDataTimer?.cancel();
    super.dispose();
  }

  Future<void> _refreshLiveData() async {
    if (!mounted || _refreshingLiveData) return;
    _refreshingLiveData = true;
    try {
      final repo = ref.read(memberRepositoryProvider);
      final results = await Future.wait([
        repo.getMatchDetail(widget.eventId),
        repo.getEventMarkets(widget.eventId),
      ]);
      final match = results[0] as SportMatch?;
      final markets = results[1] as List<EventMarket>;
      if (!mounted) return;
      setState(() {
        if (match != null) _match = match;
        _markets = markets;
      });
      if (match != null) {
        ref.read(betSlipControllerProvider).syncLiveSelections([match]);
      }
    } on ApiException {
      // 静默刷新失败时保留当前比分与赔率，避免打断投注。
    } catch (_) {
      // 同上；用户仍可下拉手动刷新。
    } finally {
      _refreshingLiveData = false;
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(memberRepositoryProvider);
      final results = await Future.wait([
        repo.getMatchDetail(widget.eventId),
        repo.getEventCategories(widget.eventId),
        repo.getEventMarkets(widget.eventId),
      ]);
      if (!mounted) return;
      _match = results[0] as SportMatch?;
      _categories = results[1] as List<EventCategory>;
      _markets = results[2] as List<EventMarket>;
      _selectedCategoryId = _categories.isEmpty
          ? ''
          : _categories.first.categoryId;
      final match = _match;
      if (match != null) {
        ref.read(betSlipControllerProvider).syncLiveSelections([match]);
      }
    } on ApiException catch (error) {
      _error = error.message;
    } catch (error) {
      _error = '$error';
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  List<EventMarket> get _visibleMarkets {
    if (_selectedCategoryId.isEmpty) return _markets;
    EventCategory? category;
    for (final item in _categories) {
      if (item.categoryId == _selectedCategoryId) {
        category = item;
        break;
      }
    }
    if (category == null || category.playCodes.isEmpty) return _markets;
    final codes = category.playCodes.toSet();
    return _markets
        .where((market) => codes.contains(market.playCode))
        .toList(growable: false);
  }

  bool get _allVisibleMarketsCollapsed {
    final markets = _visibleMarkets;
    return markets.isNotEmpty &&
        markets.every(
          (market) => _collapsedMarketKeys.contains(_marketKey(market)),
        );
  }

  String _marketKey(EventMarket market) {
    return '${market.marketId}:${market.playCode}:'
        '${market.period}:${market.lineText}';
  }

  void _toggleMarket(EventMarket market) {
    final key = _marketKey(market);
    setState(() {
      if (!_collapsedMarketKeys.add(key)) {
        _collapsedMarketKeys.remove(key);
      }
    });
  }

  void _toggleAllMarkets() {
    final keys = _visibleMarkets.map(_marketKey).toSet();
    final collapse = !_allVisibleMarketsCollapsed;
    setState(() {
      if (collapse) {
        _collapsedMarketKeys.addAll(keys);
      } else {
        _collapsedMarketKeys.removeAll(keys);
      }
    });
  }

  void _toggleMedia(_DetailMediaMode mode) {
    final match = _match;
    if (match == null) return;
    final url = mode == _DetailMediaMode.animation
        ? match.animationUrl
        : (match.liveVideoUrl.isNotEmpty ? match.liveVideoUrl : match.referUrl);
    if (url.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              mode == _DetailMediaMode.animation ? '该赛事暂无动画直播地址' : '该赛事暂无直播地址',
            ),
          ),
        );
      return;
    }
    setState(() {
      _activeMedia = _activeMedia == mode ? null : mode;
    });
  }

  void _pick(EventMarket eventMarket, OddsOption option) {
    final match = _match;
    if (match == null) return;
    final market = eventMarket.toMarket();
    final selection = selectionFrom(match, market, option);
    final added = ref
        .read(betSlipControllerProvider)
        .toggleSelection(selection);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(added ? '已加入投注单' : '已从投注单移除'),
          duration: const Duration(milliseconds: 900),
        ),
      );
  }

  void _openSlip() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) =>
          const FractionallySizedBox(heightFactor: 0.92, child: BetSlipSheet()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final slip = ref.watch(betSlipControllerProvider);
    final match = _match;
    final floatingActionButton = slip.selections.isEmpty
        ? null
        : Badge(
            label: Text('${slip.selections.length}'),
            child: FloatingActionButton(
              heroTag: 'detail-bet-slip',
              onPressed: _openSlip,
              backgroundColor: slip.hasLimitIssues
                  ? AppTheme.warning
                  : AppTheme.brand,
              foregroundColor: Colors.white,
              child: const Icon(Icons.receipt_long),
            ),
          );
    final body = _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
        ? ErrorState(message: _error!, onRetry: _load)
        : match == null
        ? const EmptyState(title: '赛事不存在')
        : RefreshIndicator(
            onRefresh: _load,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: _MatchHeader(
                    match: match,
                    activeMedia: _activeMedia,
                    onMediaTap: _toggleMedia,
                    onCloseMedia: () {
                      if (_activeMedia != null) {
                        setState(() => _activeMedia = null);
                      }
                    },
                  ),
                ),
                if (_categories.isNotEmpty)
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 56,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        scrollDirection: Axis.horizontal,
                        itemCount: _categories.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final category = _categories[index];
                          return ChoiceChip(
                            label: Text(category.name),
                            selected:
                                _selectedCategoryId == category.categoryId,
                            onSelected: (_) {
                              setState(() {
                                _selectedCategoryId = category.categoryId;
                              });
                            },
                          );
                        },
                      ),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Text(
                                strings.markets,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.surfaceHigh,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '${_visibleMarkets.length} 个盘口',
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_visibleMarkets.isNotEmpty)
                          TextButton.icon(
                            onPressed: _toggleAllMarkets,
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            icon: Icon(
                              _allVisibleMarketsCollapsed
                                  ? Icons.unfold_more
                                  : Icons.unfold_less,
                              size: 17,
                            ),
                            label: Text(
                              _allVisibleMarketsCollapsed ? '全部展开' : '全部折叠',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (_visibleMarkets.isEmpty)
                  const SliverFillRemaining(
                    child: EmptyState(title: '当前玩法暂无可投注盘口'),
                  )
                else
                  SliverList.separated(
                    itemCount: _visibleMarkets.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final market = _visibleMarkets[index];
                      final key = _marketKey(market);
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: _MarketCard(
                          market: market,
                          match: match,
                          collapsed: _collapsedMarketKeys.contains(key),
                          isSelected: (option) => slip.isSelected(
                            selectionKey(match, market.toMarket(), option),
                          ),
                          onToggle: () => _toggleMarket(market),
                          onPick: (option) => _pick(market, option),
                        ),
                      );
                    },
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 32)),
              ],
            ),
          );
    if (widget.inSheet) {
      return Scaffold(
        backgroundColor: AppTheme.background,
        floatingActionButton: floatingActionButton,
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      strings.detail,
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    tooltip: '刷新',
                    onPressed: _load,
                    icon: const Icon(Icons.refresh),
                  ),
                  IconButton(
                    tooltip: '关闭',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Expanded(child: body),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(strings.detail)),
      floatingActionButton: floatingActionButton,
      body: body,
    );
  }
}

class _MarketCard extends StatelessWidget {
  const _MarketCard({
    required this.market,
    required this.match,
    required this.collapsed,
    required this.isSelected,
    required this.onToggle,
    required this.onPick,
  });

  final EventMarket market;
  final SportMatch match;
  final bool collapsed;
  final bool Function(OddsOption option) isSelected;
  final VoidCallback onToggle;
  final ValueChanged<OddsOption> onPick;

  @override
  Widget build(BuildContext context) {
    final title = market.lineText.isEmpty
        ? market.playName
        : '${market.playName} ${market.lineText}';
    return SectionCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 9, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${market.options.length} 个选项 · '
                          '${market.period == 'ht' ? '上半场' : '全场'}',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  AnimatedRotation(
                    turns: collapsed ? 0 : 0.5,
                    duration: const Duration(milliseconds: 180),
                    child: const Icon(
                      Icons.keyboard_arrow_down,
                      color: AppTheme.brand,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            alignment: Alignment.topCenter,
            child: collapsed
                ? const SizedBox(width: double.infinity)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Divider(height: 1, color: AppTheme.border),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          const spacing = 8.0;
                          const columns = 2;
                          final availableWidth = constraints.maxWidth - 28;
                          final width =
                              (availableWidth - spacing * (columns - 1)) /
                              columns;
                          return Padding(
                            padding: const EdgeInsets.all(14),
                            child: Wrap(
                              spacing: spacing,
                              runSpacing: spacing,
                              children: market.options
                                  .map(
                                    (option) => SizedBox(
                                      width: width,
                                      child: OddsButton(
                                        key: ValueKey(
                                          '${market.marketId}:${market.lineText}:${option.code}',
                                        ),
                                        option: option,
                                        label: oddsOptionDisplayName(
                                          match,
                                          market.toMarket(),
                                          option,
                                        ),
                                        lightStyle: true,
                                        selected: isSelected(option),
                                        onTap:
                                            match.salable && option.status != 0
                                            ? () => onPick(option)
                                            : null,
                                      ),
                                    ),
                                  )
                                  .toList(growable: false),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

enum _DetailMediaMode { live, animation }

class _MatchHeader extends StatelessWidget {
  const _MatchHeader({
    required this.match,
    required this.activeMedia,
    required this.onMediaTap,
    required this.onCloseMedia,
  });

  final SportMatch match;
  final _DetailMediaMode? activeMedia;
  final ValueChanged<_DetailMediaMode> onMediaTap;
  final VoidCallback onCloseMedia;

  @override
  Widget build(BuildContext context) {
    final score = match.score;
    final playing = activeMedia != null;
    final strings = AppStrings.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      padding: EdgeInsets.fromLTRB(10, playing ? 10 : 14, 10, 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [const Color(0xFF2A1620), AppTheme.surface],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF3A2731)),
      ),
      child: Column(
        children: [
          Text(
            match.competitionFullName.isEmpty
                ? match.competitionName
                : match.competitionFullName,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (match.gameMaintenance) ...[
            const SizedBox(height: 7),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.warning.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(
                  color: AppTheme.warning.withValues(alpha: 0.45),
                ),
              ),
              child: Text(
                strings.gameMaintenanceTip,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.warning,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
          const SizedBox(height: 5),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.schedule,
                size: 12,
                color: Theme.of(context).colorScheme.outline,
              ),
              const SizedBox(width: 4),
              Text(
                formatTime(match.startTime),
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: Theme.of(context).colorScheme.outline),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (playing)
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final height = activeMedia == _DetailMediaMode.animation
                      ? (constraints.maxWidth / 1.95).clamp(180.0, 300.0)
                      : (constraints.maxWidth * 0.56).clamp(230.0, 360.0);
                  return Stack(
                    children: [
                      SizedBox(
                        key: const ValueKey('detail-inline-broadcast'),
                        width: double.infinity,
                        height: height,
                        child: BroadcastScreen(
                          key: ValueKey(activeMedia!.name),
                          eventId: match.id,
                          animation: activeMedia == _DetailMediaMode.animation,
                          initialMatch: match,
                          embedded: true,
                        ),
                      ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Material(
                          color: Colors.black.withValues(alpha: 0.62),
                          shape: const CircleBorder(),
                          child: IconButton(
                            key: const ValueKey('detail-media-close'),
                            tooltip: '收起直播，返回赛事信息',
                            visualDensity: VisualDensity.compact,
                            onPressed: onCloseMedia,
                            color: Colors.white,
                            icon: const Icon(Icons.close, size: 20),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            )
          else
            Row(
              children: [
                Expanded(child: _HeaderTeam(team: match.homeTeam)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Column(
                    children: [
                      if (score != null)
                        Text(
                          '${score.home} : ${score.away}',
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            color: AppTheme.brand,
                          ),
                        )
                      else
                        const SizedBox.shrink(),
                      const SizedBox(height: 4),
                      Text(
                        _statusText(score),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Expanded(child: _HeaderTeam(team: match.awayTeam, right: true)),
              ],
            ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _mediaButton(
                context,
                mode: _DetailMediaMode.live,
                icon: Icons.live_tv_outlined,
                label: AppStrings.of(context).liveVideo,
                key: const ValueKey('detail-live-button'),
              ),
              const SizedBox(width: 10),
              _mediaButton(
                context,
                mode: _DetailMediaMode.animation,
                icon: Icons.sports_soccer,
                label: AppStrings.of(context).animationLive,
                key: const ValueKey('detail-animation-button'),
              ),
            ],
          ),
          if (playing) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    match.homeTeam.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    score == null
                        ? _statusText(score)
                        : '${score.home} : ${score.away}',
                    style: TextStyle(
                      color: score == null ? null : AppTheme.brand,
                      fontSize: score == null ? 13 : 24,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    match.awayTeam.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _mediaButton(
    BuildContext context, {
    required _DetailMediaMode mode,
    required IconData icon,
    required String label,
    required Key key,
  }) {
    final selected = activeMedia == mode;
    void onPressed() => onMediaTap(mode);
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(0, 38)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 14),
      ),
    );
    if (selected) {
      return FilledButton.icon(
        key: key,
        onPressed: onPressed,
        style: style,
        icon: Icon(icon, size: 18),
        label: Text(label),
      );
    }
    return OutlinedButton.icon(
      key: key,
      onPressed: onPressed,
      style: style,
      icon: Icon(icon, size: 18),
      label: Text(label),
    );
  }

  String _statusText(ScoreInfo? score) {
    if (match.stage != 'live') return '未开赛';
    if (score == null) return '滚球中';
    final phase = score.phase.isEmpty ? score.progress : score.phase;
    final clock = score.clock.isEmpty ? score.progress : score.clock;
    if (phase.isEmpty) return clock.isEmpty ? '滚球中' : clock;
    if (clock.isEmpty || clock == phase) return phase;
    return '$phase  $clock';
  }
}

class _HeaderTeam extends StatelessWidget {
  const _HeaderTeam({required this.team, this.right = false});

  final TeamBrief team;
  final bool right;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TeamBadge(team: team, size: 42),
        const SizedBox(height: 8),
        Text(
          team.name,
          maxLines: 2,
          textAlign: right ? TextAlign.right : TextAlign.left,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
