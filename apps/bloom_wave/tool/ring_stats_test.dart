// temp measurement: compare bloom orders on the pack (stages 1..300), each replayed with its own solver solution
import 'dart:convert';
import 'dart:io';

import 'package:bloom_wave/domain/engine.dart';
import 'package:bloom_wave/domain/solver.dart';
import 'package:flutter_test/flutter_test.dart';

int components(List<int> cells, int w) {
  final set = cells.toSet(), seen = <int>{};
  var n = 0;
  for (final c in cells) {
    if (!seen.add(c)) continue;
    n++;
    final st = [c];
    while (st.isNotEmpty) {
      final i = st.removeLast();
      for (final (dx, dy) in dir8) {
        final x = i % w + dx, y = i ~/ w + dy;
        if (x < 0 || x >= w || y < 0) continue;
        final j = y * w + x;
        if (set.contains(j) && seen.add(j)) st.add(j);
      }
    }
  }
  return n;
}

void main() {
  test('compare orders', () {
    final pack = [
      for (final j in jsonDecode(File('assets/levels/pack-01.json').readAsStringSync()) as List)
        Level.fromJson(j as Map<String, dynamic>),
    ];
    final out = StringBuffer();
    for (final order in BloomOrder.values) {
      bloomOrder = order;
      var levels = 0, events = 0, partial = 0, hidden = 0, multi = 0, comp = 0;
      var cellsN = 0, lonely = 0, ticks = 0, peak = 0;
      double rows = 0;
      for (final l in pack.take(300)) {
        final r = solve(l, l.options, 200000);
        if (r.solvable != true) continue;
        levels++;
        final s = createState(l);
        final w = l.width;
        for (final a in r.solution) {
          final before = s.clone();
          final evs = applyAction(l, s, a, l.options);
          if (s.occupied > peak) peak = s.occupied;
          for (final ev in evs) {
            ticks++;
            for (final b in ev.blooms) {
              events++;
              cellsN += b.cells.length;
              final ring = [
                for (var i = 0; i < before.cell.length; i++)
                  if (before.cell[i] == sprout && l.cells[i] == b.color && before.bornTick[i] < ev.tick) i,
              ];
              if (ring.length > b.cells.length) {
                partial++;
                // would a player, seeing only the board, know where the cutoff falls?
                // visible key: sprouted = nothing, surrounded = bloomed-neighbor count, topDown = position
                final last = b.cells.last;
                final firstSkipped = ring.firstWhere((i) => !b.cells.contains(i));
                final key = switch (order) {
                  BloomOrder.sprouted => (int i) => 0,
                  BloomOrder.surrounded => (int i) => bloomedNeighbors(l, before, i),
                  BloomOrder.topDown || BloomOrder.rowByRow || BloomOrder.cellByCell || BloomOrder.nearest => (int i) => i,
                };
                if (key(last) == key(firstSkipped)) hidden++;
              }
              final c = components(b.cells, w);
              comp += c;
              if (c > 1) multi++;
              final ys = b.cells.map((i) => i ~/ w).toSet();
              rows += ys.length;
              // bloomed cell touching no bloom at all (before or this ring) = pops up alone
              final set = b.cells.toSet();
              for (final i in b.cells) {
                var touch = false;
                for (final (dx, dy) in dir8) {
                  final x = i % w + dx, y = i ~/ w + dy;
                  if (x < 0 || x >= w || y < 0 || y >= l.height) continue;
                  final j = y * w + x;
                  if (before.cell[j] == bloom || set.contains(j)) touch = true;
                }
                if (!touch) lonely++;
              }
            }
          }
        }
      }
      String p(int a, int b) => '${(100 * a / b).toStringAsFixed(1)}%';
      out.writeln('${order.name}: solved $levels/300  blooms $events  ticks $ticks  peakSlots $peak\n'
          '  partial ${p(partial, events)}  cutoff needs hidden info ${p(hidden, partial)}\n'
          '  split into >1 patches ${p(multi, events)}  avg patches ${(comp / events).toStringAsFixed(2)}\n'
          '  cells popping up alone ${p(lonely, cellsN)}  avg cells/bloom ${(cellsN / events).toStringAsFixed(2)}');
    }
    bloomOrder = BloomOrder.sprouted;
    // ignore: avoid_print
    print(out);
  }, timeout: const Timeout(Duration(minutes: 15)));
}
