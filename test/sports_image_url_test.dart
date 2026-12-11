import 'package:flutter_test/flutter_test.dart';
import 'package:sportsprediction_mobile/widgets/common_widgets.dart';

void main() {
  test('relative sports images use the production image proxy', () {
    expect(
      resolveSportsImageUrl('group1/M00/team.png'),
      'https://210.56.48.107/sport-images/group1/M00/team.png',
    );
  });

  test('absolute sports image URLs are not rewritten', () {
    const url = 'https://cdn.example.com/team.png';
    expect(resolveSportsImageUrl(url), url);
  });
}
