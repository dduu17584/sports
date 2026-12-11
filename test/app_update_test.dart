import 'package:flutter_test/flutter_test.dart';
import 'package:sportsprediction_mobile/core/app_update.dart';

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
}
