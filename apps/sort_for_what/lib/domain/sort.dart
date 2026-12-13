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
//
// 난이도 (2026-12-13)
//  스테이지마다 계획([planFor]: 종류 수 + 단계)이 있고, 판을 만드는 씨앗은 stage_seeds.dart 의 표에서 온다.
//  표는 tool/gen_levels.dart 가 만든다: 씨앗 후보마다 "사람처럼 아무렇게나 두는" 모의 플레이로 풀리는 비율을 재서
//  단계의 목표([targetWinRate])에 가장 가까운 것을 고른다. 계획이나 목표를 바꾸면 표를 다시 만든다.
import 'package:core_utils/core_utils.dart';

import 'stage_seeds.dart';

const potCap = 4;

/// 처음 빈 화분 수
const emptyPots = 2;

/// 화분 추가 아이템으로 늘릴 수 있는 화분 수 (한 판에)
const maxExtraPots = 1;

/// 종류는 7가지까지 (그림이 빨강·주황·노랑·초록·파랑·보라·분홍 7색이라서, 2026-12-12)
const maxKinds = 7;

/// 판의 난이도 단계 (2026-12-13)
enum Tier { easy, normal, tricky, hard }

/// 단계마다 맞추려는 "아무렇게나 둬도 풀리는 비율" (tool/gen_levels.dart 가 이 값에 가장 가까운 판을 고른다).
/// 어려운 판은 뒤로 갈수록 더 어렵다
double targetWinRate(int stage, Tier tier) => switch (tier) {
  Tier.easy => .95,
  Tier.normal => .75,
  Tier.tricky => .58,
  Tier.hard => stage <= 50 ? .45 : (stage <= 100 ? .38 : .32),
};

/// 스테이지 계획: 종류 수와 난이도 단계.
///  - 1~3판은 쉬운 판 (배우는 판), 10판마다 어려운 판, 그 앞뒤로 쉬어 가는 판.
///  - 종류: 3 → 7 로 천천히 는다. 쉬어 가는 판은 한 종류 적다.
///  - [tableStages] 판 뒤로는 뒤쪽 100판의 계획을 되풀이한다 (그림만 바뀐다).
({int colors, Tier tier}) planFor(int stage) {
  final s = _baseStage(stage);
  final Tier tier;
  if (s <= 3) {
    tier = Tier.easy;
  } else if (s <= 10) {
    tier = const [Tier.normal, Tier.easy, Tier.normal, Tier.normal, Tier.tricky, Tier.easy, Tier.hard][s - 4];
  } else {
    tier = const [
      Tier.hard, // 10의 배수
      Tier.normal,
      Tier.normal,
      Tier.tricky,
      Tier.easy,
      Tier.tricky,
      Tier.normal,
      Tier.tricky,
      Tier.normal,
      Tier.easy,
    ][s % 10];
  }
  var colors = s <= 2 ? 3 : (s <= 5 ? 4 : (s <= 10 ? 5 : (s <= 20 ? 6 : maxKinds)));
  if (tier == Tier.easy && s > 10) colors--;
  // 5종으로는 어려운 판이 나오지 않아서, 첫 어려운 판(10판)은 6종
  if (tier == Tier.hard && colors < 6) colors = 6;
  return (colors: colors, tier: tier);
}

/// 난이도를 재서 고른 판이 있는 스테이지 수
const tableStages = 200;

int _baseStage(int stage) =>
    stage <= tableStages ? stage : tableStages - 99 + (stage - tableStages - 1) % 100;

/// 스테이지별 꽃 종류 수
int colorsFor(int stage) => planFor(stage).colors;

/// 스테이지의 판을 만드는 씨앗: 난이도를 재서 고른 값 (stage_seeds.dart), 없으면 번호에서 만든다
int seedFor(int stage) {
  final s = _baseStage(stage);
  return s <= stageSeeds.length ? stageSeeds[s - 1] : s * 104729 + 7;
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
SortLevel generateSort(int stage) =>
    buildSort(stage, colorsFor(stage), seedFor(stage));

/// 씨앗 [seed] 로 [colors] 종류의 판을 만든다. 그림(종류 번호)은 스테이지 번호로 섞는다
SortLevel buildSort(int stage, int colors, int seed) {
  final n = colors;
  final rng = SeededRandom(seed);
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
  final map = SeededRandom(stage * 7919 + 3)
      .shuffle([for (var i = 0; i < maxKinds; i++) i]);
  return SortLevel(stage, [
    for (final p in pots) [for (final c in p) map[c]],
  ]);
}

/// 풀리면 찾은 해법의 옮김 수 (가장 짧다는 보장은 없다), 못 풀면 null.
/// 같은 배치(화분 순서 무시)는 한 번만 본다. [limit] 개 배치를 넘게 보면 못 푼 것으로 친다
int? solveSort(List<List<int>> start, {int cap = potCap, int limit = 150000}) =>
    _solve(start, cap, limit).moves;

/// 지금 배치에서 끝까지 풀 수 있나. [limit] 개 배치를 넘게 봐도 답이 안 나오면 null (모름)
bool? solvable(List<List<int>> pots, {int cap = potCap, int limit = 30000}) {
  final r = _solve(pots, cap, limit);
  if (r.moves != null) return true;
  return r.gaveUp ? null : false;
}

({int? moves, bool gaveUp}) _solve(List<List<int>> start, int cap, int limit) {
  final seen = <String>{};
  var gaveUp = false;
  bool full(List<int> p) => p.length == cap && p.every((c) => c == p.first);
  String key(List<List<int>> ps) =>
      (ps.map((p) => p.join(',')).toList()..sort()).join('|');
  int? rec(List<List<int>> ps, int depth) {
    if (ps.every((p) => p.isEmpty || full(p))) return depth;
    if (seen.length > limit) {
      gaveUp = true;
      return null;
    }
    if (!seen.add(key(ps))) return null;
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

  final moves = rec(start, 0);
  return (moves: moves, gaveUp: gaveUp);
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

  /// 그릇마다 종류 (아래 → 위) — 풀이 검사에 넘긴다
  List<List<int>> get kinds => [
    for (final p in pots) [for (final f in p) kind[f]],
  ];

  /// 옮길 곳은 있지만 아무리 옮겨도 풀 수 없나 (모르면 false)
  bool get deadEnd => !won && hasMoves && solvable(kinds) == false;

  /// 지금 두면 좋은 수 (그릇 a → b): 뜻 있는 수 가운데, 둔 뒤에 가장 적은 수로 풀리는 것. 없으면 null
  (int, int)? get hint {
    (int, int)? best;
    var bestN = 1 << 30;
    final now = kinds;
    for (var a = 0; a < pots.length; a++) {
      for (var b = 0; b < pots.length; b++) {
        if (!canMove(a, b)) continue;
        if (pots[b].isEmpty && run(a) == pots[a].length) continue;
        final m = run(a) < potCap - pots[b].length ? run(a) : potCap - pots[b].length;
        final next = [for (final p in now) List.of(p)];
        next[b].addAll(next[a].sublist(next[a].length - m));
        next[a].removeRange(next[a].length - m, next[a].length);
        final n = solveSort(next, limit: 20000);
        if (n != null && n < bestN) {
          bestN = n;
          best = (a, b);
        }
      }
    }
    return best;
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
