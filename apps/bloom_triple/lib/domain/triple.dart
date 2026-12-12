// 꽃 세 송이 모으기 규칙·생성기·풀이기 (2026-12-12, 순수 Dart — 앱과 tool/ 이 같은 파일을 쓴다).
//
// 규칙
//  - 화단에 꽃 타일이 여러 겹으로 쌓여 있다. 위 겹 타일에 조금이라도 덮이지 않은 타일만 집을 수 있다.
//  - 집은 타일은 바구니(7칸)로 간다. 같은 꽃 옆에 끼워 넣고, 같은 꽃이 3개 모이면 꽃다발로 사라진다.
//  - 바구니 7칸이 다 차면(사라질 3개가 없으면) 실패. 화단·바구니·꺼낸 줄이 모두 비면 완성.
//  - 아이템: 되돌리기(마지막 집기 취소), 꺼내기(바구니 앞 3개를 위 줄로 빼 둠, 언제든 다시 집을 수 있다), 섞기(화단 꽃 종류를 섞음).
//
// 생성기 (스테이지 번호 → 항상 같은 판)
//  1. 좌우 대칭으로 겹마다 타일 자리를 깐다. 홀수 겹은 반 칸씩 어긋나 아래 겹 4장을 걸친다.
//  2. 위에서부터 하나씩 집어 가는 순서를 무작위로 정하고, 그 순서대로 3개씩 같은 꽃을 넣는다 (그대로면 늘 풀린다).
//  3. 순서에서 [TripleParams.window] 안쪽끼리 꽃을 바꿔 섞는다 → 바구니를 관리해야 풀린다.
//  4. 풀이기로 바구니 7칸 안에서 풀리는지 확인한다. 못 풀면 다시, 끝내 못 찾으면 2번 그대로 쓴다.
// 좌표는 "반 칸" 단위: 타일 하나가 2×2 를 차지한다.
import 'package:core_utils/core_utils.dart';

const trayCap = 7;

class TripleParams {
  const TripleParams({
    required this.cols,
    required this.rows,
    required this.layers,
    required this.types,
    required this.density,
    required this.window,
  });

  /// 맨 아래 겹의 가로·세로 타일 수
  final int cols, rows;
  final int layers;

  /// 꽃 종류 수
  final int types;

  /// 자리를 채우는 비율 (맨 아래 겹은 최소 0.9)
  final double density;

  /// 섞는 폭 (0 = 섞지 않음, 클수록 어렵다)
  final int window;
}

/// 스테이지별 난이도. 처음 10판은 표, 그 뒤는 겹·종류·섞는 폭이 돌아가며 오르내린다 (5판마다 쉬어 가는 판)
TripleParams paramsFor(int stage) {
  const table = [
    TripleParams(cols: 4, rows: 3, layers: 1, types: 3, density: 1, window: 0),
    TripleParams(cols: 4, rows: 4, layers: 2, types: 4, density: .85, window: 2),
    TripleParams(cols: 5, rows: 4, layers: 2, types: 4, density: .85, window: 3),
    TripleParams(cols: 5, rows: 5, layers: 2, types: 5, density: .85, window: 4),
    TripleParams(cols: 5, rows: 5, layers: 3, types: 5, density: .8, window: 4),
    TripleParams(cols: 6, rows: 5, layers: 3, types: 6, density: .8, window: 5),
    TripleParams(cols: 6, rows: 6, layers: 3, types: 6, density: .75, window: 6),
    TripleParams(cols: 6, rows: 6, layers: 3, types: 7, density: .8, window: 6),
    TripleParams(cols: 6, rows: 6, layers: 4, types: 7, density: .75, window: 7),
    TripleParams(cols: 6, rows: 6, layers: 4, types: 8, density: .75, window: 8),
  ];
  if (stage <= table.length) return table[stage < 1 ? 0 : stage - 1];
  final k = stage - table.length;
  final rest = k % 5 == 0; // 쉬어 가는 판
  return TripleParams(
    cols: 6,
    rows: 6,
    layers: rest ? 3 : 3 + (k ~/ 5) % 3,
    types: rest ? 6 : 6 + k % 3,
    density: rest ? .75 : .75 + (k % 4) * .03,
    window: rest ? 4 : 6 + k % 4,
  );
}

class TileSpec {
  TileSpec(this.x, this.y, this.layer, [this.kind = 0]);

  /// 반 칸 단위 위치 (타일 왼쪽 위)
  final int x, y;
  final int layer;

  /// 꽃 종류 (0..7)
  int kind;
}

class TripleLevel {
  TripleLevel(this.stage, this.params, this.tiles)
    : blockers = [
        for (final a in tiles)
          [
            for (var j = 0; j < tiles.length; j++)
              if (tiles[j].layer > a.layer &&
                  (tiles[j].x - a.x).abs() < 2 &&
                  (tiles[j].y - a.y).abs() < 2)
                j,
          ],
      ];
  final int stage;
  final TripleParams params;
  final List<TileSpec> tiles;

  /// 타일마다 그 타일을 덮는 위 겹 타일들
  final List<List<int>> blockers;

  int get cols => params.cols;
  int get rows => params.rows;
}

/// 스테이지 번호 → 판 (같은 번호면 언제나 같은 판)
TripleLevel generateTriple(int stage) {
  final p = paramsFor(stage);
  final rng = SeededRandom(stage * 7919 + 13);
  late List<TileSpec> tiles;
  late List<List<int>> blk;
  List<int>? safe;
  for (var attempt = 0; attempt < 60; attempt++) {
    tiles = _layout(p, rng);
    blk = TripleLevel(stage, p, tiles).blockers;
    final n = tiles.length;
    // 위에서부터 집어 가는 무작위 순서
    final gone = List.filled(n, false);
    final order = <int>[];
    for (var k = 0; k < n; k++) {
      final free = [
        for (var i = 0; i < n; i++)
          if (!gone[i] && blk[i].every((j) => gone[j])) i,
      ];
      final i = free[rng.nextInt(free.length)];
      gone[i] = true;
      order.add(i);
    }
    final groupKinds = rng.shuffle([
      for (var g = 0; g < n ~/ 3; g++) g % p.types,
    ]);
    final kinds = List.filled(n, 0);
    for (var k = 0; k < n; k++) {
      kinds[order[k]] = groupKinds[k ~/ 3];
    }
    safe = List.of(kinds);
    if (p.window > 0) {
      for (var s = 0; s < n; s++) {
        final i = rng.nextInt(n), j = i + 1 + rng.nextInt(p.window);
        if (j >= n) continue;
        final a = order[i], b = order[j];
        final t = kinds[a];
        kinds[a] = kinds[b];
        kinds[b] = t;
      }
    }
    if (p.window == 0 || solveTriple(blk, kinds)) {
      for (var i = 0; i < n; i++) {
        tiles[i].kind = kinds[i];
      }
      return _withKindsShuffled(stage, p, tiles, rng);
    }
  }
  for (var i = 0; i < tiles.length; i++) {
    tiles[i].kind = safe![i];
  }
  return _withKindsShuffled(stage, p, tiles, rng);
}

/// 꽃 종류 번호를 판마다 다른 꽃 그림에 대응시킨다 (판마다 등장하는 꽃이 다르게)
TripleLevel _withKindsShuffled(
  int stage,
  TripleParams p,
  List<TileSpec> tiles,
  SeededRandom rng,
) {
  final map = rng.shuffle([for (var i = 0; i < 8; i++) i]);
  for (final t in tiles) {
    t.kind = map[t.kind];
  }
  return TripleLevel(stage, p, tiles);
}

/// 좌우 대칭 자리 깔기. 타일 수는 3의 배수로 맞춘다 (맨 위 겹에서 뺀다)
List<TileSpec> _layout(TripleParams p, SeededRandom rng) {
  final pos = <TileSpec>[];
  for (var l = 0; l < p.layers; l++) {
    final o = l % 2, cc = p.cols - o, rr = p.rows - o;
    final d = l == 0 ? (p.density > .9 ? p.density : .9) : p.density - l * .08;
    for (var y = 0; y < rr; y++) {
      for (var x = 0; x < (cc + 1) ~/ 2; x++) {
        if (rng.nextDouble() >= d) continue;
        pos.add(TileSpec(2 * x + o, 2 * y + o, l));
        final mx = cc - 1 - x;
        if (mx != x) pos.add(TileSpec(2 * mx + o, 2 * y + o, l));
      }
    }
  }
  while (pos.length % 3 != 0 || pos.length < 6) {
    if (pos.length < 6) {
      pos.add(TileSpec(0, 0, p.layers));
      continue;
    }
    final top = pos.map((t) => t.layer).reduce((a, b) => a > b ? a : b);
    final ids = [
      for (var i = 0; i < pos.length; i++)
        if (pos[i].layer == top) i,
    ];
    pos.removeAt(ids[rng.nextInt(ids.length)]);
  }
  return pos;
}

/// 바구니 [tray]칸 안에서 다 모을 수 있나 (깊이 우선, 노드 [budget]개까지 — 넘으면 못 푼 것으로 본다).
/// [path] 를 주면 풀린 집기 순서를 담는다
bool solveTriple(
  List<List<int>> blk,
  List<int> kinds, {
  int tray = trayCap,
  int budget = 20000,
  List<int>? path,
}) {
  final n = kinds.length;
  final gone = List.filled(n, false);
  final cnt = List.filled(8, 0);
  var nodes = 0;
  bool free(int i) => !gone[i] && blk[i].every((j) => gone[j]);
  bool rec(int left, int inTray) {
    if (left == 0) return true;
    if (++nodes > budget) return false;
    final c = [
      for (var i = 0; i < n; i++)
        if (free(i)) i,
    ]..sort((a, b) => cnt[kinds[b]] - cnt[kinds[a]]);
    final seen = <int>{};
    var tried = 0;
    for (final i in c) {
      final k = kinds[i];
      // 바구니에 없는 같은 꽃은 하나만 시도
      if (seen.contains(k) && cnt[k] == 0) continue;
      seen.add(k);
      if (++tried > 4) break;
      gone[i] = true;
      path?.add(i);
      cnt[k]++;
      var m = inTray + 1;
      final full = cnt[k] == 3;
      if (full) {
        cnt[k] = 0;
        m -= 3;
      }
      if (m < tray && rec(left - 1, m)) return true;
      cnt[k] = full ? 2 : cnt[k] - 1;
      gone[i] = false;
      path?.removeLast();
    }
    return false;
  }

  return rec(n, 0);
}

enum TileState { board, tray, held, gone }

/// 집기 결과
class PickResult {
  const PickResult(this.matched);

  /// 꽃다발로 사라진 타일 (없으면 빈 목록)
  final List<int> matched;
}

class _Snap {
  _Snap(this.st, this.kinds, this.tray, this.held);
  final List<TileState> st;
  final List<int> kinds, tray, held;
}

class TripleGame {
  TripleGame(this.level) {
    reset();
  }
  final TripleLevel level;

  late List<TileState> st;
  late List<int> kinds;

  /// 바구니 (같은 꽃끼리 붙어 있다)
  final List<int> tray = [];

  /// 꺼내 둔 줄 (최대 3개)
  final List<int> held = [];
  final List<_Snap> _hist = [];

  int get total => level.tiles.length;
  int get bouquets => st.where((s) => s == TileState.gone).length ~/ 3;

  void reset() {
    st = List.filled(total, TileState.board);
    kinds = [for (final t in level.tiles) t.kind];
    tray.clear();
    held.clear();
    _hist.clear();
  }

  bool isFree(int i) =>
      st[i] == TileState.held ||
      (st[i] == TileState.board &&
          level.blockers[i].every((j) => st[j] != TileState.board));

  bool get won => st.every((s) => s == TileState.gone);

  /// 바구니가 다 찼다 (실패)
  bool get stuck => tray.length >= trayCap;

  PickResult? pick(int i) {
    if (stuck || !isFree(i)) return null;
    _hist.add(_Snap(List.of(st), List.of(kinds), List.of(tray), List.of(held)));
    held.remove(i);
    st[i] = TileState.tray;
    final k = kinds[i];
    final last = tray.lastIndexWhere((j) => kinds[j] == k);
    tray.insert(last + 1, i);
    final same = [for (final j in tray) if (kinds[j] == k) j];
    if (same.length < 3) return const PickResult([]);
    for (final j in same) {
      st[j] = TileState.gone;
    }
    tray.removeWhere(same.contains);
    return PickResult(same);
  }

  bool get canUndo => _hist.isNotEmpty;
  void undo() {
    final h = _hist.removeLast();
    st = h.st;
    kinds = h.kinds;
    tray
      ..clear()
      ..addAll(h.tray);
    held
      ..clear()
      ..addAll(h.held);
  }

  bool get canTakeOut => held.isEmpty && tray.isNotEmpty;

  /// 바구니 앞 3개를 꺼내 둔다
  void takeOut() {
    final n = tray.length < 3 ? tray.length : 3;
    final out = tray.sublist(0, n);
    tray.removeRange(0, n);
    for (final i in out) {
      st[i] = TileState.held;
    }
    held.addAll(out);
    _hist.clear(); // 꺼내기는 되돌리지 않는다
  }

  bool get canShuffle =>
      st.where((s) => s == TileState.board).length > 1;

  /// 화단 타일의 꽃 종류를 섞는다
  void shuffle(SeededRandom rng) {
    final ids = [
      for (var i = 0; i < total; i++)
        if (st[i] == TileState.board) i,
    ];
    final ks = rng.shuffle([for (final i in ids) kinds[i]]);
    for (var k = 0; k < ids.length; k++) {
      kinds[ids[k]] = ks[k];
    }
    _hist.clear();
  }
}
