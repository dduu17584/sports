import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'storage_service.dart';

class AppLocaleController extends ChangeNotifier {
  AppLocaleController(this._storage) : _locale = _parse(_storage.localeCode);

  final StorageService _storage;
  Locale _locale;

  Locale get locale => _locale;

  Future<void> setLocale(String localeCode) async {
    _locale = _parse(localeCode);
    await _storage.setLocaleCode(localeCode);
    notifyListeners();
  }

  static Locale _parse(String value) {
    final parts = value.split('-');
    return parts.length > 1 ? Locale(parts[0], parts[1]) : Locale(value);
  }
}

class AppStrings {
  const AppStrings(this.locale);

  final Locale locale;

  static AppStrings of(BuildContext context) {
    return Localizations.of<AppStrings>(context, AppStrings) ??
        const AppStrings(Locale('zh', 'CN'));
  }

  String _pick({required String zh, required String tw, required String en}) {
    if (locale.languageCode == 'en') return en;
    if (locale.languageCode == 'zh' && locale.countryCode == 'TW') return tw;
    return zh;
  }

  String get appName => 'SportsPrediction';
  String get sports => _pick(zh: '体育', tw: '體育', en: 'Sports');
  String get orders => _pick(zh: '注单', tw: '注單', en: 'Orders');
  String get betRecords => _pick(zh: '投注记录', tw: '投注記錄', en: 'Bet history');
  String get mall => _pick(zh: '商城', tw: '商城', en: 'Mall');
  String get profile => _pick(zh: '我的', tw: '我的', en: 'Profile');
  String get live => _pick(zh: '滚球', tw: '滾球', en: 'Live');
  String get gameMaintenance => _pick(zh: '维护中', tw: '維護中', en: 'Maintenance');
  String get gameMaintenanceTip => _pick(
    zh: '该游戏正在维护，暂不可投注',
    tw: '該遊戲正在維護，暫不可投注',
    en: 'This game is under maintenance and betting is unavailable.',
  );
  String get today => _pick(zh: '今日', tw: '今日', en: 'Today');
  String get early => _pick(zh: '早盘', tw: '早盤', en: 'Early');
  String get all => _pick(zh: '全部', tw: '全部', en: 'All');
  String get search =>
      _pick(zh: '搜索球队或联赛', tw: '搜尋球隊或聯賽', en: 'Search teams or leagues');
  String get login => _pick(zh: '登录', tw: '登入', en: 'Sign in');
  String get guest => _pick(zh: '游客进入', tw: '遊客進入', en: 'Continue as guest');
  String get logout => _pick(zh: '退出登录', tw: '登出', en: 'Sign out');
  String get exitGuest =>
      _pick(zh: '退出游客模式', tw: '退出遊客模式', en: 'Exit guest mode');
  String get account => _pick(zh: '账号', tw: '帳號', en: 'Account');
  String get password => _pick(zh: '密码', tw: '密碼', en: 'Password');
  String get accountRequired =>
      _pick(zh: '请输入账号', tw: '請輸入帳號', en: 'Enter your account');
  String get passwordMinLength => _pick(
    zh: '密码不能少于 6 位',
    tw: '密碼不能少於 6 位',
    en: 'Password must be at least 6 characters',
  );
  String get confirmPassword =>
      _pick(zh: '确认密码', tw: '確認密碼', en: 'Confirm password');
  String get oldPassword => _pick(zh: '原密码', tw: '原密碼', en: 'Current password');
  String get newPassword => _pick(zh: '新密码', tw: '新密碼', en: 'New password');
  String get changePassword =>
      _pick(zh: '修改密码', tw: '修改密碼', en: 'Change password');
  String get forcePasswordTitle =>
      _pick(zh: '请先修改密码', tw: '請先修改密碼', en: 'Change password first');
  String get balance => _pick(zh: '可用金额', tw: '可用金額', en: 'Available');
  String get accountType => _pick(zh: '账户类型', tw: '帳戶類型', en: 'Account type');
  String get creditAccount =>
      _pick(zh: '信用账户', tw: '信用帳戶', en: 'Credit account');
  String get cashAccount => _pick(zh: '现金账户', tw: '現金帳戶', en: 'Cash account');
  String get betSlip => _pick(zh: '投注单', tw: '投注單', en: 'Bet slip');
  String get single => _pick(zh: '单关', tw: '單關', en: 'Single');
  String get parlay => _pick(zh: '串关', tw: '串關', en: 'Parlay');
  String get placeBet => _pick(zh: '确认投注', tw: '確認投注', en: 'Place bet');
  String get submitting => _pick(zh: '提交中…', tw: '提交中…', en: 'Submitting...');
  String get clear => _pick(zh: '清空', tw: '清空', en: 'Clear');
  String get amount => _pick(zh: '竞猜豆', tw: '競猜豆', en: 'Prediction beans');
  String get potentialWin => _pick(zh: '预计可赢', tw: '預計可贏', en: 'Potential win');
  String get scoreAtBet => _pick(zh: '下注时比分', tw: '下注時比分', en: 'Score at bet');
  String get noSelection =>
      _pick(zh: '投注单还是空的', tw: '投注單還是空的', en: 'Your bet slip is empty');
  String get detail => _pick(zh: '赛事详情', tw: '賽事詳情', en: 'Match details');
  String get markets => _pick(zh: '盘口', tw: '盤口', en: 'Markets');
  String get matchAnalysis => _pick(zh: '赛事分析', tw: '賽事分析', en: 'Analysis');
  String get liveVideo => _pick(zh: '直播', tw: '直播', en: 'Live video');
  String get animationLive =>
      _pick(zh: '动画直播', tw: '動畫直播', en: 'Animated live');
  String get scoreboard => _pick(zh: '比分板', tw: '比分板', en: 'Scoreboard');
  String get allEvents => _pick(zh: '全部事件', tw: '全部事件', en: 'All events');
  String get allReplays => _pick(zh: '全部回放', tw: '全部回放', en: 'All replays');
  String get cornerReplays =>
      _pick(zh: '角球回放', tw: '角球回放', en: 'Corner replays');
  String get cardReplays => _pick(zh: '罚牌回放', tw: '罰牌回放', en: 'Card replays');
  String get goalReplays => _pick(zh: '进球回放', tw: '進球回放', en: 'Goal replays');
  String get noMatchEvents =>
      _pick(zh: '暂无比赛事件', tw: '暫無比賽事件', en: 'No match events');
  String get noReplays =>
      _pick(zh: '暂无回放', tw: '暫無回放', en: 'No replays available');
  String get playReplay => _pick(zh: '播放回放', tw: '播放回放', en: 'Play replay');
  String get noMatches =>
      _pick(zh: '当前暂无赛事', tw: '目前暫無賽事', en: 'No matches available');
  String get collapseAllLeagues =>
      _pick(zh: '全部折叠', tw: '全部折疊', en: 'Collapse all');
  String get expandAllLeagues =>
      _pick(zh: '全部展开', tw: '全部展開', en: 'Expand all');
  String matchCount(int count) => _pick(
    zh: '$count 场',
    tw: '$count 場',
    en: count == 1 ? '1 match' : '$count matches',
  );
  String get pending => _pick(zh: '未结算', tw: '未結算', en: 'Open');
  String get settled => _pick(zh: '已结算', tw: '已結算', en: 'Settled');
  String get betType => _pick(zh: '投注类型', tw: '投注類型', en: 'Bet type');
  String get placedAt => _pick(zh: '下注时间', tw: '下注時間', en: 'Placed at');
  String get betAmount => _pick(zh: '投注金额', tw: '投注金額', en: 'Stake');
  String get potentialPayout =>
      _pick(zh: '预计派彩', tw: '預計派彩', en: 'Potential payout');
  String get actualPayout => _pick(zh: '实际派彩', tw: '實際派彩', en: 'Actual payout');
  String get profitLoss => _pick(zh: '盈亏', tw: '盈虧', en: 'Profit / loss');
  String get noOrders => _pick(zh: '暂无注单', tw: '暫無注單', en: 'No orders yet');
  String get searchLeagueOrEvent =>
      _pick(zh: '搜索联赛或赛事名称', tw: '搜尋聯賽或賽事名稱', en: 'Search league or match');
  String get dateRange => _pick(zh: '日期范围', tw: '日期範圍', en: 'Date range');
  String get allDates => _pick(zh: '全部日期', tw: '全部日期', en: 'All dates');
  String get searchAction => _pick(zh: '搜索', tw: '搜尋', en: 'Search');
  String get reset => _pick(zh: '重置', tw: '重設', en: 'Reset');
  String get notices => _pick(zh: '公告', tw: '公告', en: 'Notices');
  String get noNotices =>
      _pick(zh: '暂无公告', tw: '暫無公告', en: 'No notices available');
  String get playLimitsTitle =>
      _pick(zh: '我的玩法限额', tw: '我的玩法限額', en: 'My play limits');
  String playGroupsCount(int count) => _pick(
    zh: '共 $count 个玩法大类',
    tw: '共 $count 個玩法大類',
    en: '$count play categories',
  );
  String limitSummary(String single, String round) => _pick(
    zh: '单注 $single · 单局 $round',
    tw: '單注 $single · 單局 $round',
    en: 'Single $single · Round $round',
  );
  String get noProducts =>
      _pick(zh: '暂无商品', tw: '暫無商品', en: 'No products available');
  String get aboutDescription => _pick(
    zh: '移动端体育竞猜会员应用。',
    tw: '行動端體育競猜會員應用。',
    en: 'Mobile sports prediction member app.',
  );
  String redeemSuccess(String orderNo, String beans) => _pick(
    zh: '订单号：$orderNo\n剩余竞猜豆：$beans',
    tw: '訂單號：$orderNo\n剩餘競猜豆：$beans',
    en: 'Order: $orderNo\nRemaining prediction beans: $beans',
  );
  String get redeemSuccessTitle =>
      _pick(zh: '兑换成功', tw: '兌換成功', en: 'Redeemed successfully');
  String get confirm => _pick(zh: '确定', tw: '確定', en: 'OK');
  String get language => _pick(zh: '语言', tw: '語言', en: 'Language');
  String get theme => _pick(zh: '主题', tw: '主題', en: 'Theme');
  String get themeLight => _pick(zh: '浅色', tw: '淺色', en: 'Light');
  String get themeMist => _pick(zh: '雾蓝', tw: '霧藍', en: 'Mist blue');
  String get themeWarm => _pick(zh: '暖沙', tw: '暖沙', en: 'Warm sand');
  String get themeDark => _pick(zh: '深色', tw: '深色', en: 'Dark');
  String get about => _pick(zh: '关于', tw: '關於', en: 'About');
  String get checkUpdate =>
      _pick(zh: '检查更新', tw: '檢查更新', en: 'Check for updates');
  String get checkingUpdate =>
      _pick(zh: '正在检查更新…', tw: '正在檢查更新…', en: 'Checking for updates...');
  String get alreadyLatest =>
      _pick(zh: '当前已是最新版本', tw: '目前已是最新版本', en: 'You are up to date');
  String get updateAvailable =>
      _pick(zh: '发现新版本', tw: '發現新版本', en: 'Update available');
  String get updateNotes => _pick(zh: '更新内容', tw: '更新內容', en: 'What is new');
  String get updateLater => _pick(zh: '稍后更新', tw: '稍後更新', en: 'Later');
  String get updateNow => _pick(zh: '立即更新', tw: '立即更新', en: 'Update now');
  String get openAppStore =>
      _pick(zh: '前往 App Store', tw: '前往 App Store', en: 'Open App Store');
  String get appStoreUpdateHint => _pick(
    zh: 'iOS 更新将在 App Store 中完成。',
    tw: 'iOS 更新將在 App Store 中完成。',
    en: 'iOS updates are completed in the App Store.',
  );
  String get downloadingUpdate =>
      _pick(zh: '正在下载更新', tw: '正在下載更新', en: 'Downloading update');
  String get updateFailed => _pick(zh: '更新失败', tw: '更新失敗', en: 'Update failed');
  String get updateReady => _pick(
    zh: '安装包校验通过，正在打开安装器',
    tw: '安裝包校驗通過，正在開啟安裝器',
    en: 'Package verified. Opening the installer.',
  );
  String get forceUpdateHint => _pick(
    zh: '当前版本已停止支持，请安装新版本后继续使用。',
    tw: '目前版本已停止支援，請安裝新版本後繼續使用。',
    en: 'This version is no longer supported. Install the new version to continue.',
  );
  String currentVersion(String version, int build) => _pick(
    zh: '当前版本 $version ($build)',
    tw: '目前版本 $version ($build)',
    en: 'Current version $version ($build)',
  );
  String get retry => _pick(zh: '重新加载', tw: '重新載入', en: 'Retry');
  String get networkError => _pick(
    zh: '加载失败，请检查网络',
    tw: '載入失敗，請檢查網絡',
    en: 'Failed to load. Check your connection.',
  );
  String get guestLimit => _pick(
    zh: '登录后可保存注单和兑换商品',
    tw: '登入後可保存注單和兌換商品',
    en: 'Sign in to save bets and redeem rewards',
  );

  String singleStakeLimit(String value) => _pick(
    zh: '单注限额：$value',
    tw: '單注限額：$value',
    en: 'Single stake limit: $value',
  );

  String singleStakeExceeded(String value) => _pick(
    zh: '单注限额为 $value，请调整竞猜豆',
    tw: '單注限額為 $value，請調整競猜豆',
    en: 'Single stake limit is $value. Adjust the prediction beans.',
  );

  String roundStakeExceeded(String value) => _pick(
    zh: '该玩法单局限额为 $value，请调整竞猜豆',
    tw: '該玩法單局限額為 $value，請調整競猜豆',
    en: 'This play round limit is $value. Adjust the prediction beans.',
  );

  String parlayStakeExceeded(String value) => _pick(
    zh: '串关竞猜豆超过所选玩法限额（最高 $value）',
    tw: '串關競猜豆超過所選玩法限額（最高 $value）',
    en: 'Parlay prediction beans exceed the selected play limit (max $value).',
  );
}

class AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const AppStringsDelegate();

  @override
  bool isSupported(Locale locale) {
    return const ['zh', 'en'].contains(locale.languageCode);
  }

  @override
  Future<AppStrings> load(Locale locale) {
    return SynchronousFuture(AppStrings(locale));
  }

  @override
  bool shouldReload(covariant LocalizationsDelegate<AppStrings> old) => true;
}
