// 여러 줄을 동시에 눌러 함께 넣기 (2026-12-01): 두 번째 손가락이 첫 누름을 취소하던 버그
@Skip('옛 슬롯·대기열 게임 전용 (2026-12-03 본 게임을 새 규칙으로 바꿈)')
library;

import 'package:bloom_wave/save/save_store.dart';
import 'package:bloom_wave/screens/game_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  testWidgets('두 손가락으로 두 줄을 동시에 누르면 둘 다 들어간다', (tester) async {
    await phone(tester);
    const n = 30;
    final h = Harness(
      data: SaveData(
        unlocked: n,
        cleared: {for (final l in pack.take(n - 1)) l.id},
      ),
    );
    await tester.pumpWidget(h.app);
    await tester.pump();
    await tester.tap(byKey('btn-start'));
    await advance(tester, 400);
    for (var i = 0; i < 5; i++) {
      final ok = [
        byKey('btn-tutorial-ok'),
        byKey('btn-difficulty-ok'),
      ].where((f) => f.evaluate().isNotEmpty);
      if (ok.isEmpty) break;
      await tester.tap(ok.first);
      await advance(tester, 300);
    }
    final c = tester.state<GameScreenState>(find.byType(GameScreen)).controller;
    // 혼자 들어가는(set 아닌) 줄 둘
    final lanes = [
      for (var l = 0; l < c.state.lanes.length; l++)
        if (c.front(l) != null && c.front(l)!.set == null) l,
    ].take(2).toList();
    expect(lanes.length, 2);
    final a = await tester.startGesture(
      tester.getCenter(byKey('lane-front-${lanes[0]}')),
      pointer: 1,
    );
    final b = await tester.startGesture(
      tester.getCenter(byKey('lane-front-${lanes[1]}')),
      pointer: 2,
    );
    await a.up();
    await b.up();
    await tester.pump();
    expect(c.occupied, 2);
  });
}
