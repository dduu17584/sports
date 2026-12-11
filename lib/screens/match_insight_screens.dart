import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../core/api_client.dart';
import '../core/app_localizations.dart';
import '../core/app_theme.dart';
import '../models/app_models.dart';
import '../state/app_providers.dart';
import '../widgets/common_widgets.dart';

class ScoreboardScreen extends ConsumerStatefulWidget {
  const ScoreboardScreen({
    super.key,
    required this.eventId,
    this.initialMatch,
    this.inSheet = false,
  });

  final int eventId;
  final SportMatch? initialMatch;
  final bool inSheet;

  @override
  ConsumerState<ScoreboardScreen> createState() => _ScoreboardScreenState();
}

class _ScoreboardScreenState extends ConsumerState<ScoreboardScreen> {
  SportMatch? _match;
  Timer? _timer;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _match = widget.initialMatch;
    _load();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) {
      _load(silent: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final match = await ref
          .read(memberRepositoryProvider)
          .getMatchDetail(widget.eventId);
      if (!mounted) return;
      setState(() {
        if (match != null) _match = match;
        _error = null;
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final match = _match;
    final body = match == null
        ? _loading
              ? const Center(child: CircularProgressIndicator())
              : ErrorState(message: _error ?? '赛事不存在', onRetry: _load)
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(16, widget.inSheet ? 0 : 8, 16, 28),
              children: [
                _ScoreHeader(match: match),
                const SizedBox(height: 14),
                if (match.score == null)
                  const SectionCard(
                    child: Text(
                      '比赛尚未开始，暂无实时比分和统计。',
                      textAlign: TextAlign.center,
                    ),
                  )
                else
                  _ScoreAnalyticsCard(score: match.score!),
              ],
            ),
          );
    if (widget.inSheet) {
      return Material(
        color: AppTheme.background,
        child: Column(
          children: [
            _SheetHeader(
              title: '比分板',
              onRefresh: _load,
              onClose: () => Navigator.of(context).pop(),
            ),
            Expanded(child: body),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('比分板'),
        actions: [
          IconButton(
            tooltip: '刷新',
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: body,
    );
  }
}

class MatchAnalysisScreen extends ConsumerStatefulWidget {
  const MatchAnalysisScreen({
    super.key,
    required this.eventId,
    this.initialMatch,
    this.inSheet = false,
  });

  final int eventId;
  final SportMatch? initialMatch;
  final bool inSheet;

  @override
  ConsumerState<MatchAnalysisScreen> createState() =>
      _MatchAnalysisScreenState();
}

class _MatchAnalysisScreenState extends ConsumerState<MatchAnalysisScreen> {
  SportMatch? _match;
  List<MemberEventIncident> _incidents = const [];
  Timer? _timer;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _match = widget.initialMatch;
    _load();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      _load(silent: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final repository = ref.read(memberRepositoryProvider);
      final results = await Future.wait([
        repository.getMatchDetail(widget.eventId),
        repository.getEventIncidents(widget.eventId),
      ]);
      if (!mounted) return;
      final match = results[0] as SportMatch?;
      final incidents = results[1] as List<MemberEventIncident>;
      setState(() {
        if (match != null) _match = match;
        _incidents =
            incidents
                .where((item) => item.eventCode != 'match_status')
                .toList(growable: false)
              ..sort((a, b) => b.sort.compareTo(a.sort));
        _error = null;
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final match = _match;
    final body = match == null
        ? _loading
              ? const Center(child: CircularProgressIndicator())
              : ErrorState(message: _error ?? '赛事不存在', onRetry: _load)
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(16, widget.inSheet ? 0 : 8, 16, 28),
              children: [
                _ScoreHeader(match: match),
                const SizedBox(height: 14),
                _AnalysisOverview(match: match),
                const SizedBox(height: 16),
                MatchAnalysisEventsPanel(
                  incidents: _incidents,
                  hasNonZeroScore:
                      match.score != null &&
                      (match.score!.home != 0 || match.score!.away != 0),
                  phaseLabel: match.score?.phase.isNotEmpty == true
                      ? match.score!.phase
                      : match.score?.progress ?? '',
                ),
              ],
            ),
          );
    if (widget.inSheet) {
      return Material(
        color: AppTheme.background,
        child: Column(
          children: [
            _SheetHeader(
              title: '赛事分析',
              onRefresh: _load,
              onClose: () => Navigator.of(context).pop(),
            ),
            Expanded(child: body),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('赛事分析'),
        actions: [
          IconButton(
            tooltip: '刷新',
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: body,
    );
  }
}

class _SheetHeader extends StatelessWidget {
  const _SheetHeader({
    required this.title,
    required this.onRefresh,
    required this.onClose,
  });

  final String title;
  final VoidCallback onRefresh;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 8, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          IconButton(
            tooltip: '刷新',
            onPressed: onRefresh,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: '关闭',
            onPressed: onClose,
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }
}

class _ScoreHeader extends StatelessWidget {
  const _ScoreHeader({required this.match});

  final SportMatch match;

  @override
  Widget build(BuildContext context) {
    final score = match.score;
    return Container(
      padding: const EdgeInsets.all(18),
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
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
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _HeaderTeam(team: match.homeTeam)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Column(
                  children: [
                    Text(
                      score == null ? 'VS' : '${score.home} : ${score.away}',
                      style: TextStyle(
                        color: score == null ? null : AppTheme.brand,
                        fontSize: score == null ? 18 : 30,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _clockText(score),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Expanded(child: _HeaderTeam(team: match.awayTeam, right: true)),
            ],
          ),
        ],
      ),
    );
  }

  String _clockText(ScoreInfo? score) {
    if (score == null) return '未开赛';
    final phase = score.phase.isEmpty ? score.progress : score.phase;
    final clock = score.clock.isEmpty ? score.progress : score.clock;
    if (phase.isEmpty) return clock;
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
        TeamBadge(team: team, size: 44),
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

const _homeBlue = Color(0xFF4F91FF);
const _awayOrange = Color(0xFFFFA62B);

class _ScoreAnalyticsCard extends StatelessWidget {
  const _ScoreAnalyticsCard({required this.score});

  final ScoreInfo score;

  @override
  Widget build(BuildContext context) {
    final possession = score.possession;
    final rings = [
      _RingData(
        label: '进攻',
        home: _statValue('S104', home: true),
        away: _statValue('S104', home: false),
      ),
      _RingData(
        label: '危险进攻',
        home: _statValue('S8', home: true),
        away: _statValue('S8', home: false),
      ),
      _RingData(
        label: '控球率',
        home: possession?.home ?? _statValue('S105', home: true),
        away: possession?.away ?? _statValue('S105', home: false),
        suffix: '%',
      ),
    ];
    return SectionCard(
      child: Column(
        children: [
          Row(
            children: [
              for (var index = 0; index < rings.length; index++) ...[
                if (index > 0) const SizedBox(width: 8),
                Expanded(child: _RingMetric(data: rings[index])),
              ],
            ],
          ),
          const SizedBox(height: 18),
          Divider(height: 1, color: AppTheme.border),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _SideCards(
                  home: true,
                  corner: _statValue('S5', home: true),
                  red: _statValue('S11', home: true),
                  yellow: _statValue('S12', home: true),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _ShotBar(
                      label: '射正',
                      home: _statValue('S18', home: true),
                      away: _statValue('S18', home: false),
                    ),
                    const SizedBox(height: 16),
                    _ShotBar(
                      label: '射偏',
                      home: _statValue('S17', home: true),
                      away: _statValue('S17', home: false),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SideCards(
                  home: false,
                  corner: _statValue('S5', home: false),
                  red: _statValue('S11', home: false),
                  yellow: _statValue('S12', home: false),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  int _statValue(String code, {required bool home}) {
    for (final stat in score.stats) {
      if (stat.code == code) return home ? stat.home : stat.away;
    }
    return 0;
  }
}

class _RingData {
  const _RingData({
    required this.label,
    required this.home,
    required this.away,
    this.suffix = '',
  });

  final String label;
  final int home;
  final int away;
  final String suffix;
}

class _RingMetric extends StatelessWidget {
  const _RingMetric({required this.data});

  final _RingData data;

  @override
  Widget build(BuildContext context) {
    final total = data.home + data.away;
    final ratio = total > 0 ? data.home / total : 0.5;
    final percent = (ratio * 100).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          data.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${data.home}${data.suffix}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            SizedBox(
              width: 54,
              height: 54,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 54,
                    height: 54,
                    child: CircularProgressIndicator(
                      value: ratio,
                      strokeWidth: 7,
                      color: _homeBlue,
                      backgroundColor: _awayOrange,
                    ),
                  ),
                  Text(
                    '$percent%',
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${data.away}${data.suffix}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SideCards extends StatelessWidget {
  const _SideCards({
    required this.home,
    required this.corner,
    required this.red,
    required this.yellow,
  });

  final bool home;
  final int corner;
  final int red;
  final int yellow;

  @override
  Widget build(BuildContext context) {
    final items = [
      (Icons.flag_outlined, corner, _homeBlue),
      (Icons.crop_portrait, red, AppTheme.brand),
      (Icons.crop_portrait, yellow, AppTheme.warning),
    ];
    if (!home) {
      items.setAll(0, items.reversed.toList(growable: false));
    }
    return Row(
      mainAxisAlignment: home ? MainAxisAlignment.start : MainAxisAlignment.end,
      children: items
          .map(
            (item) => Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Column(
                children: [
                  Icon(item.$1, size: 17, color: item.$3),
                  const SizedBox(height: 3),
                  Text(
                    '${item.$2}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(growable: false),
    );
  }
}

class _ShotBar extends StatelessWidget {
  const _ShotBar({required this.label, required this.home, required this.away});

  final String label;
  final int home;
  final int away;

  @override
  Widget build(BuildContext context) {
    final total = home + away;
    final homeRatio = total > 0 ? home / total : 0.0;
    final awayRatio = total > 0 ? away / total : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 5),
        Row(
          children: [
            SizedBox(
              width: 20,
              child: Text(
                '$home',
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 5),
            Expanded(
              child: SizedBox(
                height: 7,
                child: Row(
                  children: [
                    Expanded(
                      child: _ShotTrack(
                        ratio: homeRatio,
                        color: _homeBlue,
                        alignLeft: false,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _ShotTrack(
                        ratio: awayRatio,
                        color: _awayOrange,
                        alignLeft: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 5),
            SizedBox(
              width: 20,
              child: Text(
                '$away',
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ShotTrack extends StatelessWidget {
  const _ShotTrack({
    required this.ratio,
    required this.color,
    required this.alignLeft,
  });

  final double ratio;
  final Color color;
  final bool alignLeft;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: AppTheme.surfaceHigh),
          Align(
            alignment: alignLeft ? Alignment.centerLeft : Alignment.centerRight,
            child: FractionallySizedBox(
              widthFactor: ratio.clamp(0.0, 1.0),
              heightFactor: 1,
              child: ColoredBox(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class _AnalysisOverview extends StatelessWidget {
  const _AnalysisOverview({required this.match});

  final SportMatch match;

  @override
  Widget build(BuildContext context) {
    final score = match.score;
    if (score == null) {
      return const SectionCard(
        child: Text('比赛尚未开始，暂无分析数据。', textAlign: TextAlign.center),
      );
    }
    return _ScoreAnalyticsCard(score: score);
  }
}

enum MatchEventTab {
  allEvents,
  allReplays,
  cornerReplays,
  cardReplays,
  goalReplays,
}

const _cornerEventCodes = {'corner'};
const _cardEventCodes = {
  'yellow_card',
  'red_card',
  'yellow_red_card',
  'second_yellow',
};
const _goalEventCodes = {'goal', 'own_goal', 'penalty_goal', 'penalty_scored'};

List<MatchEventTab> matchEventTabs({required bool hasNonZeroScore}) {
  return [
    MatchEventTab.allEvents,
    MatchEventTab.allReplays,
    MatchEventTab.cornerReplays,
    MatchEventTab.cardReplays,
    if (hasNonZeroScore) MatchEventTab.goalReplays,
  ];
}

List<MemberEventIncident> matchEventsForTab(
  List<MemberEventIncident> incidents,
  MatchEventTab tab,
) {
  if (tab == MatchEventTab.allEvents) return incidents;
  final replays = incidents
      .where((item) => item.videoUrl.trim().isNotEmpty)
      .toList(growable: false);
  return switch (tab) {
    MatchEventTab.allEvents => incidents,
    MatchEventTab.allReplays => replays,
    MatchEventTab.cornerReplays =>
      replays
          .where((item) => _cornerEventCodes.contains(item.eventCode))
          .toList(growable: false),
    MatchEventTab.cardReplays =>
      replays
          .where((item) => _cardEventCodes.contains(item.eventCode))
          .toList(growable: false),
    MatchEventTab.goalReplays =>
      replays
          .where((item) => _goalEventCodes.contains(item.eventCode))
          .toList(growable: false),
  };
}

class MatchAnalysisEventsPanel extends StatefulWidget {
  const MatchAnalysisEventsPanel({
    super.key,
    required this.incidents,
    required this.hasNonZeroScore,
    this.phaseLabel = '',
  });

  final List<MemberEventIncident> incidents;
  final bool hasNonZeroScore;
  final String phaseLabel;

  @override
  State<MatchAnalysisEventsPanel> createState() =>
      _MatchAnalysisEventsPanelState();
}

class _MatchAnalysisEventsPanelState extends State<MatchAnalysisEventsPanel> {
  MatchEventTab _tab = MatchEventTab.allEvents;

  @override
  void didUpdateWidget(covariant MatchAnalysisEventsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final tabs = matchEventTabs(hasNonZeroScore: widget.hasNonZeroScore);
    if (!tabs.contains(_tab)) _tab = MatchEventTab.allEvents;
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final tabs = matchEventTabs(hasNonZeroScore: widget.hasNonZeroScore);
    final selectedIncidents = matchEventsForTab(widget.incidents, _tab);
    return SectionCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 48,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: tabs
                    .map(
                      (tab) => Expanded(
                        child: _EventTabButton(
                          label: _tabLabel(strings, tab),
                          selected: _tab == tab,
                          onTap: () => setState(() => _tab = tab),
                        ),
                      ),
                    )
                    .toList(growable: false),
              ),
            ),
          ),
          Divider(height: 1, color: AppTheme.border),
          if (selectedIncidents.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                _tab == MatchEventTab.allEvents
                    ? strings.noMatchEvents
                    : strings.noReplays,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            )
          else if (_tab == MatchEventTab.allEvents)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
              child: Column(
                children: [
                  for (final incident in selectedIncidents)
                    _EventTimelineRow(incident: incident),
                ],
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                children: [
                  if (widget.phaseLabel.isNotEmpty) ...[
                    _ReplayPhaseLabel(label: widget.phaseLabel),
                    const SizedBox(height: 4),
                  ],
                  for (var index = 0; index < selectedIncidents.length; index++)
                    _ReplayTimelineRow(
                      incident: selectedIncidents[index],
                      first: index == 0,
                      last: index == selectedIncidents.length - 1,
                      onPlay: () =>
                          _showReplay(context, selectedIncidents[index]),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _tabLabel(AppStrings strings, MatchEventTab tab) {
    return switch (tab) {
      MatchEventTab.allEvents => strings.allEvents,
      MatchEventTab.allReplays => strings.allReplays,
      MatchEventTab.cornerReplays => strings.cornerReplays,
      MatchEventTab.cardReplays => strings.cardReplays,
      MatchEventTab.goalReplays => strings.goalReplays,
    };
  }

  void _showReplay(BuildContext context, MemberEventIncident incident) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black54,
      builder: (context) => _ReplayPlayerDialog(incident: incident),
    );
  }
}

class _EventTabButton extends StatelessWidget {
  const _EventTabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 2),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? _homeBlue : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              color: selected ? _homeBlue : const Color(0xFF6F7680),
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _EventTimelineRow extends StatelessWidget {
  const _EventTimelineRow({required this.incident});

  final MemberEventIncident incident;

  @override
  Widget build(BuildContext context) {
    final home = incident.teamType == 1;
    final away = incident.teamType == 2;
    return SizedBox(
      height: 42,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            top: 0,
            bottom: 0,
            left: 0,
            right: 0,
            child: Center(
              child: Container(width: 1, color: const Color(0xFFE2E5E9)),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: home
                    ? _EventPill(incident: incident, home: true)
                    : const SizedBox.shrink(),
              ),
              SizedBox(
                width: 48,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    color: AppTheme.surface,
                    child: Text(
                      incident.minuteText,
                      style: const TextStyle(
                        color: Color(0xFF7A8088),
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: away
                    ? _EventPill(incident: incident, home: false)
                    : incident.teamType == null
                    ? Text(
                        incident.eventName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _homeBlue,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EventPill extends StatelessWidget {
  const _EventPill({required this.incident, required this.home});

  final MemberEventIncident incident;
  final bool home;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      alignment: home ? Alignment.centerRight : Alignment.centerLeft,
      decoration: BoxDecoration(
        color: home ? const Color(0xFFDDEBFF) : const Color(0xFFFFF0BE),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        incident.eventName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: home ? TextAlign.right : TextAlign.left,
        style: TextStyle(
          color: _homeBlue,
          fontSize: 13,
          fontWeight: incident.flag == 1 ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
    );
  }
}

class _ReplayPhaseLabel extends StatelessWidget {
  const _ReplayPhaseLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF9EC3F4)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: _homeBlue,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ReplayTimelineRow extends StatelessWidget {
  const _ReplayTimelineRow({
    required this.incident,
    required this.first,
    required this.last,
    required this.onPlay,
  });

  final MemberEventIncident incident;
  final bool first;
  final bool last;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final home = incident.teamType == 1;
    final away = incident.teamType == 2;
    final card = _ReplayCard(incident: incident);
    final play = _ReplayPlayButton(onTap: onPlay);
    return SizedBox(
      height: 78,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: home
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Flexible(child: card),
                      const SizedBox(width: 9),
                      play,
                    ],
                  )
                : const SizedBox.shrink(),
          ),
          _ReplayAxisMarker(first: first, last: last),
          Expanded(
            child: away
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      play,
                      const SizedBox(width: 9),
                      Flexible(child: card),
                    ],
                  )
                : incident.teamType == null
                ? Align(
                    alignment: Alignment.center,
                    child: Text(
                      incident.eventName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _homeBlue,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _ReplayCard extends StatelessWidget {
  const _ReplayCard({required this.incident});

  final MemberEventIncident incident;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFFE9F2FF),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        '${incident.eventName} ${incident.minuteText}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: Color(0xFF2F74D0),
          fontSize: 12,
          fontWeight: FontWeight.w600,
          height: 1.25,
        ),
      ),
    );
  }
}

class _ReplayPlayButton extends StatelessWidget {
  const _ReplayPlayButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: _homeBlue,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: _homeBlue.withValues(alpha: 0.24),
            blurRadius: 8,
            spreadRadius: 2,
          ),
        ],
      ),
      child: IconButton(
        padding: EdgeInsets.zero,
        onPressed: onTap,
        icon: const Icon(
          Icons.play_arrow_rounded,
          color: Colors.white,
          size: 25,
        ),
      ),
    );
  }
}

class _ReplayAxisMarker extends StatelessWidget {
  const _ReplayAxisMarker({required this.first, required this.last});

  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 38,
      height: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            top: first ? 10 : 0,
            bottom: last ? 10 : 0,
            child: Container(width: 1, color: const Color(0xFFC9D3DF)),
          ),
          Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: AppTheme.surface,
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF3FAE73), width: 2),
            ),
            child: Center(
              child: Container(
                width: 5,
                height: 5,
                decoration: const BoxDecoration(
                  color: Color(0xFF3FAE73),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReplayPlayerDialog extends StatefulWidget {
  const _ReplayPlayerDialog({required this.incident});

  final MemberEventIncident incident;

  @override
  State<_ReplayPlayerDialog> createState() => _ReplayPlayerDialogState();
}

class _ReplayPlayerDialogState extends State<_ReplayPlayerDialog> {
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..loadHtmlString(_videoHtml(widget.incident.videoUrl));
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 40),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: 330,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${widget.incident.minuteText} '
                      '${widget.incident.eventName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ColoredBox(
                color: Colors.black,
                child: WebViewWidget(controller: _controller),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _videoHtml(String url) {
    final safeUrl = const HtmlEscape().convert(url);
    return '''
<!doctype html>
<html>
<head>
  <meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1">
  <style>
    html, body { margin: 0; height: 100%; background: #000; overflow: hidden; }
    video { width: 100%; height: 100%; object-fit: contain; }
  </style>
</head>
<body>
  <video src="$safeUrl" controls autoplay playsinline></video>
</body>
</html>
''';
  }
}
