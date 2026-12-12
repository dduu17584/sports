import 'package:flutter_test/flutter_test.dart';
import 'package:sportsprediction_mobile/core/api_client.dart';
import 'package:sportsprediction_mobile/core/app_update.dart';
import 'package:sportsprediction_mobile/core/storage_service.dart';

void main() {
  test('app update manifest compares builds and selects localized notes', () {
    final info = AppUpdateInfo.fromJson({
      'latestVersion': '1.0.1',
      'latestBuild': 2,
      'minSupportedBuild': 1,
      'forceUpdate': false,
      'downloadPath': '/member/app-download',
      'sha256': 'ABCDEF',
      'size': 1024,
      'notesZhCn': '修复大小盘',
      'notesZhTw': '修正大小盤',
      'notesEn': 'Fix over/under',
    });

    expect(info.isNewerThan(1), isTrue);
    expect(info.isNewerThan(2), isFalse);
    expect(info.requiresForceUpdate(1), isFalse);
    expect(info.requiresForceUpdate(0), isTrue);
    expect(info.sha256, 'abcdef');
    expect(info.notesFor(LocaleCode.simplifiedChinese), '修复大小盘');
    expect(info.notesFor(LocaleCode.traditionalChinese), '修正大小盤');
    expect(info.notesFor(LocaleCode.english), 'Fix over/under');
  });

  test('traditional and English notes fall back to Simplified Chinese', () {
    final info = AppUpdateInfo.fromJson({
      'latestVersion': '1.0.1',
      'latestBuild': 2,
      'notesZhCn': '更新内容',
    });

    expect(info.notesFor(LocaleCode.traditionalChinese), '更新内容');
    expect(info.notesFor(LocaleCode.english), '更新内容');
  });

  test('iOS manifest resolves its own build and App Store URL', () {
    final manifest = AppUpdateInfo.fromJson({
      'latestVersion': '1.1.12',
      'latestBuild': 23,
      'notesZhCn': 'Android notes',
      'ios': {
        'latestVersion': '2.0.0',
        'latestBuild': 30,
        'minSupportedBuild': 24,
        'forceUpdate': true,
        'appStoreUrl': 'https://apps.apple.com/app/id1234567890',
        'notesZhCn': 'iOS notes',
      },
    });

    final info = manifest.resolvedFor(AppUpdateTarget.ios);

    expect(info, isNotNull);
    expect(info!.latestVersion, '2.0.0');
    expect(info.latestBuild, 30);
    expect(info.requiresForceUpdate(23), isTrue);
    expect(info.appStoreUrl, 'https://apps.apple.com/app/id1234567890');
    expect(info.notesFor(LocaleCode.simplifiedChinese), 'iOS notes');
    expect(info.size, 0);
    expect(manifest.resolvedFor(AppUpdateTarget.unsupported), isNull);
  });

  test('iOS update service checks the iOS build and store URL', () async {
    final service = AppUpdateService(
      _FakeApiClient({
        'latestVersion': '1.1.12',
        'latestBuild': 23,
        'ios': {
          'latestVersion': '1.1.13',
          'latestBuild': 24,
          'appStoreUrl': 'https://apps.apple.com/app/id1234567890',
        },
      }),
      currentVersion: '1.1.12',
      currentBuild: 23,
      target: AppUpdateTarget.ios,
    );

    final info = await service.checkForUpdate();

    expect(info, isNotNull);
    expect(info!.latestVersion, '1.1.13');
    expect(info.latestBuild, 24);
    expect(service.isIOS, isTrue);
  });

  test('iOS update service rejects a newer iOS build without store URL', () {
    final service = AppUpdateService(
      _FakeApiClient({
        'latestVersion': '1.1.12',
        'latestBuild': 23,
        'ios': {'latestVersion': '1.1.13', 'latestBuild': 24},
      }),
      currentVersion: '1.1.12',
      currentBuild: 23,
      target: AppUpdateTarget.ios,
    );

    expect(
      service.checkForUpdate(),
      throwsA(
        isA<AppUpdateException>().having(
          (error) => error.message,
          'message',
          contains('App Store'),
        ),
      ),
    );
  });
}

class _FakeApiClient extends ApiClient {
  _FakeApiClient(this.payload) : super(storage: StorageService());

  final Map<String, dynamic> payload;

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    return payload;
  }
}
