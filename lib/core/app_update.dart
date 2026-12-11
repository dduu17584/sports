import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'api_client.dart';

const defaultAppVersion = String.fromEnvironment(
  'APP_VERSION',
  defaultValue: '1.1.4',
);
const defaultAppBuild = int.fromEnvironment('APP_BUILD', defaultValue: 15);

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
}

enum LocaleCode { simplifiedChinese, traditionalChinese, english }

class AppUpdateService {
  AppUpdateService(
    this._api, {
    this.currentVersion = defaultAppVersion,
    this.currentBuild = defaultAppBuild,
  });

  static const _installerChannel = MethodChannel(
    'com.sportsprediction.member/app_update',
  );

  final ApiClient _api;
  final String currentVersion;
  final int currentBuild;

  Future<AppUpdateInfo?> checkForUpdate() async {
    if (!Platform.isAndroid) return null;
    final raw = await _api.get('/member/app-version');
    if (raw is! Map) return null;
    final info = AppUpdateInfo.fromJson(Map<String, dynamic>.from(raw));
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
