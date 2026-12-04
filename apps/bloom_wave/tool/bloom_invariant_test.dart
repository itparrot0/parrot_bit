// temp: random play on the pack under BLOOM_ORDER, checking engine invariants after every tick
import 'dart:math' as math;

import 'package:bloom_wave/domain/engine.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/helpers.dart';

void main() {
  test('invariants', () {
    final rng = math.Random(7);
    var ticks = 0, slotBlooms = 0, multiSlotTicks = 0;
    for (final l in pack.take(300)) {
      for (var run = 0; run < 3; run++) {
        final s = createState(l);
        var guard = 0;
        while (s.status == Status.playing && guard++ < 20000) {
          final acts = legalActions(s, l.options);
          if (acts.isEmpty) break;
          final a = acts[rng.nextInt(acts.length)];
          if (a is Deploy) {
            deployGroup(l, s, a.lane);
            continue;
          }
          final before = s.clone();
          final ev = tick(l, s);
          ticks++;
          final seen = <int>{};
          for (final b in ev.blooms) {
            slotBlooms++;
            expect(b.cells.length, 1, reason: '${l.id} one cell per slot');
            final i = b.cells.single;
            expect(seen.add(i), isTrue, reason: '${l.id} same cell twice');
            expect(before.cell[i], sprout, reason: '${l.id} bloomed a non-sprout');
            expect(before.bornTick[i], lessThan(ev.tick), reason: '${l.id} fresh sprout');
            expect(l.cells[i], b.color, reason: '${l.id} wrong color');
            expect(before.slots[b.slot]!.color, b.color);
          }
          if (ev.blooms.length > 1) multiSlotTicks++;
          // 개화하지 않은 활성 슬롯은 그 색에 피울 수 있는 칸이 없었어야 한다
          for (var si = 0; si < before.slots.length; si++) {
            final d = before.slots[si];
            if (d == null || ev.blooms.any((b) => b.slot == si)) continue;
            final avail = [
              for (var i = 0; i < l.cells.length; i++)
                if (before.cell[i] == sprout && l.cells[i] == d.color && before.bornTick[i] < ev.tick &&
                    !seen.contains(i)) i,
            ];
            expect(avail, isEmpty, reason: '${l.id} slot $si idle with sprouts');
          }
          final counts = List.filled(l.palette.length, 0);
          var remaining = 0;
          for (var i = 0; i < s.cell.length; i++) {
            if (s.cell[i] == sprout) counts[l.cells[i]]++;
            if (s.cell[i] == seed || s.cell[i] == sprout) remaining++;
          }
          expect(s.sproutCount.toList(), counts, reason: '${l.id} sproutCount');
          expect(s.remaining, remaining, reason: '${l.id} remaining');
        }
      }
    }
    // ignore: avoid_print
    print('order ${bloomOrder.name}: ticks $ticks slotBlooms $slotBlooms ticks with 2+ slots $multiSlotTicks');
  }, timeout: const Timeout(Duration(minutes: 10)));
}
