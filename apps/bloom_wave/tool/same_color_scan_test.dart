// temp: during waves, when a lane front has the same color as an active slot, can it be tapped? why not?
import 'dart:math' as math;

import 'package:bloom_wave/domain/engine.dart';
import 'package:bloom_wave/game/game_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/helpers.dart';

void main() {
  test('scan', () {
    final rng = math.Random(3);
    final reasons = <String, int>{};
    final examples = <String, String>{};
    var chances = 0;
    var nonRealtime = 0;
    for (final l in pack.take(300)) {
      if (!l.options.realtime) nonRealtime++;
      final c = GameController(l, manual: true);
      var guard = 0;
      while (c.status == Status.playing && guard++ < 5000) {
        final s = c.state;
        if (c.active) {
          final colors = {for (final d in s.slots) if (d != null && d.amount > 0) d.color};
          for (var lane = 0; lane < s.lanes.length; lane++) {
            final f = c.front(lane);
            if (f == null || !colors.contains(f.color)) continue;
            chances++;
            if (c.canTap(lane)) {
              reasons['ok'] = (reasons['ok'] ?? 0) + 1;
            } else {
              final why = c.setWaiting(lane)
                  ? 'set'
                  : !l.options.realtime
                  ? 'wait(turn-based)'
                  : 'full(slots ${s.occupied}/${s.slots.length})';
              final key = why.startsWith('full') ? 'full' : why;
              reasons[key] = (reasons[key] ?? 0) + 1;
              examples[key] ??= '${l.id} $why';
            }
          }
        }
        // 무작위로: 넣을 수 있으면 30% 확률로 넣고, 아니면 한 틱
        final can = [for (var i = 0; i < s.lanes.length; i++) if (c.canTap(i) && c.usable(i)) i];
        if (can.isNotEmpty && (!c.active || rng.nextDouble() < 0.3)) {
          c.tap(can[rng.nextInt(can.length)]);
        } else if (c.step() == null) {
          final any = [for (var i = 0; i < s.lanes.length; i++) if (c.canTap(i)) i];
          if (any.isEmpty) break;
          c.tap(any.first);
        }
      }
    }
    // ignore: avoid_print
    print('order ${bloomOrder.name} nonRealtime levels $nonRealtime chances $chances $reasons\n$examples');
  });
}
