// 스테이지별 판 고르기 (난이도 표 만들기): dart run tool/gen_levels.dart
// 몇 판만 다시 고르려면 번호를 준다: dart run tool/gen_levels.dart 10 20
// 스테이지마다 씨앗 후보 [candidates]개로 판을 만들고, 사람처럼 아무렇게나 두는 모의 플레이 [playouts]번으로
// "풀리는 비율"을 재서 계획의 목표(targetWinRate)에 가장 가까운 씨앗을 lib/domain/stage_seeds.dart 에 적는다.
import 'dart:io';
import 'dart:math';

import 'package:sort_for_what/domain/sort.dart';
import 'package:sort_for_what/domain/stage_seeds.dart';

const candidates = 14;
const playouts = 40;

/// 모의 플레이 한 번: 뜻 없는 수는 두지 않고, 같은 것 위로 옮기는 수를 70% 먼저 고른다. 풀면 true
bool playout(SortLevel level, Random rng) {
  final g = SortGame(level);
  for (var step = 0; step < 300; step++) {
    if (g.won) return true;
    if (!g.hasMoves || g.deadEnd) return false;
    final ms = <(int, int)>[];
    for (var a = 0; a < g.pots.length; a++) {
      for (var b = 0; b < g.pots.length; b++) {
        if (!g.canMove(a, b)) continue;
        if (g.pots[b].isEmpty && g.run(a) == g.pots[a].length) continue;
        ms.add((a, b));
      }
    }
    if (ms.isEmpty) return false;
    final onto = ms.where((m) => g.pots[m.$2].isNotEmpty).toList();
    final pick = onto.isNotEmpty && rng.nextDouble() < .7 ? onto : ms;
    final m = pick[rng.nextInt(pick.length)];
    g.move(m.$1, m.$2);
  }
  return false;
}

double winRate(SortLevel level, int seed) {
  final rng = Random(seed);
  var win = 0;
  for (var i = 0; i < playouts; i++) {
    if (playout(level, rng)) win++;
  }
  return win / playouts;
}

void main(List<String> args) {
  final only = {for (final a in args) int.parse(a)};
  final seeds = <int>[];
  final lines = <String>[];
  for (var stage = 1; stage <= tableStages; stage++) {
    if (only.isNotEmpty && !only.contains(stage)) {
      seeds.add(stageSeeds[stage - 1]);
      continue;
    }
    final plan = planFor(stage);
    final target = targetWinRate(stage, plan.tier);
    var best = 0;
    var bestRate = -1.0;
    for (var i = 0; i < candidates; i++) {
      final seed = stage * 1000 + i;
      final rate = winRate(buildSort(stage, plan.colors, seed), seed);
      if (bestRate < 0 || (rate - target).abs() < (bestRate - target).abs()) {
        best = seed;
        bestRate = rate;
      }
    }
    seeds.add(best);
    lines.add('$stage ${plan.colors} ${plan.tier.name} target ${target.toStringAsFixed(2)} got ${bestRate.toStringAsFixed(2)}');
    if (stage % 20 == 0) stderr.writeln('stage $stage');
  }
  final sb = StringBuffer()
    ..writeln('// tool/gen_levels.dart 가 만든다 — 손으로 고치지 않는다.')
    ..writeln('// 스테이지 1~${seeds.length} 의 판 씨앗 (난이도를 재서 고른 것).')
    ..writeln('const stageSeeds = <int>[');
  for (var i = 0; i < seeds.length; i += 10) {
    sb.writeln('  ${seeds.sublist(i, min(i + 10, seeds.length)).join(', ')},');
  }
  sb.writeln('];');
  File('lib/domain/stage_seeds.dart').writeAsStringSync(sb.toString());
  if (only.isEmpty) File('tool/levels_report.txt').writeAsStringSync(lines.join('\n'));
  if (only.isNotEmpty) print(lines.join('\n'));
  print('done');
}
