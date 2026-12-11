import 'dart:convert';

double _double(dynamic value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  return double.tryParse('$value') ?? fallback;
}

int _int(dynamic value, [int fallback = 0]) {
  if (value is num) return value.toInt();
  return int.tryParse('$value') ?? fallback;
}

String _string(dynamic value) => value == null ? '' : '$value';

bool _bool(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  return '$value' == 'true';
}

class MemberPlayLimit {
  const MemberPlayLimit({
    required this.gameId,
    required this.playGroupId,
    required this.singleBetLimit,
    required this.singleRoundLimit,
    this.playGroupName = '',
  });

  final int gameId;
  final int playGroupId;
  final String playGroupName;
  final double singleBetLimit;
  final double singleRoundLimit;

  String get displayName =>
      playGroupName.isNotEmpty ? playGroupName : '玩法 #$playGroupId';

  factory MemberPlayLimit.fromJson(Map<String, dynamic> json) {
    return MemberPlayLimit(
      gameId: _int(json['gameId']),
      playGroupId: _int(json['playGroupId']),
      playGroupName: _string(json['playGroupName']).trim(),
      singleBetLimit: _double(json['singleBetLimit'], 1000),
      singleRoundLimit: _double(json['singleRoundLimit'], 3000),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'gameId': gameId,
      'playGroupId': playGroupId,
      'playGroupName': playGroupName,
      'singleBetLimit': singleBetLimit,
      'singleRoundLimit': singleRoundLimit,
    };
  }
}

class MemberUser {
  const MemberUser({
    required this.id,
    required this.account,
    required this.nickname,
    required this.balance,
    required this.currency,
    this.avatar = '',
    this.accountKind = '',
    this.creditLimit = 0,
    this.creditUsed = 0,
    this.registerTime = '',
    this.needChangePassword = false,
    this.playLimits = const [],
  });

  final int id;
  final String account;
  final String nickname;
  final String avatar;
  final double balance;
  final String currency;
  final String accountKind;
  final double creditLimit;
  final double creditUsed;
  final String registerTime;
  final bool needChangePassword;
  final List<MemberPlayLimit> playLimits;

  bool get isGuest => id <= 0;
  bool get isCredit => accountKind == 'credit';
  double get amountValue =>
      isCredit ? (creditLimit - creditUsed).clamp(0, double.infinity) : balance;
  String get amountLabel => isCredit ? '竞猜豆' : currency;

  MemberUser copyWith({
    double? balance,
    double? creditLimit,
    double? creditUsed,
    bool? needChangePassword,
  }) {
    return MemberUser(
      id: id,
      account: account,
      nickname: nickname,
      avatar: avatar,
      balance: balance ?? this.balance,
      currency: currency,
      accountKind: accountKind,
      creditLimit: creditLimit ?? this.creditLimit,
      creditUsed: creditUsed ?? this.creditUsed,
      registerTime: registerTime,
      needChangePassword: needChangePassword ?? this.needChangePassword,
      playLimits: playLimits,
    );
  }

  factory MemberUser.fromJson(Map<String, dynamic> json) {
    return MemberUser(
      id: _int(json['id']),
      account: _string(json['account']),
      nickname: _string(json['nickname']),
      avatar: _string(json['avatar']),
      balance: _double(json['balance']),
      currency: _string(json['currency']).isEmpty
          ? 'CNY'
          : _string(json['currency']),
      accountKind: _string(json['accountKind']),
      creditLimit: _double(json['creditLimit']),
      creditUsed: _double(json['creditUsed']),
      registerTime: _string(json['registerTime']),
      needChangePassword: _bool(json['needChangePassword']),
      playLimits: (json['playLimits'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(MemberPlayLimit.fromJson)
          .toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'account': account,
      'nickname': nickname,
      'avatar': avatar,
      'balance': balance,
      'currency': currency,
      'accountKind': accountKind,
      'creditLimit': creditLimit,
      'creditUsed': creditUsed,
      'registerTime': registerTime,
      'needChangePassword': needChangePassword,
      'playLimits': playLimits
          .map((playLimit) => playLimit.toJson())
          .toList(growable: false),
    };
  }
}

class LoginResult {
  const LoginResult({required this.token, required this.user});

  final String token;
  final MemberUser user;

  factory LoginResult.fromJson(Map<String, dynamic> json) {
    return LoginResult(
      token: _string(json['token']),
      user: MemberUser.fromJson(
        (json['user'] as Map<String, dynamic>?) ?? const {},
      ),
    );
  }
}

class LeagueNav {
  const LeagueNav({
    required this.key,
    required this.name,
    required this.type,
    this.leagueIds = const [],
    this.count = 0,
  });

  final String key;
  final String name;
  final String type;
  final List<int> leagueIds;
  final int count;

  factory LeagueNav.fromJson(Map<String, dynamic> json) {
    return LeagueNav(
      key: _string(json['key']),
      name: _string(json['navName']),
      type: _string(json['navType']),
      leagueIds: (json['leagueIds'] as List<dynamic>? ?? const [])
          .map((value) => _int(value))
          .toList(growable: false),
      count: _int(json['count']),
    );
  }
}

class SportSectionLeague {
  const SportSectionLeague({
    required this.id,
    required this.name,
    required this.eventIds,
    this.logoUrl = '',
  });

  final int id;
  final String name;
  final String logoUrl;
  final List<int> eventIds;

  factory SportSectionLeague.fromJson(Map<String, dynamic> json) {
    return SportSectionLeague(
      id: _int(json['id']),
      name: _string(json['name']),
      logoUrl: _string(json['logoUrl']),
      eventIds: (json['eventIds'] as List<dynamic>? ?? const [])
          .map((value) => _int(value))
          .where((value) => value > 0)
          .toList(growable: false),
    );
  }
}

class SportSections {
  const SportSections({required this.live, required this.pre});

  final List<SportSectionLeague> live;
  final List<SportSectionLeague> pre;

  List<SportSectionLeague> get all => [...live, ...pre];

  List<int> get eventIds {
    final seen = <int>{};
    return all
        .expand((league) => league.eventIds)
        .where(seen.add)
        .toList(growable: false);
  }

  factory SportSections.fromJson(Map<String, dynamic> json) {
    return SportSections(
      live: (json['live'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(SportSectionLeague.fromJson)
          .toList(growable: false),
      pre: (json['pre'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(SportSectionLeague.fromJson)
          .toList(growable: false),
    );
  }
}

class TeamBrief {
  const TeamBrief({
    required this.id,
    required this.name,
    this.nameRaw = '',
    this.logo = '',
  });

  final int id;
  final String name;
  final String nameRaw;
  final String logo;

  factory TeamBrief.fromJson(Map<String, dynamic> json) {
    return TeamBrief(
      id: _int(json['id']),
      name: _string(json['name']),
      nameRaw: _string(json['nameRaw']),
      logo: _string(json['logo']),
    );
  }
}

class ScoreInfo {
  const ScoreInfo({
    required this.home,
    required this.away,
    required this.progress,
    this.phase = '',
    this.clock = '',
    this.addedMinute,
    this.mmp,
    this.mst,
    this.rate = 1,
    this.virtual = false,
    this.stats = const [],
    this.possession,
  });

  final int home;
  final int away;
  final String progress;
  final String phase;
  final String clock;
  final int? addedMinute;
  final int? mmp;
  final int? mst;
  final double rate;
  final bool virtual;
  final List<ScoreStat> stats;
  final ScorePossession? possession;

  factory ScoreInfo.fromJson(Map<String, dynamic> json) {
    return ScoreInfo(
      home: _int(json['home']),
      away: _int(json['away']),
      progress: _string(json['progress']),
      phase: _string(json['phase']),
      clock: _string(json['clock']),
      addedMinute: json['addedMinute'] == null
          ? null
          : _int(json['addedMinute']),
      mmp: json['mmp'] == null ? null : _int(json['mmp']),
      mst: json['mst'] == null ? null : _int(json['mst']),
      rate: _double(json['rate'], 1),
      virtual: _bool(json['virtual']),
      stats: (json['stats'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(ScoreStat.fromJson)
          .toList(growable: false),
      possession: json['possession'] is Map<String, dynamic>
          ? ScorePossession.fromJson(json['possession'] as Map<String, dynamic>)
          : null,
    );
  }
}

class ScoreStat {
  const ScoreStat({
    required this.code,
    required this.name,
    required this.home,
    required this.away,
  });

  final String code;
  final String name;
  final int home;
  final int away;

  factory ScoreStat.fromJson(Map<String, dynamic> json) {
    return ScoreStat(
      code: _string(json['code']),
      name: _string(json['name']),
      home: _int(json['home']),
      away: _int(json['away']),
    );
  }
}

class ScorePossession {
  const ScorePossession({required this.home, required this.away});

  final int home;
  final int away;

  factory ScorePossession.fromJson(Map<String, dynamic> json) {
    return ScorePossession(home: _int(json['home']), away: _int(json['away']));
  }
}

class OddsOption {
  const OddsOption({
    required this.key,
    required this.code,
    required this.name,
    required this.odds,
    required this.status,
    this.nameRaw = '',
    this.teamSide = '',
    this.optionFullName = '',
    this.optionId = 0,
  });

  final String key;
  final String code;
  final String name;
  final String nameRaw;
  final double odds;
  final int status;
  final String teamSide;
  final String optionFullName;
  final int optionId;

  String get displayName => optionFullName.isNotEmpty
      ? optionFullName
      : (name.isNotEmpty ? name : key);

  factory OddsOption.fromJson(Map<String, dynamic> json) {
    return OddsOption(
      key: _string(json['key']),
      code: _string(json['code']),
      name: _string(json['name']),
      nameRaw: _string(json['nameRaw']),
      odds: _double(json['odds']),
      status: _int(json['status'], 1),
      teamSide: _string(json['teamSide']),
      optionFullName: _string(json['optionFullName']),
      optionId: _int(json['optionId']),
    );
  }
}

class Market {
  const Market({
    required this.key,
    required this.marketId,
    required this.playCode,
    required this.playName,
    required this.period,
    required this.options,
    this.playGroupId = 0,
    this.externalPlayCode = '',
    this.playNameRaw = '',
    this.lineText = '',
    this.isHmm = 0,
  });

  final String key;
  final int marketId;
  final int playGroupId;
  final String playCode;
  final String externalPlayCode;
  final String playName;
  final String playNameRaw;
  final String period;
  final String lineText;
  final int isHmm;
  final List<OddsOption> options;

  String get title => lineText.isEmpty ? playName : '$playName $lineText';

  factory Market.fromJson(Map<String, dynamic> json) {
    return Market(
      key: _string(json['key']),
      marketId: _int(json['marketId']),
      playGroupId: _int(json['playGroupId']),
      playCode: _string(json['playCode']),
      externalPlayCode: _string(json['externalPlayCode']),
      playName: _string(json['playName']),
      playNameRaw: _string(json['playNameRaw']),
      period: _string(json['period']),
      lineText: _string(json['lineText']),
      isHmm: _int(json['isHmm']),
      options: (json['options'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(OddsOption.fromJson)
          .toList(growable: false),
    );
  }
}

bool isHandicapMarket(Market market) {
  final playCode = market.playCode.trim().toLowerCase();
  final playName = '${market.playNameRaw} ${market.playName}'.trim();
  return playCode == 'handicap' ||
      RegExp(r'让球|让分|handicap', caseSensitive: false).hasMatch(playName);
}

String betSelectionKey(int matchId, Market market, OddsOption option) {
  return '$matchId:${market.marketId}:${option.code}:${market.lineText}';
}

String oddsOptionDisplayName(
  SportMatch match,
  Market market,
  OddsOption option,
) {
  final label = option.displayName;
  if (!isHandicapMarket(market)) return label;
  final side = option.teamSide == 'T1' || option.teamSide == 'T2'
      ? option.teamSide
      : option.code.toUpperCase() == 'HOME'
      ? 'T1'
      : option.code.toUpperCase() == 'AWAY'
      ? 'T2'
      : '';
  final teamName = side == 'T1'
      ? match.homeTeam.name
      : side == 'T2'
      ? match.awayTeam.name
      : '';
  if (teamName.isEmpty || label.contains(teamName)) return label;
  return '$teamName $label'.trim();
}

class SportMatch {
  const SportMatch({
    required this.id,
    required this.competitionId,
    required this.competitionName,
    required this.competitionFullName,
    required this.homeTeam,
    required this.awayTeam,
    required this.startTime,
    required this.startAt,
    required this.stage,
    required this.salable,
    required this.markets,
    this.gameMaintenance = false,
    this.score,
    this.animationUrl = '',
    this.referUrl = '',
    this.liveVideoUrl = '',
  });

  final int id;
  final int competitionId;
  final String competitionName;
  final String competitionFullName;
  final TeamBrief homeTeam;
  final TeamBrief awayTeam;
  final String startTime;
  final int startAt;
  final String stage;
  final bool salable;
  final bool gameMaintenance;
  final ScoreInfo? score;
  final List<Market> markets;
  final String animationUrl;
  final String referUrl;
  final String liveVideoUrl;

  String get title => '${homeTeam.name} vs ${awayTeam.name}';

  factory SportMatch.fromJson(Map<String, dynamic> json) {
    final scoreJson = json['score'];
    return SportMatch(
      id: _int(json['id']),
      competitionId: _int(json['competitionId']),
      competitionName: _string(json['competitionName']),
      competitionFullName: _string(json['competitionFullName']),
      homeTeam: TeamBrief.fromJson(
        (json['homeTeam'] as Map<String, dynamic>?) ?? const {},
      ),
      awayTeam: TeamBrief.fromJson(
        (json['awayTeam'] as Map<String, dynamic>?) ?? const {},
      ),
      startTime: _string(json['startTime']),
      startAt: _int(json['startAt']),
      stage: _string(json['stage']),
      salable: _bool(json['salable']),
      gameMaintenance: _bool(json['gameMaintenance']),
      score: scoreJson is Map<String, dynamic>
          ? ScoreInfo.fromJson(scoreJson)
          : null,
      animationUrl: _string(json['animationUrl']),
      referUrl: _string(json['referUrl']),
      liveVideoUrl: _string(json['liveVideoUrl']),
      markets: (json['markets'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(Market.fromJson)
          .toList(growable: false),
    );
  }
}

class MemberEventIncident {
  const MemberEventIncident({
    required this.id,
    required this.incidentType,
    required this.eventCode,
    required this.eventName,
    required this.teamName,
    required this.flag,
    required this.occurredAt,
    required this.sort,
    this.imgUrl = '',
    this.videoUrl = '',
    this.periodId,
    this.minute,
    this.addedMinute,
    this.elapsedSeconds,
    this.teamType,
  });

  final int id;
  final int incidentType;
  final String eventCode;
  final String eventName;
  final int? periodId;
  final int? minute;
  final int? addedMinute;
  final int? elapsedSeconds;
  final int? teamType;
  final String teamName;
  final String imgUrl;
  final String videoUrl;
  final int flag;
  final String occurredAt;
  final int sort;

  String get minuteText {
    final base = minute ?? 0;
    final added = addedMinute ?? 0;
    return added > 0 ? "$base+$added'" : "$base'";
  }

  factory MemberEventIncident.fromJson(Map<String, dynamic> json) {
    return MemberEventIncident(
      id: _int(json['id']),
      incidentType: _int(json['incidentType']),
      eventCode: _string(json['eventCode']),
      eventName: _string(json['eventName']),
      periodId: json['periodId'] == null ? null : _int(json['periodId']),
      minute: json['minute'] == null ? null : _int(json['minute']),
      addedMinute: json['addedMinute'] == null
          ? null
          : _int(json['addedMinute']),
      elapsedSeconds: json['elapsedSeconds'] == null
          ? null
          : _int(json['elapsedSeconds']),
      teamType: json['teamType'] == null ? null : _int(json['teamType']),
      teamName: _string(json['teamName']),
      imgUrl: _string(json['imgUrl']),
      videoUrl: _string(json['videoUrl']),
      flag: _int(json['flag']),
      occurredAt: _string(json['occurredAt']),
      sort: _int(json['sort']),
    );
  }
}

class EventCategory {
  const EventCategory({
    required this.categoryId,
    required this.name,
    required this.playCodes,
  });

  final String categoryId;
  final String name;
  final List<String> playCodes;

  factory EventCategory.fromJson(Map<String, dynamic> json) {
    return EventCategory(
      categoryId: _string(json['categoryId']),
      name: _string(json['categoryName']),
      playCodes: (json['playCodes'] as List<dynamic>? ?? const [])
          .map((value) => _string(value))
          .toList(growable: false),
    );
  }
}

class EventMarket {
  const EventMarket({
    required this.marketId,
    required this.playCode,
    required this.playName,
    required this.playType,
    required this.period,
    required this.lineText,
    required this.options,
    required this.playGroupId,
  });

  final int marketId;
  final int playGroupId;
  final String playCode;
  final String playName;
  final String playType;
  final String period;
  final String lineText;
  final List<OddsOption> options;

  Market toMarket() {
    return Market(
      key: '$marketId',
      marketId: marketId,
      playGroupId: playGroupId,
      playCode: playCode,
      externalPlayCode: playCode,
      playName: playName,
      period: period,
      lineText: lineText,
      options: options,
    );
  }

  factory EventMarket.fromJson(Map<String, dynamic> json) {
    return EventMarket(
      marketId: _int(json['marketId']),
      playGroupId: _int(json['playGroupId']),
      playCode: _string(json['playCode']),
      playName: _string(json['playName']),
      playType: _string(json['playType']),
      period: _string(json['period']),
      lineText: _string(json['lineText']),
      options: (json['options'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(OddsOption.fromJson)
          .toList(growable: false),
    );
  }
}

class BetSelection {
  const BetSelection({
    required this.key,
    required this.matchId,
    required this.matchText,
    required this.leagueName,
    required this.marketText,
    required this.optionCode,
    required this.optionText,
    required this.odds,
    required this.startTime,
    required this.playCode,
    required this.playName,
    required this.marketName,
    required this.marketValue,
    required this.homeName,
    required this.awayName,
    this.playGroupId = 0,
    this.marketId = 0,
    this.optionId = 0,
    this.teamSide = '',
    this.optionFullName = '',
    this.liveScore = '',
    this.liveHomeScore,
    this.liveAwayScore,
  });

  final String key;
  final int matchId;
  final String matchText;
  final String leagueName;
  final String marketText;
  final String optionCode;
  final String optionText;
  final String optionFullName;
  final String teamSide;
  final double odds;
  final String startTime;
  final String playCode;
  final String playName;
  final String marketName;
  final String marketValue;
  final String homeName;
  final String awayName;
  final int playGroupId;
  final int marketId;
  final int optionId;

  /// 滚球让球选中时的比分展示快照；下单时后端仍会读取事务内的权威比分。
  final String liveScore;
  final int? liveHomeScore;
  final int? liveAwayScore;

  String get displayOption {
    final label = optionFullName.isNotEmpty ? optionFullName : optionText;
    final side = teamSide == 'T1' || teamSide == 'T2'
        ? teamSide
        : optionCode.toUpperCase() == 'HOME'
        ? 'T1'
        : optionCode.toUpperCase() == 'AWAY'
        ? 'T2'
        : '';
    final teamName = isOverUnder
        ? ''
        : side == 'T1'
        ? homeName
        : side == 'T2'
        ? awayName
        : '';
    if (teamName.isEmpty || label.contains(teamName)) return label;
    return '$teamName $label'.trim();
  }

  bool get isHandicap {
    final code = playCode.trim().toLowerCase();
    final name = '$playName $marketName'.trim();
    return code == 'handicap' ||
        RegExp(r'让球|让分|handicap', caseSensitive: false).hasMatch(name);
  }

  bool get isOverUnder {
    final code = playCode.trim().toLowerCase();
    final name = '$playName $marketName'.toLowerCase();
    return code == 'ou' ||
        code == '2' ||
        code == '18' ||
        name.contains('大小') ||
        name.contains('over/under') ||
        name.contains('over under');
  }

  BetSelection copyWithMarketSnapshot({
    double? odds,
    int? liveHomeScore,
    int? liveAwayScore,
  }) {
    return BetSelection(
      key: key,
      matchId: matchId,
      matchText: matchText,
      leagueName: leagueName,
      marketText: marketText,
      optionCode: optionCode,
      optionText: optionText,
      optionFullName: optionFullName,
      teamSide: teamSide,
      odds: odds ?? this.odds,
      startTime: startTime,
      playCode: playCode,
      playName: playName,
      marketName: marketName,
      marketValue: marketValue,
      homeName: homeName,
      awayName: awayName,
      playGroupId: playGroupId,
      marketId: marketId,
      optionId: optionId,
      liveScore: liveHomeScore == null || liveAwayScore == null
          ? liveScore
          : '$liveHomeScore:$liveAwayScore',
      liveHomeScore: liveHomeScore ?? this.liveHomeScore,
      liveAwayScore: liveAwayScore ?? this.liveAwayScore,
    );
  }

  Map<String, dynamic> toRequestItem(double stake) {
    return {
      'eventId': matchId,
      'playCode': playCode,
      'playName': playName,
      'marketName': marketName,
      'marketValue': marketValue,
      'optionCode': optionCode,
      'optionName': optionText,
      'optionValue': optionFullName,
      'odds': odds,
      'stake': stake,
      'matchText': matchText,
      'leagueName': leagueName,
      'homeName': homeName,
      'awayName': awayName,
      'teamSide': teamSide,
      'startTime': startTime,
      if (marketId > 0) 'marketId': marketId,
      if (optionId > 0) 'optionId': optionId,
    };
  }

  Map<String, dynamic> toJson() {
    return {
      'key': key,
      'matchId': matchId,
      'matchText': matchText,
      'leagueName': leagueName,
      'marketText': marketText,
      'optionCode': optionCode,
      'optionText': optionText,
      'optionFullName': optionFullName,
      'teamSide': teamSide,
      'odds': odds,
      'startTime': startTime,
      'playCode': playCode,
      'playName': playName,
      'marketName': marketName,
      'marketValue': marketValue,
      'homeName': homeName,
      'awayName': awayName,
      'playGroupId': playGroupId,
      'marketId': marketId,
      'optionId': optionId,
      'liveScore': liveScore,
      'liveHomeScore': liveHomeScore,
      'liveAwayScore': liveAwayScore,
    };
  }

  factory BetSelection.fromJson(Map<String, dynamic> json) {
    return BetSelection(
      key: _string(json['key']),
      matchId: _int(json['matchId']),
      matchText: _string(json['matchText']),
      leagueName: _string(json['leagueName']),
      marketText: _string(json['marketText']),
      optionCode: _string(json['optionCode']),
      optionText: _string(json['optionText']),
      optionFullName: _string(json['optionFullName']),
      teamSide: _string(json['teamSide']),
      odds: _double(json['odds']),
      startTime: _string(json['startTime']),
      playCode: _string(json['playCode']),
      playName: _string(json['playName']),
      marketName: _string(json['marketName']),
      marketValue: _string(json['marketValue']),
      homeName: _string(json['homeName']),
      awayName: _string(json['awayName']),
      playGroupId: _int(json['playGroupId']),
      marketId: _int(json['marketId']),
      optionId: _int(json['optionId']),
      liveScore: _string(json['liveScore']),
      liveHomeScore: json['liveHomeScore'] == null
          ? null
          : _int(json['liveHomeScore']),
      liveAwayScore: json['liveAwayScore'] == null
          ? null
          : _int(json['liveAwayScore']),
    );
  }
}

class BetItem {
  const BetItem({
    required this.id,
    required this.eventId,
    required this.playCode,
    required this.playName,
    required this.marketName,
    required this.marketValue,
    required this.optionCode,
    required this.optionName,
    required this.optionValue,
    required this.odds,
    required this.betAmount,
    required this.winAmount,
    required this.settlementStatus,
    required this.settlementResult,
    this.teamSideName = '',
    this.score = '',
    this.liveScore = '',
    this.matchText = '',
    this.leagueName = '',
  });

  final int id;
  final int eventId;
  final String playCode;
  final String playName;
  final String marketName;
  final String marketValue;
  final String optionCode;
  final String optionName;
  final String optionValue;
  final String teamSideName;
  final String score;
  final String liveScore;
  final double odds;
  final double betAmount;
  final double winAmount;
  final int settlementStatus;
  final String settlementResult;
  final String matchText;
  final String leagueName;

  bool get isHandicap {
    final code = playCode.trim().toLowerCase();
    final name = '$playName $marketName'.toLowerCase();
    return code == 'handicap' ||
        code == '4' ||
        code == '19' ||
        RegExp(r'让球|让分|handicap').hasMatch(name);
  }

  bool get shouldShowLiveScore => isHandicap && liveScore.isNotEmpty;

  bool get isOverUnder {
    final code = playCode.trim().toLowerCase();
    final name = '$playName $marketName'.toLowerCase();
    return code == 'ou' ||
        code == '2' ||
        code == '18' ||
        name.contains('大小') ||
        name.contains('over/under') ||
        name.contains('over under');
  }

  String get overUnderSelection {
    final full = optionValue.trim();
    if (full.isNotEmpty) return full;
    final option = optionName.trim();
    final line = marketValue.trim();
    if (option.startsWith('大') ||
        option.startsWith('小') ||
        option.toLowerCase().contains('over') ||
        option.toLowerCase().contains('under')) {
      if (line.isEmpty || option.contains(line)) return option;
      return '$option $line'.trim();
    }
    final code = optionCode.trim().toUpperCase();
    final direction = code.contains('OVER')
        ? '大'
        : code.contains('UNDER')
        ? '小'
        : '';
    if (direction.isEmpty) return option;
    if (line.isEmpty || option.contains(line)) return direction;
    return '$direction $line';
  }

  factory BetItem.fromJson(Map<String, dynamic> json) {
    return BetItem(
      id: _int(json['id']),
      eventId: _int(json['eventId']),
      playCode: _string(json['playCode']),
      playName: _string(json['playName']),
      marketName: _string(json['marketName']),
      marketValue: _string(json['marketValue']),
      optionCode: _string(json['optionCode']),
      optionName: _string(json['optionName']),
      optionValue: _string(json['optionValue']),
      teamSideName: _string(json['teamSideName']),
      score: _string(json['score']),
      liveScore: _string(json['liveScore']),
      odds: _double(json['odds']),
      betAmount: _double(json['betAmount']),
      winAmount: _double(json['winAmount']),
      settlementStatus: _int(json['settlementStatus']),
      settlementResult: _string(json['settlementResult']),
      matchText: _string(json['matchText']),
      leagueName: _string(json['leagueName']),
    );
  }
}

class BetOrder {
  const BetOrder({
    required this.id,
    required this.orderNo,
    required this.betType,
    required this.orderStatus,
    required this.settlementStatus,
    required this.totalAmount,
    required this.potentialWin,
    required this.winAmount,
    required this.profitAmount,
    required this.currency,
    required this.placedAt,
    required this.settledAt,
    required this.items,
  });

  final int id;
  final String orderNo;
  final int betType;
  final int orderStatus;
  final int settlementStatus;
  final double totalAmount;
  final double potentialWin;
  final double winAmount;
  final double profitAmount;
  final String currency;
  final String placedAt;
  final String settledAt;
  final List<BetItem> items;

  factory BetOrder.fromJson(Map<String, dynamic> json) {
    return BetOrder(
      id: _int(json['id']),
      orderNo: _string(json['orderNo']),
      betType: _int(json['betType']),
      orderStatus: _int(json['orderStatus']),
      settlementStatus: _int(json['settlementStatus']),
      totalAmount: _double(json['totalAmount']),
      potentialWin: _double(json['potentialWin']),
      winAmount: _double(json['winAmount']),
      profitAmount: _double(json['profitAmount']),
      currency: _string(json['currency']),
      placedAt: _string(json['placedAt']),
      settledAt: _string(json['settledAt']),
      items: (json['items'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(BetItem.fromJson)
          .toList(growable: false),
    );
  }
}

class BetPlacementResult {
  const BetPlacementResult({
    required this.orderNo,
    required this.orderStatus,
    required this.totalAmount,
    required this.potentialWin,
    required this.balance,
    this.creditLimit = 0,
    this.creditUsed = 0,
  });

  final String orderNo;
  final int orderStatus;
  final double totalAmount;
  final double potentialWin;
  final double balance;
  final double creditLimit;
  final double creditUsed;

  factory BetPlacementResult.fromJson(Map<String, dynamic> json) {
    return BetPlacementResult(
      orderNo: _string(json['orderNo']),
      orderStatus: _int(json['orderStatus']),
      totalAmount: _double(json['totalAmount']),
      potentialWin: _double(json['potentialWin']),
      balance: _double(json['balance']),
      creditLimit: _double(json['creditLimit']),
      creditUsed: _double(json['creditUsed']),
    );
  }
}

class MallBanner {
  const MallBanner({required this.title, required this.imageUrl});

  final String title;
  final String imageUrl;

  factory MallBanner.fromJson(Map<String, dynamic> json) {
    return MallBanner(
      title: _string(json['title']),
      imageUrl: _string(json['imageUrl']),
    );
  }
}

class MallCategory {
  const MallCategory({required this.id, required this.name});

  final int id;
  final String name;

  factory MallCategory.fromJson(Map<String, dynamic> json) {
    return MallCategory(id: _int(json['ID']), name: _string(json['name']));
  }
}

class MallSku {
  const MallSku({
    required this.id,
    required this.skuCode,
    required this.specsText,
    required this.imageUrl,
    required this.detail,
    required this.beanPrice,
    required this.originalBeanPrice,
    required this.stock,
  });

  final int id;
  final String skuCode;
  final String specsText;
  final String imageUrl;
  final String detail;
  final double beanPrice;
  final double originalBeanPrice;
  final int stock;

  factory MallSku.fromJson(Map<String, dynamic> json) {
    return MallSku(
      id: _int(json['ID']),
      skuCode: _string(json['skuCode']),
      specsText: _string(json['specsText']),
      imageUrl: _string(json['imageUrl']),
      detail: _string(json['detail']),
      beanPrice: _double(json['beanPrice']),
      originalBeanPrice: _double(json['originalBeanPrice']),
      stock: _int(json['stock']),
    );
  }
}

class MallProduct {
  const MallProduct({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.imageUrl,
    required this.description,
    required this.beanPrice,
    required this.maxBeanPrice,
    required this.originalBeanPrice,
    required this.stock,
    required this.soldCount,
    required this.limitPerOrder,
    required this.tags,
    required this.serviceTags,
    required this.skus,
  });

  final int id;
  final String name;
  final String subtitle;
  final String imageUrl;
  final String description;
  final double beanPrice;
  final double maxBeanPrice;
  final double originalBeanPrice;
  final int stock;
  final int soldCount;
  final int limitPerOrder;
  final List<String> tags;
  final List<String> serviceTags;
  final List<MallSku> skus;

  factory MallProduct.fromJson(Map<String, dynamic> json) {
    return MallProduct(
      id: _int(json['ID']),
      name: _string(json['name']),
      subtitle: _string(json['subtitle']),
      imageUrl: _string(json['imageUrl']),
      description: _string(json['description']),
      beanPrice: _double(json['beanPrice']),
      maxBeanPrice: _double(json['maxBeanPrice'], _double(json['beanPrice'])),
      originalBeanPrice: _double(json['originalBeanPrice']),
      stock: _int(json['stock']),
      soldCount: _int(json['soldCount']),
      limitPerOrder: _int(json['limitPerOrder']),
      tags: (json['tags'] as List<dynamic>? ?? const [])
          .map((value) => _string(value))
          .toList(growable: false),
      serviceTags: (json['serviceTags'] as List<dynamic>? ?? const [])
          .map((value) => _string(value))
          .toList(growable: false),
      skus: (json['skus'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(MallSku.fromJson)
          .toList(growable: false),
    );
  }
}

class MallHome {
  const MallHome({
    required this.beans,
    required this.banners,
    required this.categories,
    required this.products,
  });

  final double beans;
  final List<MallBanner> banners;
  final List<MallCategory> categories;
  final List<MallProduct> products;

  factory MallHome.fromJson(Map<String, dynamic> json) {
    return MallHome(
      beans: _double(json['beans']),
      banners: (json['banners'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(MallBanner.fromJson)
          .toList(growable: false),
      categories: (json['categories'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(MallCategory.fromJson)
          .toList(growable: false),
      products: (json['products'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(MallProduct.fromJson)
          .toList(growable: false),
    );
  }
}

class MallRedeemResult {
  const MallRedeemResult({required this.orderNo, required this.beans});

  final String orderNo;
  final double beans;

  factory MallRedeemResult.fromJson(Map<String, dynamic> json) {
    return MallRedeemResult(
      orderNo: _string(json['orderNo']),
      beans: _double(json['beans']),
    );
  }
}

class MemberNotice {
  const MemberNotice({
    required this.id,
    required this.title,
    required this.content,
    required this.sendTime,
  });

  final int id;
  final String title;
  final String content;
  final String sendTime;

  factory MemberNotice.fromJson(Map<String, dynamic> json) {
    return MemberNotice(
      id: _int(json['id']),
      title: _string(json['title']),
      content: _string(json['context']),
      sendTime: _string(json['sendTime']),
    );
  }
}

List<T> parseList<T>(dynamic data, T Function(Map<String, dynamic>) parser) {
  if (data is List<dynamic>) {
    return data
        .whereType<Map<String, dynamic>>()
        .map(parser)
        .toList(growable: false);
  }
  if (data is String && data.isNotEmpty) {
    final decoded = jsonDecode(data);
    if (decoded is List<dynamic>) {
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(parser)
          .toList(growable: false);
    }
  }
  return const [];
}
