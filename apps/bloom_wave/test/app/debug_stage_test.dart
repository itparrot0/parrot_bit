// 디버그 도구 (2026-11-22): 홈에서 스테이지를 골라 바로 한다. 햇빛·진행·골드에 영향을 주지 않는다
import 'package:bloom_wave/economy/lives.dart';
import 'package:bloom_wave/screens/flood_game_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  testWidgets('스테이지를 골라 하면 햇빛을 쓰지 않고 그 스테이지가 열린다', (tester) async {
    await phone(tester);
    final h = Harness(debugTools: true);
    await tester.pumpWidget(h.app);
    await tester.pump();
    expect(byKey('btn-debug-stage'), findsOneWidget);
    await tester.tap(byKey('btn-debug-stage'));
    await advance(tester, 300);
    expect(byKey('overlay-debug-stage'), findsOneWidget);
    expect(find.text('1 / ${h.services.total}'), findsOneWidget);
    await tester.tap(byKey('btn-debug-step-10'));
    await advance(tester, 100);
    await tester.tap(byKey('btn-debug-step--1'));
    await advance(tester, 100);
    expect(find.text('10 / ${h.services.total}'), findsOneWidget);
    // 범위를 넘지 않는다
    await tester.tap(byKey('btn-debug-step--100'));
    await advance(tester, 100);
    expect(find.text('1 / ${h.services.total}'), findsOneWidget);
    await tester.tap(byKey('btn-debug-step-10'));
    await advance(tester, 100);
    await tester.tap(byKey('btn-debug-play'));
    await advance(tester, 400);
    final game = tester.widget<FloodGameScreen>(find.byType(FloodGameScreen));
    expect(game.levelNo, 11);
    expect(game.debug, isTrue);
    expect(h.save.data.lives.count, maxLives);
    expect(h.save.data.unlocked, 1);
  });

  testWidgets('디버그 도구가 꺼져 있으면 버튼이 없다 (릴리스 빌드)', (tester) async {
    await phone(tester);
    final h = Harness();
    await tester.pumpWidget(h.app);
    await tester.pump();
    expect(byKey('btn-start'), findsOneWidget);
    expect(byKey('btn-debug-stage'), findsNothing);
  });
}
