// 화분 정리 규칙·생성기·풀이기 (2026-12-12, 순수 Dart — 앱과 tool/ 이 같은 파일을 쓴다).
//
// 규칙
//  - 화분마다 꽃이 아래에서 위로 꽂혀 있다 (한 화분에 [potCap]송이까지).
//  - 화분을 골라 다른 화분으로 옮기면 맨 위 꽃이 옮겨 간다. 맨 위에 같은 꽃이 붙어 있으면 들어갈 수 있는 만큼 한꺼번에.
//  - 빈 화분이나, 맨 위가 같은 꽃인 화분에만 놓을 수 있다.
//  - 한 화분이 같은 꽃 [potCap]송이로 차면 완성 (더 옮길 수 없다). 꽃이 든 화분이 모두 완성되면 스테이지 완성.
//  - 옮길 수 있는 곳이 하나도 없으면 막힘 (되돌리기·화분 추가로 이어 할 수 있다).
//
// 생성기 (스테이지 번호 → 항상 같은 판)
//  꽃 종류마다 [potCap]송이를 무작위로 섞어 화분에 채우고 빈 화분 2개를 더한다.
//  처음부터 완성된 화분이 있거나, 풀이기가 풀지 못하는 판은 버리고 다시 섞는다.
import 'package:core_utils/core_utils.dart';

const potCap = 4;

/// 처음 빈 화분 수
const emptyPots = 2;

/// 화분 추가 아이템으로 늘릴 수 있는 화분 수 (한 판에)
const maxExtraPots = 1;

/// 종류는 7가지까지 (그림이 빨강·주황·노랑·초록·파랑·보라·분홍 7색이라서, 2026-12-12)
const maxKinds = 7;

/// 스테이지별 꽃 종류 수: 3 → 7 로 늘고, 그 뒤로는 7 (5판마다 6종으로 쉬어 간다)
int colorsFor(int stage) {
  if (stage <= 1) return 3;
  if (stage <= 3) return 4;
  if (stage <= 6) return 5;
  if (stage <= 10) return 6;
  if (stage <= 15) return 7;
  final k = stage - 15;
  return k % 5 == 0 ? 6 : maxKinds;
}

class SortLevel {
  SortLevel(this.stage, this.pots);
  final int stage;

  /// 화분마다 꽃 종류 (아래 → 위)
  final List<List<int>> pots;

  int get colors =>
      {for (final p in pots) ...p}.length;
}

/// 스테이지 번호 → 판 (같은 번호면 언제나 같은 판)
SortLevel generateSort(int stage) {
  final n = colorsFor(stage);
  final rng = SeededRandom(stage * 104729 + 7);
  late List<List<int>> pots;
  for (var attempt = 0; attempt < 200; attempt++) {
    final all = rng.shuffle([
      for (var c = 0; c < n; c++)
        for (var k = 0; k < potCap; k++) c,
    ]);
    pots = [
      for (var p = 0; p < n; p++) all.sublist(p * potCap, (p + 1) * potCap),
      for (var e = 0; e < emptyPots; e++) <int>[],
    ];
    if (pots.any((p) => p.isNotEmpty && p.every((c) => c == p.first))) {
      continue;
    }
    if (solveSort(pots) != null) break;
  }
  // 판마다 등장하는 꽃 그림을 다르게
  final map = rng.shuffle([for (var i = 0; i < maxKinds; i++) i]);
  return SortLevel(stage, [
    for (final p in pots) [for (final c in p) map[c]],
  ]);
}

/// 풀리면 찾은 해법의 옮김 수 (가장 짧다는 보장은 없다), 못 풀면 null.
/// 같은 배치(화분 순서 무시)는 한 번만 본다. [limit] 개 배치를 넘게 보면 못 푼 것으로 친다
int? solveSort(List<List<int>> start, {int cap = potCap, int limit = 150000}) {
  final seen = <String>{};
  bool full(List<int> p) => p.length == cap && p.every((c) => c == p.first);
  String key(List<List<int>> ps) =>
      (ps.map((p) => p.join(',')).toList()..sort()).join('|');
  int? rec(List<List<int>> ps, int depth) {
    if (ps.every((p) => p.isEmpty || full(p))) return depth;
    if (seen.length > limit || !seen.add(key(ps))) return null;
    final moves = <(int, int, bool)>[];
    for (var i = 0; i < ps.length; i++) {
      final a = ps[i];
      if (a.isEmpty || full(a)) continue;
      final c = a.last;
      for (var j = 0; j < ps.length; j++) {
        if (i == j) continue;
        final b = ps[j];
        if (b.length == cap || (b.isNotEmpty && b.last != c)) continue;
        // 한 가지 꽃만 든 화분을 빈 화분으로 옮기는 것은 의미가 없다
        if (b.isEmpty && a.every((x) => x == c)) continue;
        moves.add((i, j, b.isEmpty));
      }
    }
    // 같은 꽃 위로 먼저
    moves.sort((p, q) => (p.$3 ? 1 : 0) - (q.$3 ? 1 : 0));
    for (final (i, j, _) in moves) {
      final a = ps[i], b = ps[j], c = a.last;
      var run = 1;
      while (run < a.length && a[a.length - 1 - run] == c) {
        run++;
      }
      final m = run < cap - b.length ? run : cap - b.length;
      final next = List.of(ps);
      next[i] = a.sublist(0, a.length - m);
      next[j] = [...b, for (var k = 0; k < m; k++) c];
      final r = rec(next, depth + 1);
      if (r != null) return r;
    }
    return null;
  }

  return rec(start, 0);
}

class SortGame {
  SortGame(this.level) {
    reset();
  }
  final SortLevel level;

  /// 꽃 id 마다 종류 (id 는 화면에서 꽃 하나를 따라가는 데 쓴다)
  late final List<int> kind = [for (final p in level.pots) ...p];

  /// 화분마다 꽃 id (아래 → 위)
  late List<List<int>> pots;
  final List<List<List<int>>> _hist = [];
  int extraPots = 0;
  int moves = 0;

  void reset() {
    var id = 0;
    pots = [
      for (final p in level.pots) [for (final _ in p) id++],
    ];
    _hist.clear();
    extraPots = 0;
    moves = 0;
  }

  /// 같은 꽃 [potCap]송이로 찼나
  bool full(int i) {
    final p = pots[i];
    return p.length == potCap && p.every((f) => kind[f] == kind[p.first]);
  }

  /// 맨 위에 붙어 있는 같은 꽃 수
  int run(int i) {
    final p = pots[i];
    if (p.isEmpty) return 0;
    final c = kind[p.last];
    var r = 1;
    while (r < p.length && kind[p[p.length - 1 - r]] == c) {
      r++;
    }
    return r;
  }

  /// 골라도 되는 화분인가 (꽃이 있고 아직 완성 전)
  bool selectable(int i) => pots[i].isNotEmpty && !full(i);

  bool canMove(int a, int b) {
    if (a == b || !selectable(a)) return false;
    final to = pots[b];
    return to.length < potCap &&
        (to.isEmpty || kind[to.last] == kind[pots[a].last]);
  }

  /// a → b 로 옮긴다. 옮긴 꽃 수 (못 옮기면 0)
  int move(int a, int b) {
    if (!canMove(a, b)) return 0;
    _hist.add([for (final p in pots) List.of(p)]);
    final m = run(a) < potCap - pots[b].length
        ? run(a)
        : potCap - pots[b].length;
    final from = pots[a];
    pots[b].addAll(from.sublist(from.length - m));
    from.removeRange(from.length - m, from.length);
    moves++;
    return m;
  }

  int get done => [for (var i = 0; i < pots.length; i++) if (full(i)) i].length;
  int get colors => level.colors;

  bool get won =>
      [for (var i = 0; i < pots.length; i++) pots[i].isEmpty || full(i)]
          .every((v) => v);

  bool get hasMoves {
    for (var a = 0; a < pots.length; a++) {
      for (var b = 0; b < pots.length; b++) {
        if (canMove(a, b)) return true;
      }
    }
    return false;
  }

  bool get canUndo => _hist.isNotEmpty;
  void undo() {
    pots = _hist.removeLast();
    moves++;
  }

  bool get canAddPot => extraPots < maxExtraPots;
  void addPot() {
    pots.add([]);
    extraPots++;
    // 화분이 늘어난 뒤로는 되돌리기로 화분이 사라지지 않게 기록을 비운다
    _hist.clear();
  }
}
