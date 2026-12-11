import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/app_localizations.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../state/app_providers.dart';
import '../state/sports_controller.dart';
import '../widgets/app_update_dialog.dart';
import '../widgets/common_widgets.dart';
import '../widgets/locale_switcher.dart';
import 'broadcast_screen.dart';
import 'event_detail_screen.dart';
import 'match_insight_screens.dart';

class SportsScreen extends ConsumerStatefulWidget {
  const SportsScreen({super.key});

  @override
  ConsumerState<SportsScreen> createState() => _SportsScreenState();
}

class _SportsScreenState extends ConsumerState<SportsScreen>
    with WidgetsBindingObserver {
  final Set<String> _collapsedLeagueKeys = {};
  late final SportsController _sportsController;
  late final ProviderSubscription<SportsController> _sportsSubscription;
  bool _updateChecked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sportsController = ref.read(sportsControllerProvider);
    _sportsSubscription = ref.listenManual<SportsController>(
      sportsControllerProvider,
      (_, next) {
        if (next.hasNetworkMatches) {
          ref.read(betSlipControllerProvider).syncLiveSelections(next.matches);
        }
      },
      fireImmediately: true,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _sportsController.startPolling();
      if (!_updateChecked) {
        _updateChecked = true;
        checkForAppUpdate(context, ref, manual: false);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sportsSubscription.close();
    _sportsController.stopPolling();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _sportsController;
    if (state == AppLifecycleState.resumed) {
      controller.load(silent: true);
      controller.startPolling();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      controller.stopPolling();
    }
  }

  void _openLive(SportMatch match, {required bool animation}) {
    final url = animation
        ? match.animationUrl
        : (match.liveVideoUrl.isNotEmpty ? match.liveVideoUrl : match.referUrl);
    if (url.isEmpty) {
      _showMessage(animation ? '该赛事暂无动画直播地址' : '该赛事暂无直播地址');
      return;
    }
    _showMatchSheet(
      BroadcastScreen(
        eventId: match.id,
        animation: animation,
        initialMatch: match,
        inSheet: true,
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _openScoreboard(SportMatch match) {
    _showMatchSheet(
      ScoreboardScreen(eventId: match.id, initialMatch: match, inSheet: true),
    );
  }

  void _openAnalysis(SportMatch match) {
    _showMatchSheet(
      MatchAnalysisScreen(
        eventId: match.id,
        initialMatch: match,
        inSheet: true,
      ),
    );
  }

  void _showMatchSheet(Widget child) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppTheme.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => FractionallySizedBox(heightFactor: 0.94, child: child),
    );
  }

  void _toggleLeague(String key) {
    setState(() {
      if (!_collapsedLeagueKeys.add(key)) {
        _collapsedLeagueKeys.remove(key);
      }
    });
  }

  void _toggleAllLeagues(List<_LeagueGroup> groups) {
    if (groups.isEmpty) return;
    final keys = groups.map((group) => group.key);
    final allCollapsed = groups.every(
      (group) => _collapsedLeagueKeys.contains(group.key),
    );
    setState(() {
      if (allCollapsed) {
        _collapsedLeagueKeys.removeAll(keys);
      } else {
        _collapsedLeagueKeys.addAll(keys);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final auth = ref.watch(authControllerProvider);
    final controller = ref.watch(sportsControllerProvider);
    final matches = controller.visibleMatches;
    final sectionLeagues =
        controller.sections?.all ?? const <SportSectionLeague>[];
    final leagueLogos = {
      for (final league in sectionLeagues) league.id: league.logoUrl,
    };
    final grouped = _groupMatches(matches, leagueLogos);
    final allCollapsed =
        grouped.isNotEmpty &&
        grouped.every((group) => _collapsedLeagueKeys.contains(group.key));

    return RefreshIndicator(
      onRefresh: controller.load,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings.appName,
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          auth.user?.nickname ?? strings.guest,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  _AmountPill(
                    label: strings.balance,
                    value:
                        '${formatMoney(auth.user?.amountValue ?? 0)} '
                        '${auth.user?.isCredit == true ? strings.amount : auth.user?.currency ?? ''}',
                  ),
                ],
              ),
            ),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: _PinnedHeaderDelegate(
              child: Container(
                color: AppTheme.background,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: _TabSelector(
                        value: controller.tab,
                        tabs: {
                          'live': strings.live,
                          'today': strings.today,
                          'early': strings.early,
                        },
                        onChanged: controller.setTab,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const LocaleSwitcher(width: 84, dense: true),
                    IconButton(
                      tooltip: strings.search,
                      onPressed: () => context.push('/search'),
                      icon: const Icon(Icons.search),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (controller.navs.isNotEmpty)
            SliverToBoxAdapter(
              child: SizedBox(
                height: 52,
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(strings.all),
                        selected: controller.selectedNavKey.isEmpty,
                        onSelected: (_) {
                          if (controller.selectedNavKey.isNotEmpty) {
                            controller.selectNav(controller.selectedNavKey);
                          }
                        },
                      ),
                    ),
                    ...controller.navs.map(
                      (nav) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(
                            nav.count > 0
                                ? '${nav.name} ${nav.count}'
                                : nav.name,
                          ),
                          selected: controller.selectedNavKey == nav.key,
                          onSelected: (_) {
                            controller.selectNav(nav.key);
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (grouped.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    key: const ValueKey('league-collapse-all-toggle'),
                    onPressed: () => _toggleAllLeagues(grouped),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      minimumSize: const Size(0, 32),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: Icon(
                      allCollapsed ? Icons.unfold_more : Icons.unfold_less,
                      size: 17,
                    ),
                    label: Text(
                      allCollapsed
                          ? strings.expandAllLeagues
                          : strings.collapseAllLeagues,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (controller.loading && matches.isEmpty)
            const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            )
          else if (controller.error != null && matches.isEmpty)
            SliverFillRemaining(
              child: ErrorState(
                message: controller.error!,
                onRetry: controller.load,
              ),
            )
          else if (matches.isEmpty)
            SliverFillRemaining(child: EmptyState(title: strings.noMatches))
          else
            ...grouped.expand(
              (group) => [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                    child: _LeagueHeader(
                      group: group,
                      collapsed: _collapsedLeagueKeys.contains(group.key),
                      onTap: () => _toggleLeague(group.key),
                    ),
                  ),
                ),
                if (!_collapsedLeagueKeys.contains(group.key))
                  SliverList.separated(
                    itemCount: group.matches.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final match = group.matches[index];
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: MatchCard(
                          match: match,
                          onOpen: () => showEventDetailSheet(
                            context,
                            eventId: match.id,
                            initialMatch: match,
                          ),
                          onAnalysis: () => _openAnalysis(match),
                          onScoreboard: () => _openScoreboard(match),
                          onLive: () => _openLive(match, animation: false),
                          onAnimation: () => _openLive(match, animation: true),
                        ),
                      );
                    },
                  ),
              ],
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 104)),
        ],
      ),
    );
  }
}

class _LeagueGroup {
  const _LeagueGroup({
    required this.key,
    required this.name,
    required this.logoUrl,
    required this.matches,
  });

  final String key;
  final String name;
  final String logoUrl;
  final List<SportMatch> matches;
}

List<_LeagueGroup> _groupMatches(
  List<SportMatch> matches,
  Map<int, String> leagueLogos,
) {
  final groups = <String, List<SportMatch>>{};
  final names = <String, String>{};
  final logos = <String, String>{};
  for (final match in matches) {
    final key = '${match.competitionId}:${match.competitionFullName}';
    final name = match.competitionFullName.isEmpty
        ? match.competitionName
        : match.competitionFullName;
    groups.putIfAbsent(key, () => []).add(match);
    names[key] = name;
    logos[key] = leagueLogos[match.competitionId] ?? '';
  }
  return groups.entries
      .map(
        (entry) => _LeagueGroup(
          key: entry.key,
          name: names[entry.key] ?? '',
          logoUrl: logos[entry.key] ?? '',
          matches: List.unmodifiable(entry.value),
        ),
      )
      .toList(growable: false);
}

class _LeagueHeader extends StatelessWidget {
  const _LeagueHeader({
    required this.group,
    required this.collapsed,
    required this.onTap,
  });

  final _LeagueGroup group;
  final bool collapsed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            LeagueBadge(logo: group.logoUrl, size: 20),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                group.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            Text(
              AppStrings.of(context).matchCount(group.matches.length),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(width: 5),
            Icon(
              collapsed ? Icons.expand_more : Icons.expand_less,
              size: 20,
              color: Theme.of(context).colorScheme.outline,
            ),
          ],
        ),
      ),
    );
  }
}

class MatchCard extends StatelessWidget {
  const MatchCard({
    super.key,
    required this.match,
    required this.onOpen,
    required this.onAnalysis,
    required this.onScoreboard,
    required this.onLive,
    required this.onAnimation,
  });

  final SportMatch match;
  final VoidCallback onOpen;
  final VoidCallback onAnalysis;
  final VoidCallback onScoreboard;
  final VoidCallback onLive;
  final VoidCallback onAnimation;

  @override
  Widget build(BuildContext context) {
    final score = match.score;
    final strings = AppStrings.of(context);
    return InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(16),
      child: SectionCard(
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: match.stage == 'live'
                        ? AppTheme.brand.withValues(alpha: 0.2)
                        : AppTheme.surfaceHigh,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    match.stage == 'live'
                        ? (score?.clock.isNotEmpty == true
                              ? score!.clock
                              : 'LIVE')
                        : formatTime(match.startTime),
                    style: TextStyle(
                      color: match.stage == 'live'
                          ? AppTheme.brand
                          : Theme.of(context).colorScheme.outline,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (match.gameMaintenance) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.warning.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: AppTheme.warning.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Text(
                      strings.gameMaintenance,
                      style: const TextStyle(
                        color: AppTheme.warning,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                TextButton.icon(
                  onPressed: onAnalysis,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: AppTheme.positive,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  icon: const Icon(Icons.analytics_outlined, size: 16),
                  label: Text(
                    strings.matchAnalysis,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      _TeamLine(team: match.homeTeam),
                      const SizedBox(height: 8),
                      _TeamLine(team: match.awayTeam),
                    ],
                  ),
                ),
                if (score != null)
                  Column(
                    children: [
                      Text(
                        '${score.home}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.brand,
                        ),
                      ),
                      Text(
                        '${score.away}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.brand,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _MatchFunctionButton(
                    icon: Icons.live_tv_outlined,
                    label: AppStrings.of(context).liveVideo,
                    onTap: onLive,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MatchFunctionButton(
                    icon: Icons.smart_display_outlined,
                    label: AppStrings.of(context).animationLive,
                    onTap: onAnimation,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MatchFunctionButton(
                    icon: Icons.scoreboard_outlined,
                    label: AppStrings.of(context).scoreboard,
                    onTap: onScoreboard,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TeamLine extends StatelessWidget {
  const _TeamLine({required this.team});

  final TeamBrief team;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        TeamBadge(team: team, size: 30),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            team.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _MatchFunctionButton extends StatelessWidget {
  const _MatchFunctionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 7),
        decoration: BoxDecoration(
          color: AppTheme.surfaceHigh,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.border),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: AppTheme.positive),
            const SizedBox(width: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

String selectionKey(SportMatch match, Market market, OddsOption option) {
  return betSelectionKey(match.id, market, option);
}

BetSelection selectionFrom(SportMatch match, Market market, OddsOption option) {
  final score = match.score;
  final trackLiveScore =
      match.stage == 'live' && score != null && isHandicapMarket(market);
  return BetSelection(
    key: selectionKey(match, market, option),
    matchId: match.id,
    matchText: match.title,
    leagueName: match.competitionFullName.isEmpty
        ? match.competitionName
        : match.competitionFullName,
    marketText: market.title,
    optionCode: option.code,
    optionText: option.name,
    optionFullName: option.optionFullName,
    teamSide: option.teamSide,
    odds: option.odds,
    startTime: match.startTime,
    playCode: market.externalPlayCode.isNotEmpty
        ? market.externalPlayCode
        : market.playCode,
    playName: market.playName,
    marketName: market.playName,
    marketValue: market.lineText,
    homeName: match.homeTeam.name,
    awayName: match.awayTeam.name,
    playGroupId: market.playGroupId,
    marketId: market.marketId,
    optionId: option.optionId,
    liveScore: trackLiveScore ? '${score.home}:${score.away}' : '',
    liveHomeScore: trackLiveScore ? score.home : null,
    liveAwayScore: trackLiveScore ? score.away : null,
  );
}

class _AmountPill extends StatelessWidget {
  const _AmountPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: AppTheme.warning,
            ),
          ),
        ],
      ),
    );
  }
}

class _TabSelector extends StatelessWidget {
  const _TabSelector({
    required this.value,
    required this.tabs,
    required this.onChanged,
  });

  final String value;
  final Map<String, String> tabs;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 42,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: tabs.entries
            .map((entry) {
              final selected = value == entry.key;
              return Expanded(
                child: InkWell(
                  onTap: () => onChanged(entry.key),
                  borderRadius: BorderRadius.circular(9),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected ? AppTheme.brand : Colors.transparent,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      entry.value,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              );
            })
            .toList(growable: false),
      ),
    );
  }
}

class _PinnedHeaderDelegate extends SliverPersistentHeaderDelegate {
  _PinnedHeaderDelegate({required this.child});

  final Widget child;

  @override
  double get minExtent => 54;

  @override
  double get maxExtent => 54;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return child;
  }

  @override
  bool shouldRebuild(covariant _PinnedHeaderDelegate oldDelegate) {
    return oldDelegate.child != child;
  }
}
