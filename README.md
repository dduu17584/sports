# SportsPrediction Flutter 会员端

移动端会员应用，业务接口与限额规则对齐会员 Web 端，界面与交互为独立
Flutter 实现。支持 Android APK/AAB；iOS 工程与签名流水线已配置，最终 IPA
需要在 macOS + Xcode + Apple 开发者账号环境中生成。

## 技术架构

- Flutter 3.47.9 / Dart 3.13
- Riverpod：会话、赛事大厅、投注单状态
- go_router：登录守卫、强制改密、底部导航与详情页路由
- Dio：统一 API 客户端、Bearer 会话、错误转换、自签名证书开关
- WebView：直播与动画直播页面在 App 内加载和播放
- flutter_secure_storage：会员 token
- shared_preferences：语言、主题与投注单本地恢复

目录职责：

```text
lib/
  core/          主题、本地化、存储、HTTP 客户端
  models/        API 契约模型与投注项序列化
  repositories/  会员、赛事、投注、商城接口
  state/         鉴权、赛事、投注单控制器
  screens/       登录、赛事、详情、注单、商城、个人中心
  widgets/       通用卡片、赔率按钮、投注单
```

赛事大厅采用与会员 Web 端一致的两段式加载：
`/member/sport/sections` 获取联赛与赛事 ID，再按每批 20 场调用
`/member/sport/matches/detail`，避免一次拉取全量盘口。手机端最多 4 批并发，
并按滚球 / 今日 / 早盘分别缓存；切回已访问页签时先显示缓存，再后台静默刷新。
联赛导航筛选在本地完成，不重复下载赛事详情。

冷启动会先恢复账号摘要和最近访问页签的轻量赛事快照，首屏不再等待
`/member/info` 或赛事详情网络请求；随后后台刷新联赛、比分和最新赔率。

## 已实现功能

- 账号登录与强制修改密码；注册和游客入口已关闭，旧游客会话仍可退出
- 登录会话过期或接口返回 401 时自动清理失效会话并返回登录页
- 游客个人中心显示“退出游客模式”，退出时清理会话、投注单并返回登录页
- 登录页与登录后主要页面均提供简体中文、繁体中文、English 切换，语言选择持久化
- 全新原创 App Logo 已应用于 Android、iOS 启动图标和登录页品牌标识
- 滚球、今日、早盘，联赛导航、赛事搜索和按联赛折叠的赛事列表
- 冷启动优先展示本地赛事快照，账号资料与赛事列表随后在后台刷新
- 赛事列表显示联赛徽标、双队徽和实时比分，不再直接展示盘口与赔率
- 赛事卡提供 App 内直播、App 内动画直播、比分板、赛事分析入口
- 赛事详情、玩法大类、盘口分组与投注单
- 每个盘口可单独折叠；顶部提供“全部折叠 / 全部展开”
- 手机端赔率单列展示，平板宽度自动切换两列
- 比分板展示实时比分和图表式比赛统计：进攻/危险进攻/控球率双色环、
  角球/红黄牌、射正/射偏双向对比条；赛事分析复用统计并展示事件时间流
- 赛事事件采用双列时间轴：主队事件左侧蓝色、客队事件右侧橙色，中间显示
  时间线与事件图标，进球和红黄牌等事件保留专属高亮
- 赛事分析事件区提供“全部事件 / 全部回放 / 角球回放 / 罚牌回放 / 进球回放”
  五个可点击 Tab；回放分类只显示有视频地址的事件，点击后可在 App 内播放
- 点击赛事列表的“赛事分析”不跳转页面，直接在当前页打开可下拉关闭的大弹层
- 直播、动画直播和比分板同样使用当前页底部弹层，不离开赛事列表
- 点击赛事卡片时，赛事详情也使用同类底部弹层，盘口与投注能力保持不变
- 赛事详情顶部提供“直播 / 动画直播”入口，可直接在赛事卡片的放大视频区
  内切换播放，不需要额外打开媒体弹层
- 赛事详情直播默认开启声音，并支持暂停 / 继续、静音、音量调节和沉浸式全屏
- 赛事详情、比分板和赛事分析头部显示开赛日期时间；直播中同时显示
  “比赛阶段 + 比赛计时”
- 单关、串关、本地投注单恢复、余额/信用额度刷新
- 滚球大厅与赛事详情每 3 秒刷新比赛和赔率；滚球让球选中时记录并在投注单展示
  “球队名 + 让球线”和“下注时比分”，已选投注项同步最新赔率
- 投注记录的大/小盘按“大 8.5 / 小 3.5”显示方向和盘口线，不再误用球队名
- 赔率变化时显示约 2 秒的涨跌动效：上涨红框红角标，下降绿框绿角标
- 所有盘口统一使用双列浅蓝按钮，赔率靠右；让球盘额外显示“球队名 + 让球线”
- 投注记录的选项文字使用蓝色，赔率使用红色并放大字号
- 盘口选中态使用深蓝背景、加粗蓝框、阴影和勾选图标，与未选中项明显区分
- 轮询发现已选盘口或选项停盘时自动移除，投注单显示停盘提示；服务端下单再次硬拒绝
- 底部新增“投注记录”：支持按日期范围、联赛/赛事名称或注单号搜索
- 个人中心的“投注记录”快捷入口直接跳转到条件搜索页
- 投注单金额统一使用“竞猜豆”口径，包含单关、串关和限额提示
- 按玩法大类显示单注限额
- 输入、快捷加注和串关金额超限时立即提示并禁用下单
- 单局按“同一赛事 + 同一玩法大类”累计校验
- 服务端仍做最终硬校验，客户端错误无法绕过
- 待结算/已结算注单，采用“联赛/对阵深色标题 + 白色投注凭证”分组布局，
  展示玩法、比分、选项、赔率、金额、单号和时间
- 注单与投注记录中的滚球让球明细显示下注时比分快照
- 未结算注单使用蓝黑标题和等待状态，展示预计可赢与自动结算提示
- 已结算注单按赢/输/和等结果显示状态色，并展示实际派彩与盈亏
- 竞猜豆商城、分类、SKU、兑换与收货信息
- 公告中心、简中/繁中/英文切换、四套主题、个人资料和可折叠玩法限额展示
- 主题支持浅色、雾蓝、暖沙、深色；首次安装默认浅色，选择结果持久化并优先于
  手机系统深浅色设置
- 支持 Android 在线更新：登录页和登录后自动检查，个人中心可手动检查；展示三语
  更新说明、下载进度和包大小，下载后校验 SHA-256 并调用系统安装器
- 限额面板显示玩法名称、玩法 ID、单注限额和单局限额

## 接口环境

默认生产 API：

```text
https://210.56.48.107/api
```

队徽等相对图片默认使用公共图片域名 `https://image.lfangshuo.com`，可通过
`--dart-define=IMAGE_BASE_URL=...` 覆盖。

会员接口使用 `Authorization: Bearer <token>`。语言头映射为
`zh-CN -> zh`、`zh-TW -> tw`、`en -> en`。

生产地址当前使用自签名证书。构建时可启用仅针对
`210.56.48.107`、`localhost`、`127.0.0.1` 的证书放行：

```text
--dart-define=ALLOW_SELF_SIGNED_CERT=true
```

上线前应换成受信任 CA 证书并移除该开关；iOS 的 ATS 放行配置也应同步收紧。

## Android 在线更新

当前版本：`1.1.13+24`。后端接口：

```text
GET /api/member/app-version
GET /api/member/app-download
```

更新资源固定放在后端上传卷：

```text
/server-uploads/file/mobile/SportsPrediction-latest.apk
/server-uploads/file/mobile/version.json
```

`version.json` 示例见 `deploy/mobile-update/version.example.json`。发布新版本时：

1. 递增 `pubspec.yaml` 的 `version`，同步构建参数 `APP_VERSION` / `APP_BUILD`；
2. 构建 release APK；
3. 计算 APK 的 SHA-256 和字节数，写入 `version.json`；
4. 用新 APK 覆盖 `SportsPrediction-latest.apk`，再覆盖 `version.json`。

在线更新包必须使用与当前已安装版本相同的 Android 签名证书，否则系统安装器会拒绝
覆盖安装。生产环境应固定上传密钥，不能随机切换签名。

`forceUpdate=true` 或当前版本低于 `minSupportedBuild` 时，App 会禁止跳过更新。
Android 首次通过 App 安装 APK 时，系统会要求用户为该来源开启“安装未知应用”，
这是系统安全授权，App 不能自动绕过。

## Android

安装 Flutter 3.47.9、JDK 21、Android SDK 36、Build Tools 36 后运行：

```powershell
flutter pub get
flutter analyze
flutter test
.\scripts\build_android.ps1
```

输出：

```text
build/app/outputs/flutter-apk/app-release.apk
build/app/outputs/bundle/release/app-release.aab
```

若 `android/key.properties` 不存在，release 产物使用 Android 调试签名，可用于
直接安装和内部验收，但不可直接上架应用商店。生产发布前创建上传密钥：

```powershell
keytool -genkeypair -v -keystore android/upload-keystore.jks `
  -alias upload -keyalg RSA -keysize 2048 -validity 10000
```

在 `android/key.properties` 中配置：

```properties
storePassword=...
keyPassword=...
keyAlias=upload
storeFile=upload-keystore.jks
```

该文件与密钥均已加入忽略规则，不能提交到仓库。

## iOS

iOS Bundle ID 为 `com.sportsprediction.member`，最低系统版本 15.0。
最终 IPA 必须在 macOS 上使用 Xcode 和 Apple Developer 签名：

```bash
cd bet-mobile
flutter pub get
flutter build ipa --release \
  --dart-define=API_BASE_URL=https://210.56.48.107/api \
  --dart-define=APP_VERSION=1.1.13 \
  --dart-define=APP_BUILD=24 \
  --dart-define=ALLOW_SELF_SIGNED_CERT=true \
  --export-options-plist=ios/ExportOptions.plist
```

输出：

```text
build/ios/ipa/*.ipa
build/ios/archive/*.xcarchive
```

只验证 iOS 编译、不执行签名时：

```bash
bash scripts/build_ios.sh --no-codesign
```

Windows 无法运行 `xcodebuild`，因此不能在本机生成 IPA。仓库提供：

- 仓库根目录 `.github/workflows/flutter-mobile.yml`：macOS CI 无签名编译检查
- `codemagic.yaml`：配置 Apple 签名后生成 App Store IPA

公开版 iOS 更新通过后端版本清单中的 `ios.appStoreUrl` 跳转 App Store；
不会在 App 内下载或安装 IPA。测试分发可将该地址设为 TestFlight 邀请链接。

## 验证

```powershell
flutter analyze
flutter test
```

当前自动化覆盖会员限额解析、投注项请求契约、公告字段、单注/单局超限阻止、
滚球比分与赔率同步、赔率动效、游客退出、投注记录搜索、登录页语言切换和主题
默认值/持久化、大小盘订单方向展示、版本清单解析、更新文案回退、事件 Tab 筛选、
赔率选中态、停盘自动移除、让球下注时比分、赛事大厅 Tab 缓存、详情并发和导航
本地过滤、会话过期跳登录、商城可用竞猜豆同步，以及赛事详情/媒体/分析弹层；
共 45 个 Flutter 测试。
