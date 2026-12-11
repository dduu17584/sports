import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportsprediction_mobile/core/app_theme.dart';
import 'package:sportsprediction_mobile/models/app_models.dart';
import 'package:sportsprediction_mobile/widgets/common_widgets.dart';

void main() {
  testWidgets('odds button flashes red up and green down', (tester) async {
    Future<void> show(double odds) {
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OddsButton(
              key: const ValueKey('odds-button'),
              option: OddsOption(
                key: 'HOME',
                code: 'HOME',
                name: '主胜',
                odds: odds,
                status: 1,
              ),
              onTap: () {},
            ),
          ),
        ),
      );
    }

    await show(2.0);
    await show(2.2);
    await tester.pump();
    expect(find.byKey(const ValueKey('odds-flash-up-HOME')), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await show(2.0);
    await tester.pump();
    expect(find.byKey(const ValueKey('odds-flash-down-HOME')), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    expect(find.byKey(const ValueKey('odds-flash-down-HOME')), findsNothing);
  });

  testWidgets('selected light odds button has a clear selected state', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OddsButton(
            option: const OddsOption(
              key: 'AWAY',
              code: 'AWAY',
              name: '下诺夫哥罗德',
              odds: 1.04,
              status: 1,
            ),
            onTap: () {},
            selected: true,
            lightStyle: true,
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    final odds = tester.widget<Text>(find.text('1.04'));
    expect(odds.style?.color, AppTheme.brand);

    final container = tester.widget<AnimatedContainer>(
      find.byType(AnimatedContainer),
    );
    final decoration = container.decoration! as BoxDecoration;
    expect(decoration.color, const Color(0xFFBED5F7));
    expect(decoration.border!.top.color, const Color(0xFF4F8EF7));
    expect(decoration.border!.top.width, 1.5);
  });
}
