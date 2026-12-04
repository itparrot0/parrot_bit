// temp: during a wave, tap another lane whose front drop has the same color
import 'package:bloom_wave/save/save_store.dart';
import 'package:bloom_wave/screens/game_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/helpers.dart';

void main() {
  for (final n in [1, 2]) {
    testWidgets('stage $n', (tester) async {
      await phone(tester);
      final h = Harness(
        data: SaveData(unlocked: n, cleared: {for (final l in pack.take(n - 1)) l.id}),
      );
      await tester.pumpWidget(h.app);
      await tester.pump();
      await tester.tap(byKey('btn-start'));
      await advance(tester, 400);
      for (var i = 0; i < 5; i++) {
        final ok = [byKey('btn-tutorial-ok'), byKey('btn-difficulty-ok')]
            .where((f) => f.evaluate().isNotEmpty);
        if (ok.isEmpty) break;
        await tester.tap(ok.first);
        await advance(tester, 300);
      }
      final g = tester.state<GameScreenState>(find.byType(GameScreen));
      final c = g.controller..manual = false;
      final s = c.state;
      final lanes = s.lanes;
      // print fronts
      // ignore: avoid_print
      print('stage $n realtime ${c.options.realtime} fronts ${[for (var l = 0; l < lanes.length; l++) c.front(l) == null ? '-' : '${c.front(l)!.color}:${c.front(l)!.amount}${c.front(l)!.set != null ? 's' : ''}${c.usable(l) ? '' : 'x'}']}');
      final first = [for (var l = 0; l < lanes.length; l++) if (c.usable(l) && c.front(l)!.set == null) l].first;
      final color = c.front(first)!.color;
      await tester.tap(byKey('lane-front-$first'));
      await advance(tester, 700);
      // ignore: avoid_print
      print('  tapped lane $first color $color -> slots ${[for (final d in s.slots) d == null ? '_' : '${d.color}:${d.amount}']} active ${c.active}');
      // 같은 색이 맨 앞인 다른 줄
      final same = [for (var l = 0; l < lanes.length; l++) if (l != first && c.front(l)?.color == color) l];
      // ignore: avoid_print
      print('  same-color lanes now $same, canTap ${[for (final l in same) c.canTap(l)]}');
      for (final l in same) {
        final before = c.occupied;
        await tester.tap(byKey('lane-front-$l'));
        await tester.pump();
        // ignore: avoid_print
        print('  UI tap $l -> occupied $before -> ${c.occupied}, locked ${g.lanesLocked}');
        for (var k = 0; k < 6; k++) {
          await advance(tester, 500);
          // ignore: avoid_print
          print('    +${(k + 1) * 500}ms slots ${[for (final d in s.slots) d == null ? '_' : '${d.color}:${d.amount}']}');
        }
        break;
      }
    });
  }
}
