// 새 규칙 (2026-12-03, 색 고르기 + 물주기). 씨앗 색 = 피는 꽃 색 = 그림 색.
//   색을 고르고 물을 주면, 이미 핀 칸에 상하좌우로 맞닿은 그 색 덩어리 전체가 핀다.
//   대각선으로만 닿은 덩어리는 다른 색이 먼저 피어 이어 줘야 한다. 물 한도 안에 다 피우면 완성.
// 팩은 tool/flood/flood_levels.dart 가 만든다 (assets/levels/flood-01.json, Level 형식 + water).
import 'dart:collection';
import 'dart:ui' show Color;

import 'engine.dart' show Level;

class FloodStage {
  FloodStage({
    required this.name,
    required this.ko,
    required this.w,
    required this.h,
    required this.colors,
    required this.palette,
    required this.seeds,
    required this.starts,
    required this.opt,
    required this.limit,
  });

  /// 레벨 팩의 한 판. 물 한도가 없는 옛 레벨은 (테스트용) 넉넉히 색 수 × 3
  factory FloodStage.fromLevel(Level l) => FloodStage(
    name: l.id,
    ko: l.meta?.name?.ko ?? l.id,
    w: l.width,
    h: l.height,
    colors: l.palette.length,
    palette: [for (final s in l.palette) _hex(s)],
    seeds: l.cells,
    starts: l.starts,
    opt: l.waterOpt ?? 0,
    limit: l.waterLimit ?? l.palette.length * 3,
  );

  final String name, ko;
  final int w, h, colors, opt, limit;

  /// 색 (씨앗 · 꽃 · 그림 모두 이 색)
  final List<Color> palette;

  /// 칸마다 색 번호 (-1 = 판 밖)
  final List<int> seeds;

  /// 처음부터 핀 칸 (그 칸의 덩어리 전체가 핀다)
  final List<int> starts;
}

Color _hex(String s) =>
    Color(0xFF000000 | int.parse(s.substring(1), radix: 16));

class FloodGame {
  FloodGame(this.stage) : movesLeft = stage.limit {
    final n = stage.w * stage.h;
    region = List.filled(n, -1);
    for (var i = 0; i < n; i++) {
      if (stage.seeds[i] < 0 || region[i] >= 0) continue;
      final id = rColor.length;
      rColor.add(stage.seeds[i]);
      final cells = <int>[];
      final q = Queue<int>()..add(i);
      region[i] = id;
      while (q.isNotEmpty) {
        final c = q.removeFirst();
        cells.add(c);
        for (final j in n4(c)) {
          if (region[j] < 0 && stage.seeds[j] == stage.seeds[i]) {
            region[j] = id;
            q.add(j);
          }
        }
      }
      rCells.add(cells);
    }
    adj = List.generate(rColor.length, (_) => <int>{});
    for (var i = 0; i < n; i++) {
      if (region[i] < 0) continue;
      for (final j in n4(i)) {
        if (region[j] >= 0 && region[j] != region[i])
          adj[region[i]].add(region[j]);
      }
    }
    for (final c in stage.starts) {
      bloomed.add(region[c]);
    }
  }

  final FloodStage stage;
  late final List<int> region;
  final List<int> rColor = [];
  final List<List<int>> rCells = [];
  late final List<Set<int>> adj;

  /// 핀 덩어리
  final Set<int> bloomed = {};
  int movesLeft;
  int get used => stage.limit - movesLeft;

  bool isBloomed(int cell) =>
      region[cell] >= 0 && bloomed.contains(region[cell]);

  Iterable<int> n4(int i) sync* {
    final w = stage.w, x = i % w, y = i ~/ w;
    if (x > 0) yield i - 1;
    if (x < w - 1) yield i + 1;
    if (y > 0) yield i - w;
    if (y < stage.h - 1) yield i + w;
  }

  /// color 로 물을 주면 새로 피는 덩어리
  List<int> absorbable(int color) => [
    for (var r = 0; r < rColor.length; r++)
      if (rColor[r] == color &&
          !bloomed.contains(r) &&
          adj[r].any(bloomed.contains))
        r,
  ];

  /// 아직 안 핀 덩어리가 핀 덩어리에 맞닿았나 (화면에서는 얼음이 녹은 땅)
  bool thawed(int r) => !bloomed.contains(r) && adj[r].any(bloomed.contains);

  /// 이 색은 남은 씨앗·새싹이 없다 (다 피었다)
  bool spent(int color) {
    for (var r = 0; r < rColor.length; r++) {
      if (rColor[r] == color && !bloomed.contains(r)) return false;
    }
    return true;
  }

  int cellCount(List<int> regions) =>
      regions.fold(0, (a, r) => a + rCells[r].length);

  bool get won => bloomed.length == rColor.length;
  bool get lost => !won && movesLeft <= 0;

  /// 물을 준다. 새로 핀 칸과 그 칸이 피는 순서(핀 칸에서 몇 걸음째인지)를 돌려준다
  List<(int cell, int step)> water(int color) {
    if (movesLeft <= 0 || won) return const [];
    final rs = absorbable(color);
    if (rs.isEmpty) return const [];
    movesLeft--;
    final fresh = <int>{for (final r in rs) ...rCells[r]};
    // 이미 핀 칸에 맞닿은 칸부터 한 걸음씩 퍼진다
    final out = <(int, int)>[];
    final seen = <int>{};
    var front = [
      for (final c in fresh)
        if (n4(c).any(isBloomed)) c,
    ];
    seen.addAll(front);
    var step = 0;
    while (front.isNotEmpty) {
      final next = <int>[];
      for (final c in front) {
        out.add((c, step));
        for (final j in n4(c)) {
          if (fresh.contains(j) && seen.add(j)) next.add(j);
        }
      }
      front = next;
      step++;
    }
    bloomed.addAll(rs);
    return out;
  }
}
