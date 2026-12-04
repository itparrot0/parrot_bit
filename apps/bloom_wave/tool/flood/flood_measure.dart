// 새 규칙 시험 측정 (2026-12-02): "색 고르기 + 물주기", 물 한 번에 맞닿은 같은 색 덩어리 전체, 4방향.
//   dart run tool/flood/flood_measure.dart [최대 한 변=16] [A* 노드 한도=400000]
// 그림마다: 덩어리 수, 섬(상하좌우로 안 이어진 조각) 수, 최소 물주기(A*), 욕심내기(가장 많이 피는 색),
// 무작위 플레이 평균을 잰다.
import 'dart:collection';
import 'dart:io';
import 'dart:math' as math;

import '../levelgen/src/art_gen.dart';
import '../levelgen/src/art_source.dart';

class Board {
  Board(this.name, this.w, this.h, this.cells, this.colors);
  final String name;
  final int w, h, colors;
  final List<int> cells; // -1 빈 칸

  late final List<int> region; // 칸 → 덩어리 번호
  late final List<int> rColor, rSize;
  late final List<List<int>> adj;
  late final List<int> starts; // 처음부터 핀 덩어리
  int islands = 0;

  void build() {
    region = List.filled(w * h, -1);
    rColor = [];
    rSize = [];
    for (var i = 0; i < w * h; i++) {
      if (cells[i] < 0 || region[i] >= 0) continue;
      final id = rColor.length;
      rColor.add(cells[i]);
      var n = 0;
      final q = Queue<int>()..add(i);
      region[i] = id;
      while (q.isNotEmpty) {
        final c = q.removeFirst();
        n++;
        for (final j in _n4(c)) {
          if (region[j] < 0 && cells[j] == cells[i]) {
            region[j] = id;
            q.add(j);
          }
        }
      }
      rSize.add(n);
    }
    final sets = List.generate(rColor.length, (_) => <int>{});
    for (var i = 0; i < w * h; i++) {
      if (region[i] < 0) continue;
      for (final j in _n4(i)) {
        if (region[j] >= 0 && region[j] != region[i])
          sets[region[i]].add(region[j]);
      }
    }
    adj = [for (final s in sets) s.toList()];
    // 시작: 그림 가운데에 가장 가까운 칸의 덩어리 + 상하좌우로 안 이어진 조각마다 그 조각 가운데 덩어리
    final comp = List.filled(rColor.length, -1);
    final comps = <List<int>>[];
    for (var r = 0; r < rColor.length; r++) {
      if (comp[r] >= 0) continue;
      final list = <int>[];
      final q = Queue<int>()..add(r);
      comp[r] = comps.length;
      while (q.isNotEmpty) {
        final c = q.removeFirst();
        list.add(c);
        for (final d in adj[c]) {
          if (comp[d] < 0) {
            comp[d] = comps.length;
            q.add(d);
          }
        }
      }
      comps.add(list);
    }
    starts = [];
    for (final list in comps) {
      final cs = [
        for (var i = 0; i < w * h; i++)
          if (region[i] >= 0 && list.contains(region[i])) i,
      ];
      final cx = cs.map((i) => i % w).reduce((a, b) => a + b) / cs.length;
      final cy = cs.map((i) => i ~/ w).reduce((a, b) => a + b) / cs.length;
      var best = cs.first;
      var bd = double.infinity;
      for (final i in cs) {
        final d = math.pow(i % w - cx, 2) + math.pow(i ~/ w - cy, 2).toDouble();
        if (d < bd) {
          bd = d;
          best = i;
        }
      }
      starts.add(region[best]);
    }
    islands = comps.length - 1;
  }

  Iterable<int> _n4(int i) sync* {
    final x = i % w, y = i ~/ w;
    if (x > 0) yield i - 1;
    if (x < w - 1) yield i + 1;
    if (y > 0) yield i - w;
    if (y < h - 1) yield i + w;
  }

  int get regions => rColor.length;
}

/// 덩어리 집합 (비트)
class Set64 {
  Set64(int n) : words = List.filled((n + 63) >> 6, 0);
  Set64.of(this.words);
  final List<int> words;
  bool has(int i) => (words[i >> 6] >> (i & 63)) & 1 == 1;
  void add(int i) => words[i >> 6] |= 1 << (i & 63);
  Set64 copy() => Set64.of(List.of(words));
  String get key => words.join(',');
}

/// color 로 물을 주면 새로 피는 덩어리들
List<int> absorb(Board b, Set64 s, int color) {
  final out = <int>[];
  for (var r = 0; r < b.regions; r++) {
    if (s.has(r) || b.rColor[r] != color) continue;
    for (final d in b.adj[r]) {
      if (s.has(d)) {
        out.add(r);
        break;
      }
    }
  }
  return out;
}

bool done(Board b, Set64 s) {
  for (var r = 0; r < b.regions; r++) {
    if (!s.has(r)) return false;
  }
  return true;
}

/// 하한: max(남은 색 수, 덩어리 그래프에서 가장 먼 덩어리까지 거리)
int lower(Board b, Set64 s) {
  final dist = List.filled(b.regions, -1);
  final q = Queue<int>();
  final left = <int>{};
  for (var r = 0; r < b.regions; r++) {
    if (s.has(r)) {
      dist[r] = 0;
      q.add(r);
    } else {
      left.add(b.rColor[r]);
    }
  }
  var far = 0;
  while (q.isNotEmpty) {
    final c = q.removeFirst();
    for (final d in b.adj[c]) {
      if (dist[d] < 0) {
        dist[d] = dist[c] + 1;
        far = math.max(far, dist[d]);
        q.add(d);
      }
    }
  }
  return math.max(left.length, far);
}

Set64 initial(Board b) {
  final s = Set64(b.regions);
  for (final r in b.starts) {
    s.add(r);
  }
  return s;
}

int cellsOf(Board b, List<int> rs) => rs.fold(0, (a, r) => a + b.rSize[r]);

/// 욕심내기: 매번 가장 많은 칸이 피는 색
int greedy(Board b, [List<int>? path]) {
  final s = initial(b);
  var moves = 0;
  while (!done(b, s)) {
    var best = -1, bc = -1;
    List<int> bestRs = const [];
    for (var c = 0; c < b.colors; c++) {
      final rs = absorb(b, s, c);
      final n = cellsOf(b, rs);
      if (n > bc) {
        bc = n;
        best = c;
        bestRs = rs;
      }
    }
    if (best < 0 || bestRs.isEmpty) return -1;
    for (final r in bestRs) {
      s.add(r);
    }
    path?.add(best);
    moves++;
  }
  return moves;
}

/// 무작위: 피는 칸이 있는 색 중 아무거나
double randomPlay(Board b, math.Random rng, int runs) {
  var total = 0;
  for (var k = 0; k < runs; k++) {
    final s = initial(b);
    var moves = 0;
    while (!done(b, s)) {
      final opts = <List<int>>[];
      for (var c = 0; c < b.colors; c++) {
        final rs = absorb(b, s, c);
        if (rs.isNotEmpty) opts.add(rs);
      }
      for (final r in opts[rng.nextInt(opts.length)]) {
        s.add(r);
      }
      moves++;
    }
    total += moves;
  }
  return total / runs;
}

/// 무작위 플레이어 클리어율. total: 전체 물주기 한도, budget: 색별 한도(null 이면 없음)
double randomClear(
  Board b,
  math.Random rng,
  int runs,
  int total,
  List<int>? budget,
) {
  var ok = 0;
  for (var k = 0; k < runs; k++) {
    final s = initial(b);
    final left = budget == null ? null : List.of(budget);
    var moves = 0;
    while (!done(b, s) && moves < total) {
      final opts = <(int, List<int>)>[];
      for (var c = 0; c < b.colors; c++) {
        if (left != null && left[c] == 0) continue;
        final rs = absorb(b, s, c);
        if (rs.isNotEmpty) opts.add((c, rs));
      }
      if (opts.isEmpty) break;
      final (c, rs) = opts[rng.nextInt(opts.length)];
      for (final r in rs) {
        s.add(r);
      }
      if (left != null) left[c]--;
      moves++;
    }
    if (done(b, s)) ok++;
  }
  return ok / runs;
}

/// A*: 최소 물주기 순서(색 목록). 한도를 넘으면 null
List<int>? optimal(Board b, int limit) {
  final start = initial(b);
  final g = <String, int>{start.key: 0};
  final parent = <String, (String, int)>{};
  // 버킷 큐 (f 값별)
  final buckets = <int, List<Set64>>{};
  void push(Set64 s, int f) => (buckets[f] ??= []).add(s);
  push(start, lower(b, start));
  var nodes = 0;
  var f = 0;
  while (true) {
    while (buckets[f] == null || buckets[f]!.isEmpty) {
      f++;
      if (f > 400) return null;
    }
    final s = buckets[f]!.removeLast();
    final gs = g[s.key]!;
    if (done(b, s)) {
      final path = <int>[];
      var k = s.key;
      while (parent[k] != null) {
        path.add(parent[k]!.$2);
        k = parent[k]!.$1;
      }
      return path.reversed.toList();
    }
    if (++nodes > limit) return null;
    for (var c = 0; c < b.colors; c++) {
      final rs = absorb(b, s, c);
      if (rs.isEmpty) continue;
      final t = s.copy();
      for (final r in rs) {
        t.add(r);
      }
      final k = t.key;
      final old = g[k];
      if (old != null && old <= gs + 1) continue;
      g[k] = gs + 1;
      parent[k] = (s.key, c);
      push(t, gs + 1 + lower(b, t));
    }
  }
}

Board? boardOf(ArtSource a, int maxSide) {
  final h = a.rows.length;
  final w = a.rows.map((r) => r.length).reduce(math.max);
  if (math.max(w, h) > maxSide) return null;
  final keys = [for (final p in a.palette) p.split('=').first];
  final cells = <int>[];
  for (final r in a.rows) {
    for (var x = 0; x < w; x++) {
      final ch = x < r.length ? r[x] : '.';
      cells.add(keys.indexOf(ch)); // '.' → -1
    }
  }
  final used = cells.where((c) => c >= 0).toSet().toList()..sort();
  if (used.length < 2) return null;
  final remap = {for (var k = 0; k < used.length; k++) used[k]: k};
  return Board(a.name, w, h, [
    for (final c in cells) c < 0 ? -1 : remap[c]!,
  ], used.length)..build();
}

void main(List<String> args) {
  final maxSide = args.isNotEmpty ? int.parse(args[0]) : 16;
  final limit = args.length > 1 ? int.parse(args[1]) : 400000;
  final rng = math.Random(1);
  final arts = [...artSources, ...generatedArts()];
  final rows = <String>[
    'name,w,h,colors,regions,islands,opt,greedy,random,gap,rTotal0,rTotal1,rBudget,budget',
  ];
  final gaps = <int, int>{};
  var unknown = 0;
  for (final a in arts) {
    final b = boardOf(a, maxSide);
    if (b == null) continue;
    final sw = Stopwatch()..start();
    final path = optimal(b, limit);
    final opt = path?.length;
    final gr = greedy(b);
    final rnd = randomPlay(b, rng, 100);
    final gap = opt == null ? null : gr - opt;
    if (gap == null) {
      unknown++;
    } else {
      gaps[gap] = (gaps[gap] ?? 0) + 1;
    }
    String pct(double v) => (v * 100).round().toString();
    var extra = ',?,?,?,';
    if (path != null) {
      final budget = List.filled(b.colors, 0);
      for (final c in path) {
        budget[c]++;
      }
      extra =
          ',${pct(randomClear(b, rng, 200, opt!, null))},${pct(randomClear(b, rng, 200, opt + 1, null))},'
          '${pct(randomClear(b, rng, 200, 999, budget))},${budget.join(' ')}';
    }
    final line =
        '${b.name},${b.w},${b.h},${b.colors},${b.regions},${b.islands},${opt ?? '?'},$gr,${rnd.toStringAsFixed(1)},${gap ?? '?'}$extra';
    rows.add(line);
    stdout.writeln('$line   (${sw.elapsedMilliseconds}ms)');
  }
  File('tool/flood/out.csv').writeAsStringSync('${rows.join('\n')}\n');
  final keys = gaps.keys.toList()..sort();
  stdout.writeln('\narts ${rows.length - 1}, A* gave up $unknown');
  stdout.writeln(
    'greedy - optimal: ${[for (final k in keys) '$k→${gaps[k]}'].join('  ')}',
  );
}
