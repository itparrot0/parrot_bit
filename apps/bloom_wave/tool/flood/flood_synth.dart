// 새 규칙 시험 (2026-12-02): 그림 대신 무작위로 뭉친 씨앗 배치에서 퍼즐 깊이가 나오나
//   dart run tool/flood/flood_synth.dart
import 'dart:math' as math;

import 'flood_measure.dart';

Board synth(int w, int h, int colors, double stick, math.Random rng) {
  final cells = List.filled(w * h, 0);
  for (var i = 0; i < w * h; i++) {
    final x = i % w, y = i ~/ w;
    final nb = [if (x > 0) cells[i - 1], if (y > 0) cells[i - w]];
    cells[i] = nb.isNotEmpty && rng.nextDouble() < stick
        ? nb[rng.nextInt(nb.length)]
        : rng.nextInt(colors);
  }
  return Board('synth', w, h, cells, colors)..build();
}

void main() {
  final rng = math.Random(7);
  for (final (w, colors) in [(10, 4), (10, 5), (12, 4), (12, 5), (14, 5)]) {
    for (final stick in [0.0, 0.3, 0.5]) {
      final rate0 = <double>[],
          rate1 = <double>[],
          opts = <int>[],
          regs = <int>[];
      var gave = 0;
      for (var k = 0; k < 8; k++) {
        final b = synth(w, w, colors, stick, rng);
        final p = optimal(b, 300000);
        if (p == null) {
          gave++;
          continue;
        }
        opts.add(p.length);
        regs.add(b.regions);
        rate0.add(randomClear(b, rng, 200, p.length, null));
        rate1.add(randomClear(b, rng, 200, p.length + 2, null));
      }
      double avg(List<num> v) =>
          v.isEmpty ? 0 : v.fold<num>(0, (a, b) => a + b) / v.length;
      // ignore: avoid_print
      print(
        '${w}x$w colors $colors stick $stick: regions ${avg(regs).round()} opt ${avg(opts).toStringAsFixed(1)} '
        'random clear @opt ${(avg(rate0) * 100).round()}%  @opt+2 ${(avg(rate1) * 100).round()}%  (A* gave up $gave/8)',
      );
    }
  }
}
