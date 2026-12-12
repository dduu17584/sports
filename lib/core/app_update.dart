import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api_client.dart';

const defaultAppVersion = String.fromEnvironment(
  'APP_VERSION',
  defaultValue: '1.1.4',
);
const defaultAppBuild = int.fromEnvironment('APP_BUILD', defaultValue: 15);
const defaultAppStoreUrl = String.fromEnvironment(
  'APP_STORE_URL',
  defaultValue: '',
);

enum AppUpdateTarget { android, ios, unsupported }

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.latestVersion,
    required this.latestBuild,
    required this.minSupportedBuild,
    required this.forceUpdate,
    required this.downloadPath,
    required this.sha256,
    required this.size,
    required this.notesZhCn,
    required this.notesZhTw,
    required this.notesEn,
    required this.publishedAt,
    this.appStoreUrl = '',
    this.ios,
  });

  final String latestVersion;
  final int latestBuild;
  final int minSupportedBuild;
  final bool forceUpdate;
  final String downloadPath;
  final String sha256;
  final int size;
  final String notesZhCn;
  final String notesZhTw;
  final String notesEn;
  final String publishedAt;
  final String appStoreUrl;
  final IosAppUpdateInfo? ios;

  factory AppUpdateInfo.fromJson(Map<String, dynamic> json) {
    return AppUpdateInfo(
      latestVersion: '${json['latestVersion'] ?? ''}'.trim(),
      latestBuild: _int(json['latestBuild']),
      minSupportedBuild: _int(json['minSupportedBuild']),
      forceUpdate: json['forceUpdate'] == true,
      downloadPath: '${json['downloadPath'] ?? ''}'.trim(),
      sha256: '${json['sha256'] ?? ''}'.trim().toLowerCase(),
      size: _int(json['size']),
      notesZhCn: '${json['notesZhCn'] ?? ''}'.trim(),
      notesZhTw: '${json['notesZhTw'] ?? ''}'.trim(),
      notesEn: '${json['notesEn'] ?? ''}'.trim(),
      publishedAt: '${json['publishedAt'] ?? ''}'.trim(),
      appStoreUrl: '${json['appStoreUrl'] ?? ''}'.trim(),
      ios: IosAppUpdateInfo.tryParse(json['ios']),
    );
  }

  bool isNewerThan(int build) => latestBuild > build;
  bool requiresForceUpdate(int currentBuild) =>
      forceUpdate || currentBuild < minSupportedBuild;

  String notesFor(LocaleCode locale) {
    return switch (locale) {
      LocaleCode.english => notesEn.isNotEmpty ? notesEn : notesZhCn,
      LocaleCode.traditionalChinese =>
        notesZhTw.isNotEmpty ? notesZhTw : notesZhCn,
      LocaleCode.simplifiedChinese => notesZhCn,
    };
  }

  AppUpdateInfo? resolvedFor(AppUpdateTarget target) {
    if (target == AppUpdateTarget.android) return this;
    final iosInfo = ios;
    if (target != AppUpdateTarget.ios || iosInfo == null) return null;
    final storeUrl = iosInfo.appStoreUrl.isEmpty
        ? defaultAppStoreUrl.trim()
        : iosInfo.appStoreUrl;
    return AppUpdateInfo(
      latestVersion: iosInfo.latestVersion,
      latestBuild: iosInfo.latestBuild,
      minSupportedBuild: iosInfo.minSupportedBuild,
      forceUpdate: iosInfo.forceUpdate,
      downloadPath: '',
      sha256: '',
      size: 0,
      notesZhCn: iosInfo.notesZhCn.isNotEmpty ? iosInfo.notesZhCn : notesZhCn,
      notesZhTw: iosInfo.notesZhTw.isNotEmpty ? iosInfo.notesZhTw : notesZhTw,
      notesEn: iosInfo.notesEn.isNotEmpty ? iosInfo.notesEn : notesEn,
      publishedAt: publishedAt,
      appStoreUrl: storeUrl,
    );
  }
}

class IosAppUpdateInfo {
  const IosAppUpdateInfo({
    required this.latestVersion,
    required this.latestBuild,
    required this.minSupportedBuild,
    required this.forceUpdate,
    required this.appStoreUrl,
    required this.notesZhCn,
    required this.notesZhTw,
    required this.notesEn,
  });

  final String latestVersion;
  final int latestBuild;
  final int minSupportedBuild;
  final bool forceUpdate;
  final String appStoreUrl;
  final String notesZhCn;
  final String notesZhTw;
  final String notesEn;

  static IosAppUpdateInfo? tryParse(dynamic value) {
    if (value is! Map) return null;
    final json = Map<String, dynamic>.from(value);
    return IosAppUpdateInfo(
      latestVersion: '${json['latestVersion'] ?? ''}'.trim(),
      latestBuild: _int(json['latestBuild']),
      minSupportedBuild: _int(json['minSupportedBuild']),
      forceUpdate: json['forceUpdate'] == true,
      appStoreUrl: '${json['appStoreUrl'] ?? ''}'.trim(),
      notesZhCn: '${json['notesZhCn'] ?? ''}'.trim(),
      notesZhTw: '${json['notesZhTw'] ?? ''}'.trim(),
      notesEn: '${json['notesEn'] ?? ''}'.trim(),
    );
  }
}

enum LocaleCode { simplifiedChinese, traditionalChinese, english }

class AppUpdateService {
  AppUpdateService(
    this._api, {
    this.currentVersion = defaultAppVersion,
    this.currentBuild = defaultAppBuild,
    AppUpdateTarget? target,
  }) : target = target ?? _detectTarget();

  static const _installerChannel = MethodChannel(
    'com.sportsprediction.member/app_update',
  );

  final ApiClient _api;
  final String currentVersion;
  final int currentBuild;
  final AppUpdateTarget target;

  bool get isIOS => target == AppUpdateTarget.ios;

  Future<AppUpdateInfo?> checkForUpdate() async {
    if (target == AppUpdateTarget.unsupported) return null;
    final raw = await _api.get('/member/app-version');
    if (raw is! Map) return null;
    final manifest = AppUpdateInfo.fromJson(Map<String, dynamic>.from(raw));
    final info = manifest.resolvedFor(target);
    if (info == null) return null;
    if (isIOS && info.appStoreUrl.isEmpty) {
      throw const AppUpdateException('App Store 更新地址未配置');
    }
    if (info.latestBuild <= currentBuild) return null;
    return info;
  }

  Future<File> downloadUpdate(
    AppUpdateInfo info, {
    void Function(double progress)? onProgress,
  }) async {
    final directory = await getTemporaryDirectory();
    final updateDirectory = Directory('${directory.path}/app-updates');
    await updateDirectory.create(recursive: true);
    final file = File(
      '${updateDirectory.path}/SportsPrediction-${info.latestVersion}.apk',
    );
    if (await file.exists()) await file.delete();
    await _api.download(
      info.downloadPath.isEmpty ? '/member/app-download' : info.downloadPath,
      file.path,
      onReceiveProgress: (received, total) {
        if (total <= 0) {
          onProgress?.call(0);
          return;
        }
        onProgress?.call((received / total).clamp(0, 1));
      },
    );
    if (info.sha256.isNotEmpty) {
      final digest = await sha256.bind(file.openRead()).first;
      if (digest.toString().toLowerCase() != info.sha256) {
        await file.delete();
        throw const AppUpdateException('安装包校验失败，请重新下载');
      }
    }
    return file;
  }

  Future<void> installUpdate(File file) async {
    await _installerChannel.invokeMethod<void>('installApk', {
      'path': file.path,
    });
  }

  Future<void> openAppStore(AppUpdateInfo info) async {
    final uri = Uri.tryParse(info.appStoreUrl);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw const AppUpdateException('App Store 更新地址无效');
    }
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched) {
      throw const AppUpdateException('无法打开 App Store');
    }
  }
}

class AppUpdateException implements Exception {
  const AppUpdateException(this.message);

  final String message;

  @override
  String toString() => message;
}

int _int(dynamic value) {
  if (value is num) return value.toInt();
  return int.tryParse('$value') ?? 0;
}

AppUpdateTarget _detectTarget() {
  if (Platform.isAndroid) return AppUpdateTarget.android;
  if (Platform.isIOS) return AppUpdateTarget.ios;
  return AppUpdateTarget.unsupported;
}
