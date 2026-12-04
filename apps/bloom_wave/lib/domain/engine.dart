// Bloom Wave 규칙 엔진 (규칙 v3 — 2026-11-04 대기열 여러 줄)
// 렌더링/입력과 무관한 순수 Dart 로직이며, 앱과 레벨 생성기(tool/levelgen)가 이 파일을 공유한다.
// Flutter 를 import 하지 않는다 — `dart run` 으로 도는 생성기가 그대로 쓴다.
//
// 규칙 요약 (docs/01_게임기획서.md 4장, docs/00_규칙_확인_질문.md)
//  - 대기열은 여러 줄(레인, 출시 레벨은 3줄 이상)이다. 플레이어는 아무 줄이나 그 줄의 맨 앞 물방울을 탭한다.
//    탭한 물방울은 빈 활성 슬롯으로 이동한다(쓸 수 있는지와 무관).
//  - 웨이브가 진행 중일 때도 탭할 수 있다(realtime). 틱 사이 "어느 줄을, 언제" 넣느냐가 플레이어의 선택이다.
//  - 활성 슬롯의 물방울은 자동으로 동작한다. 한 틱에 "한 링"씩 퍼진다.
//    링 = 그 물방울과 같은 색인 발아 칸 전체 (발아한 순서대로). 남은 양만큼만 개화.
//    (시험 중: [bloomOrder] 가 surrounded 면 주변에 핀 꽃이 많은 칸부터, topDown 이면 윗줄부터,
//     rowByRow 면 한 틱에 가장 윗줄 하나만 왼쪽부터)
//  - 개화한 칸은 8방향(남동>남>남서>서>북서>북>북동>동)의 씨앗을 색과 상관없이 발아시킨다.
//  - 물방울은 발아 칸에만 소모된다. 양이 남으면 슬롯에 남아 다음 틱에 다음 링을 다시 계산한다.
//  - 슬롯의 어떤 물방울도 더 퍼질 수 없으면 "안정" 상태. 이때 슬롯이 모두 차 있으면 실패.
//  - set (2026-11-05): 서로 다른 줄의 물방울 2~3개를 묶은 것. 묶인 물방울이 **모두 줄 맨 앞**에 와야 탭할 수 있고,
//    탭하면 set 전체가 빈 슬롯으로 한꺼번에 들어간다(줄 번호 순). 빈 슬롯이 set 크기보다 적으면 넣을 수 없다.
//    그래서 안정 상태의 실패 조건은 "넣을 수 있는 물방울이 하나도 없음"이다 (set 이 없으면 예전과 같다).

import 'dart:math' as math;
import 'dart:typed_data';

const int empty = -1; // 투명 픽셀 (칸 없음)
const int seed = 0; // 씨앗 (-)
const int sprout = 1; // 발아 (*)
const int bloom = 2; // 개화 (@)

class Drop {
  Drop(this.color, this.amount, {this.hidden = false, this.set});
  final int color;
  int amount;

  /// "?" 물방울 (2026-11-05): 대기열 맨 위(탭할 자리)에 오기 전까지 색·크기를 숨긴다. 표시 전용 — 규칙에는 영향 없음
  final bool hidden;

  /// set 번호 (2026-11-05, 레벨 안에서 같은 번호끼리 묶임). null 이면 혼자
  final int? set;

  Drop copy() => Drop(color, amount, hidden: hidden, set: set);

  factory Drop.fromJson(Map<String, dynamic> j) => Drop(
    j['color'] as int,
    j['amount'] as int,
    hidden: j['hidden'] == true,
    set: j['set'] as int?,
  );
  Map<String, dynamic> toJson() => {
    'color': color,
    'amount': amount,
    if (hidden) 'hidden': true,
    'set': ?set,
  };

  @override
  bool operator ==(Object other) =>
      other is Drop &&
      other.color == color &&
      other.amount == amount &&
      other.hidden == hidden &&
      other.set == set;
  @override
  int get hashCode => Object.hash(color, amount, hidden, set);
  @override
  String toString() =>
      'Drop($color:$amount${hidden ? '?' : ''}${set != null ? '#$set' : ''})';
}

enum Difficulty {
  normal,
  hard,
  superHard,
  megaHard;

  static Difficulty parse(String s) =>
      Difficulty.values.firstWhere((d) => d.name == s);
}

class Options {
  const Options({this.realtime = true, this.visible = 3});

  /// 웨이브가 진행 중일 때도 탭할 수 있나 (기본 true)
  final bool realtime;

  /// 줄마다 앞에서 몇 개까지 보여 주나 (표시 전용, 규칙에는 영향 없음)
  final int visible;
}

const Options defaultOptions = Options();

/// 비교·튜토리얼용: 웨이브가 멈춘 뒤에만 탭
const Options turnBased = Options(realtime: false, visible: 3);

class LevelName {
  const LevelName(this.ko, this.en);
  final String ko;
  final String en;
  String of(String lang) => lang == 'ko' ? ko : en;
}

/// 생성기가 기록한 난이도 지표 (규칙에는 영향 없음)
class LevelMeta {
  const LevelMeta({
    required this.score,
    required this.difficulty,
    required this.peakSlots,
    required this.avgSlots,
    required this.randomWinRate,
    required this.solverNodes,
    this.art,
    this.scale,
    this.name,
  });
  final int score;
  final Difficulty difficulty;
  final int peakSlots;
  final num avgSlots;
  final num randomWinRate;
  final int solverNodes;
  final String? art;
  final int? scale; // 그림 해상도 배율 (1 = 원본)
  final LevelName? name;

  factory LevelMeta.fromJson(Map<String, dynamic> j) {
    final n = j['name'] as Map<String, dynamic>?;
    return LevelMeta(
      score: j['score'] as int,
      difficulty: Difficulty.parse(j['difficulty'] as String),
      peakSlots: j['peakSlots'] as int,
      avgSlots: j['avgSlots'] as num,
      randomWinRate: j['randomWinRate'] as num,
      solverNodes: j['solverNodes'] as int,
      art: j['art'] as String?,
      scale: j['scale'] as int?,
      name: n == null ? null : LevelName(n['ko'] as String, n['en'] as String),
    );
  }

  /// 키 순서는 TS 버전과 같다 (팩 파일이 바이트 단위로 같아지도록)
  Map<String, dynamic> toJson() => {
    'score': score,
    'difficulty': difficulty.name,
    'peakSlots': peakSlots,
    'avgSlots': avgSlots,
    'randomWinRate': randomWinRate,
    'solverNodes': solverNodes,
    if (art != null) 'art': art,
    if (scale != null) 'scale': scale,
    if (name != null) 'name': {'ko': name!.ko, 'en': name!.en},
  };
}

class Level {
  const Level({
    required this.id,
    required this.width,
    required this.height,
    required this.palette,
    required this.cells,
    required this.starts,
    required this.lanes,
    this.slotCount = 4,
    this.realtime,
    this.visible,
    this.meta,
    this.waterOpt,
    this.waterLimit,
  });

  /// 새 규칙 (2026-12-03, 색 고르기 + 물주기): 최소 물주기 횟수와 물 한도. 옛 팩에는 없다
  final int? waterOpt;
  final int? waterLimit;

  final String id;
  final int width;
  final int height;

  /// 색상 인덱스 -> 표시용 HEX
  final List<String> palette;

  /// 칸별 색상 인덱스, 빈 칸은 [empty]
  final List<int> cells;

  /// 시작 발아 칸 인덱스 (이 순서가 첫 발아 순서)
  final List<int> starts;

  /// 대기열 줄들 (각 줄은 앞에서부터)
  final List<List<Drop>> lanes;

  /// 활성 슬롯 수 (기본 4)
  final int slotCount;

  /// 레벨별 규칙 옵션 덮어쓰기 (null 이면 기본값)
  final bool? realtime;
  final int? visible;
  final LevelMeta? meta;

  Options get options => Options(
    realtime: realtime ?? defaultOptions.realtime,
    visible: visible ?? defaultOptions.visible,
  );

  Level copyWith({List<List<Drop>>? lanes, List<int>? starts, String? id}) =>
      Level(
        id: id ?? this.id,
        width: width,
        height: height,
        palette: palette,
        cells: cells,
        starts: starts ?? this.starts,
        lanes: lanes ?? this.lanes,
        slotCount: slotCount,
        realtime: realtime,
        visible: visible,
        meta: meta,
        waterOpt: waterOpt,
        waterLimit: waterLimit,
      );

  factory Level.fromJson(Map<String, dynamic> j) {
    final opt = j['options'] as Map<String, dynamic>?;
    return Level(
      id: j['id'] as String,
      width: j['width'] as int,
      height: j['height'] as int,
      palette: (j['palette'] as List).cast<String>(),
      cells: (j['cells'] as List).cast<int>(),
      starts: (j['starts'] as List).cast<int>(),
      lanes: [
        for (final l in j['lanes'] as List)
          [for (final d in l as List) Drop.fromJson(d as Map<String, dynamic>)],
      ],
      slotCount: (j['slotCount'] as int?) ?? 4,
      realtime: opt?['realtime'] as bool?,
      visible: opt?['visible'] as int?,
      meta: j['meta'] == null
          ? null
          : LevelMeta.fromJson(j['meta'] as Map<String, dynamic>),
      waterOpt: (j['water'] as Map?)?['opt'] as int?,
      waterLimit: (j['water'] as Map?)?['limit'] as int?,
    );
  }

  /// 키 순서는 TS 버전과 같다
  Map<String, dynamic> toJson() => {
    'id': id,
    'width': width,
    'height': height,
    'palette': palette,
    'cells': cells,
    'starts': starts,
    'lanes': [
      for (final l in lanes) [for (final d in l) d.toJson()],
    ],
    'slotCount': slotCount,
    if (visible != null || realtime != null)
      'options': {'visible': ?visible, 'realtime': ?realtime},
    if (meta != null) 'meta': meta!.toJson(),
    if (waterLimit != null) 'water': {'opt': waterOpt, 'limit': waterLimit},
  };
}

enum Status { playing, cleared, failed }

sealed class Action {
  const Action();
}

class Deploy extends Action {
  const Deploy(this.lane);
  final int lane;
  @override
  bool operator ==(Object other) => other is Deploy && other.lane == lane;
  @override
  int get hashCode => lane.hashCode;
  @override
  String toString() => 'd$lane';
}

class Tick extends Action {
  const Tick();
  @override
  bool operator ==(Object other) => other is Tick;
  @override
  int get hashCode => 0;
  @override
  String toString() => 't';
}

class State {
  State({
    required this.cell,
    required this.seq,
    required this.bornTick,
    required this.nextSeq,
    required this.tick,
    required this.sproutCount,
    required this.remaining,
    required this.lanes,
    required this.slots,
    required this.status,
    Int32List? sweep,
  }) : sweep = sweep ?? Int32List(sproutCount.length);

  /// 색상별로 다음 틱에 찾기 시작할 줄 ([BloomOrder.rowByRow] 전용, 2026-11-29).
  /// 위에서 아래로 내려가는 중에는 그 위 줄에 새로 발아한 칸을 건너뛰고, 아래에 더 없을 때 맨 위로 돌아간다
  final Int32List sweep;

  /// 칸별 상태 (empty/seed/sprout/bloom)
  final Int8List cell;

  /// 발아한 순서 (링 안의 개화 순서를 정함)
  final Int32List seq;

  /// 발아한 틱. 이번 틱에 막 발아한 칸은 다음 틱 링부터 포함
  final Int32List bornTick;
  int nextSeq;
  int tick;

  /// 색상별 발아 칸 수
  final Int32List sproutCount;

  /// 아직 개화하지 않은 칸 수
  int remaining;

  /// 남은 대기열 줄들
  List<List<Drop>> lanes;
  final List<Drop?> slots;
  Status status;

  State clone() => State(
    cell: Int8List.fromList(cell),
    seq: Int32List.fromList(seq),
    bornTick: Int32List.fromList(bornTick),
    nextSeq: nextSeq,
    tick: tick,
    sproutCount: Int32List.fromList(sproutCount),
    remaining: remaining,
    lanes: [
      for (final l in lanes) [for (final d in l) d.copy()],
    ],
    slots: [for (final d in slots) d?.copy()],
    status: status,
    sweep: Int32List.fromList(sweep),
  );

  int get occupied => slots.where((d) => d != null).length;
}

/// 한 슬롯이 이번 링에서 피운 칸들
class SlotBloom {
  const SlotBloom(this.slot, this.color, this.cells);
  final int slot;
  final int color;
  final List<int> cells;
}

/// 한 틱의 애니메이션 프레임: 슬롯별로 이번 링에서 개화한 칸들, 그리고 새로 발아한 칸들
class TickEvent {
  TickEvent(this.tick);
  final int tick;
  final List<SlotBloom> blooms = [];
  final List<int> sprouted = [];

  /// 이번 틱에 다 써서 비워진 슬롯
  final List<int> emptied = [];
}

/// "8방향 사이클": 남동에서 시작해 시계 방향으로 한 바퀴
const List<(int, int)> dir8 = [
  (1, 1),
  (0, 1),
  (-1, 1),
  (-1, 0),
  (-1, -1),
  (0, -1),
  (1, -1),
  (1, 0),
];

int queueLength(List<List<Drop>> lanes) =>
    lanes.fold(0, (n, l) => n + l.length);

State createState(Level level) {
  final n = level.width * level.height;
  final cell = Int8List(n);
  final seq = Int32List(n)..fillRange(0, n, -1);
  final bornTick = Int32List(n)..fillRange(0, n, -1);
  final sproutCount = Int32List(level.palette.length);
  var remaining = 0;
  for (var i = 0; i < n; i++) {
    if (level.cells[i] == empty) {
      cell[i] = empty;
    } else {
      cell[i] = seed;
      remaining++;
    }
  }
  var nextSeq = 0;
  for (final s in level.starts) {
    if (cell[s] == seed) {
      cell[s] = sprout;
      seq[s] = nextSeq++;
      sproutCount[level.cells[s]]++;
    }
  }
  final s = State(
    cell: cell,
    seq: seq,
    bornTick: bornTick,
    nextSeq: nextSeq,
    tick: 0,
    sproutCount: sproutCount,
    remaining: remaining,
    lanes: [
      for (final l in level.lanes) [for (final d in l) d.copy()],
    ],
    slots: List<Drop?>.filled(
      level.slotCount,
      null,
      growable: true,
    ), // 아이템으로 늘어날 수 있다
    status: Status.playing,
  );
  _judge(s);
  return s;
}

/// 슬롯 물방울 중 하나라도 퍼질 칸이 있으면 웨이브 진행 중
bool isActive(State s) {
  for (final d in s.slots) {
    if (d != null && d.amount > 0 && s.sproutCount[d.color] > 0) return true;
  }
  return false;
}

void _judge(State s) {
  if (s.remaining == 0) {
    s.status = Status.cleared;
    return;
  }
  if (isActive(s)) {
    s.status = Status.playing;
    return;
  }
  // 안정 상태에서 넣을 수 있는 물방울이 없으면 실패 (슬롯이 꽉 참 / 대기열이 빔 / set 이 막힘)
  s.status = _anyDeployable(s) ? Status.playing : Status.failed;
}

int freeSlots(State s) => s.slots.where((d) => d == null).length;

/// lane 줄 맨 앞 물방울과 함께 들어갈 줄들 (줄 번호 순). 혼자면 [lane].
/// set 인데 묶인 물방울이 아직 모두 맨 앞이 아니면 null. 줄이 비었어도 null
List<int>? frontGroup(State s, int lane) {
  if (lane < 0 || lane >= s.lanes.length || s.lanes[lane].isEmpty) return null;
  final id = s.lanes[lane].first.set;
  if (id == null) return [lane];
  final out = <int>[];
  for (var l = 0; l < s.lanes.length; l++) {
    final q = s.lanes[l];
    for (var k = 0; k < q.length; k++) {
      if (q[k].set != id) continue;
      if (k > 0) return null; // 아직 맨 앞이 아닌 짝이 있다
      out.add(l);
    }
  }
  return out;
}

/// lane 을 지금 넣을 수 있나 (set 이면 모두 맨 앞 + 빈 슬롯이 set 크기 이상). 웨이브 진행 여부는 보지 않는다
bool canDeploy(State s, int lane) {
  final g = frontGroup(s, lane);
  return g != null && freeSlots(s) >= g.length;
}

bool _anyDeployable(State s) {
  for (var l = 0; l < s.lanes.length; l++) {
    if (canDeploy(s, l)) return true;
  }
  return false;
}

/// 행동 목록. set 은 맨 앞 줄 번호가 가장 작은 줄 하나로만 나온다 (같은 수를 두 번 세지 않게)
List<Action> legalActions(State s, [Options opt = defaultOptions]) {
  if (s.status != Status.playing) return const [];
  final out = <Action>[];
  final active = isActive(s);
  if (!active || opt.realtime) {
    for (var i = 0; i < s.lanes.length; i++) {
      final g = frontGroup(s, i);
      if (g != null && g.first == i && freeSlots(s) >= g.length) {
        out.add(Deploy(i));
      }
    }
  }
  if (active) out.add(const Tick());
  return out;
}

/// lane 줄의 맨 앞 물방울(set 이면 묶인 물방울 모두)을 빈 슬롯으로 옮긴다 (쓸 수 있는지와 무관).
/// 들어간 (슬롯, 줄) 목록을 줄 번호 순으로 돌려준다
List<(int, int)> deployGroup(Level level, State s, [int lane = 0]) {
  if (lane < 0 || lane >= s.lanes.length || s.lanes[lane].isEmpty) {
    throw StateError('no drop in lane');
  }
  final g = frontGroup(s, lane);
  if (g == null) throw StateError('set is not ready');
  if (freeSlots(s) < g.length) throw StateError('no empty slot');
  final out = <(int, int)>[];
  for (final l in g) {
    final slot = s.slots.indexOf(null);
    s.slots[slot] = s.lanes[l].removeAt(0);
    out.add((slot, l));
  }
  _judge(s);
  return out;
}

/// lane 줄의 맨 앞을 넣는다 ([deployGroup]). 첫 물방울이 들어간 슬롯 번호를 돌려준다
int deploy(Level level, State s, [int lane = 0]) =>
    deployGroup(level, s, lane).first.$1;

/// 링 안에서 물방울 양이 모자랄 때 어느 발아 칸부터 피우나 (2026-11-24 시험 중)
enum BloomOrder {
  /// 먼저 발아한 칸부터 (출시 팩이 이 규칙으로 생성·검증됨)
  sprouted,

  /// 주변 8칸에 이미 핀 꽃(색 무관)이 많은 칸부터, 같으면 먼저 발아한 칸부터.
  /// 빈틈부터 메워지며 핀 영역이 넓어지는 것으로 보인다
  surrounded,

  /// 보드 전체에서 맨 윗줄의 발아 칸부터 한 줄씩 아래로, 같은 줄은 왼쪽부터 (2026-11-28)
  topDown,

  /// 한 틱에 한 줄만 (2026-11-29): 그 색 발아 칸이 있는 가장 윗줄을 왼쪽부터 오른쪽까지 피운다.
  /// 링(그 색 발아 칸 전체)을 한꺼번에 피우지 않으므로 물뿌리개가 줄 하나씩 내려가는 것으로 보인다.
  /// 내려가는 동안 위쪽에 새로 발아한 칸은 아래까지 다 내려간 뒤 맨 위로 돌아가서 피운다 ([State.sweep])
  rowByRow,

  /// 한 틱에 한 칸만 (2026-11-29): 활성 슬롯마다 한 틱에 한 칸, 여러 슬롯은 같은 틱에 함께.
  /// 읽는 순서(윗줄부터, 같은 줄은 왼쪽부터)로
  /// 앞 칸 다음의 첫 발아 칸을 피우고, 판 끝까지 가면 맨 앞으로 돌아간다 ([State.sweep] = 다음에 찾기 시작할 칸)
  cellByCell,

  /// 가장 가까운 새싹부터 (2026-12-01): 활성 슬롯마다 한 틱에 한 칸, 여러 슬롯은 같은 틱에 함께.
  /// 같은 색 슬롯이 여럿이면 슬롯 번호 순으로 앞 슬롯이 피운 칸에 이어 붙인다.
  /// 그 색이 마지막에 피운 칸에서 가장 가까운(직선 거리) 발아 칸을 피운다. 상하좌우가 대각선보다 가깝고,
  /// 거리가 같으면 오른쪽 → 아래 → 왼쪽 → 위 방향(시계 방향) 순. 그 색이 처음 피울 때는 읽는 순서로 첫 칸
  /// ([State.sweep] = 마지막에 피운 칸 + 1, 0 이면 아직 없음)
  nearest,

  /// 무게중심 + 이어 피우기 (2026-12-02): 활성 슬롯마다 한 틱에 한 칸, 여러 슬롯은 같은 틱에 함께.
  /// 판 전체에서 지금까지 핀 칸들의 무게중심(아직 없으면 시작 칸들의 중심)까지 거리
  /// + 그 색이 마지막에 피운 칸까지 거리 × [blendLastW] − 주변에 핀 꽃 수 × [blendNbW]
  /// + 시작 칸들의 중심까지 거리 × [blendStartW] 가 가장 작은 발아 칸을 피운다.
  /// 핀 영역이 안쪽에서 바깥으로 둥글게 번지면서도 물뿌리개가 멀리 튀지 않는다 (시뮬레이션 비교로 고름).
  /// 같으면 핀 이웃이 많은 칸, 그다음 무게중심 기준 오른쪽부터 시계 방향
  /// ([State.sweep] = 마지막에 피운 칸 + 1, 0 이면 아직 없음)
  blend,
}

/// [BloomOrder.blend] 가중치 (2026-12-02 실제 스테이지 9개 + 빈 판 시뮬레이션으로 조정):
/// - blendLastW: 마지막에 피운 칸까지 거리에 곱하는 값 (클수록 덜 튀지만 한쪽으로 끌려간다)
/// - blendNbW: 주변에 핀 꽃 하나당 빼는 값 (빈틈을 먼저 메워 둥글게)
/// - blendStartW: 시작 칸들의 중심까지 거리에 곱하는 값 (무게중심이 핀 쪽으로 계속 끌려가는 쏠림을 잡는다)
const double blendLastW = 0.4, blendNbW = 0.3, blendStartW = 0.5;

/// [BloomOrder.blend] 에서 color 슬롯이 이번 틱에 피울 칸
int blendPick(Level level, State s, List<int> ring, int color) {
  final w = level.width;
  if (blendMode != 0) return _blendPickAlt(level, s, ring, color);
  var rx = 0.0, ry = 0.0;
  var n = 0;
  for (var i = 0; i < s.cell.length; i++) {
    if (s.cell[i] == bloom) {
      rx += i % w;
      ry += i ~/ w;
      n++;
    }
  }
  if (n == 0) {
    for (final i in level.starts) {
      rx += i % w;
      ry += i ~/ w;
    }
    n = level.starts.length;
  }
  rx /= n;
  ry /= n;
  var sx = 0.0, sy = 0.0;
  for (final i in level.starts) {
    sx += i % w;
    sy += i ~/ w;
  }
  sx /= level.starts.length;
  sy /= level.starts.length;
  final last = s.sweep[color] - 1;
  var best = ring.first;
  var bKey = (double.infinity, 0, 10.0);
  for (final i in ring) {
    final x = i % w, y = i ~/ w;
    final dx = x - rx, dy = y - ry;
    final lx = last < 0 ? x : last % w, ly = last < 0 ? y : last ~/ w;
    final nb = bloomedNeighbors(level, s, i);
    final dist =
        math.sqrt(dx * dx + dy * dy) +
        blendLastW * math.sqrt(((x - lx) * (x - lx) + (y - ly) * (y - ly)).toDouble()) -
        blendNbW * nb +
        blendStartW * math.sqrt((x - sx) * (x - sx) + (y - sy) * (y - sy));
    var ang = math.atan2(dy, dx);
    if (ang < -1e-9) ang += 2 * math.pi;
    final better =
        dist < bKey.$1 - 1e-9 ||
        (dist < bKey.$1 + 1e-9 &&
            (-nb < bKey.$2 || (-nb == bKey.$2 && ang < bKey.$3 - 1e-9)));
    if (better) {
      best = i;
      bKey = (dist, -nb, ang);
    }
  }
  return best;
}

/// 시험 (2026-12-02): 0 지금, 1 그림 가운데 타원, 2 시작 칸 물결
int blendMode = 0;

int _blendPickAlt(Level level, State s, List<int> ring, int color) {
  final w = level.width;
  var x0 = w, x1 = 0, y0 = level.height, y1 = 0;
  for (var i = 0; i < level.cells.length; i++) {
    if (level.cells[i] == empty) continue;
    x0 = math.min(x0, i % w);
    x1 = math.max(x1, i % w);
    y0 = math.min(y0, i ~/ w);
    y1 = math.max(y1, i ~/ w);
  }
  final cx = (x0 + x1) / 2, cy = (y0 + y1) / 2;
  final hw = math.max(1.0, (x1 - x0) / 2), hh = math.max(1.0, (y1 - y0) / 2);
  final r = (hw + hh) / 2;
  final last = s.sweep[color] - 1;
  var best = ring.first;
  var bKey = (double.infinity, 0, 10.0);
  for (final i in ring) {
    final x = i % w, y = i ~/ w;
    double d;
    double ang;
    if (blendMode == 1) {
      final ex = (x - cx) / hw, ey = (y - cy) / hh;
      d = math.sqrt(ex * ex + ey * ey) * r;
      ang = math.atan2(ey, ex);
    } else {
      d = double.infinity;
      ang = 0;
      for (final st in level.starts) {
        final ex = (x - st % w).toDouble(), ey = (y - st ~/ w).toDouble();
        final dd = math.sqrt(ex * ex + ey * ey);
        if (dd < d) {
          d = dd;
          ang = math.atan2(ey, ex);
        }
      }
    }
    if (ang < -1e-9) ang += 2 * math.pi;
    final lx = last < 0 ? x : last % w, ly = last < 0 ? y : last ~/ w;
    final nb = bloomedNeighbors(level, s, i);
    final score =
        d +
        0.25 * math.sqrt(((x - lx) * (x - lx) + (y - ly) * (y - ly)).toDouble()) -
        0.3 * nb;
    final better =
        score < bKey.$1 - 1e-9 ||
        (score < bKey.$1 + 1e-9 &&
            (-nb < bKey.$2 || (-nb == bKey.$2 && ang < bKey.$3 - 1e-9)));
    if (better) {
      best = i;
      bKey = (score, -nb, ang);
    }
  }
  return best;
}

/// [BloomOrder.nearest]: from 칸에서 가까운 순, 같으면 오른쪽부터 시계 방향, 그래도 같으면 칸 번호
int nearestTo(int from, List<int> ring, int w) {
  final fx = from % w, fy = from ~/ w;
  var best = ring.first;
  var bd = 1 << 30;
  var ba = 10.0;
  for (final i in ring) {
    final dx = i % w - fx, dy = i ~/ w - fy;
    final d = dx * dx + dy * dy;
    var a = math.atan2(dy.toDouble(), dx.toDouble()); // 화면 좌표: 오른쪽 0, 아래 π/2
    if (a < -1e-9) a += 2 * math.pi;
    if (d < bd || (d == bd && a < ba - 1e-9)) {
      best = i;
      bd = d;
      ba = a;
    }
  }
  return best;
}

/// 시험용 전역 설정. 기본값은 빌드 옵션 `--dart-define=BLOOM_ORDER=surrounded|topDown|rowByRow` 로 바꿀 수 있고,
/// 디버그 빌드에서는 홈 화면의 DEBUG 패널에서 바꾼다. 솔버·힌트도 같은 값을 쓴다
BloomOrder bloomOrder = BloomOrder.values.firstWhere(
  (o) => o.name == const String.fromEnvironment('BLOOM_ORDER'),
  orElse: () => BloomOrder.sprouted,
);

/// i 칸 주변 8칸 중 개화한 칸 수
int bloomedNeighbors(Level level, State s, int i) {
  final w = level.width, h = level.height;
  final x = i % w, y = i ~/ w;
  var n = 0;
  for (final (dx, dy) in dir8) {
    final nx = x + dx, ny = y + dy;
    if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
    if (s.cell[ny * w + nx] == bloom) n++;
  }
  return n;
}

/// 한 틱: 슬롯 순서대로 각 물방울이 한 링씩 퍼진다
TickEvent tick(Level level, State s) {
  final w = level.width, h = level.height, cells = level.cells;
  final t = s.tick;
  final ev = TickEvent(t);
  // 한 칸씩 규칙(cellByCell·nearest)도 활성 슬롯은 모두 같은 틱에 한 칸씩 (2026-12-01 다시 동시 재생으로).
  // 계산은 슬롯 번호 순: 앞 슬롯이 피운 칸은 더 이상 발아 칸이 아니고, 이번 틱에 막 발아한 칸은 다음 틱부터라
  // 같은 칸을 두 슬롯이 피우는 일은 없다
  for (var si = 0; si < s.slots.length; si++) {
    final d = s.slots[si];
    if (d == null || d.amount <= 0 || s.sproutCount[d.color] == 0) continue;
    // 링: 같은 색 발아 칸 중 이번 틱 이전에 발아한 칸, 발아 순서대로
    final ring = <int>[];
    for (var i = 0; i < s.cell.length; i++) {
      if (s.cell[i] == sprout && cells[i] == d.color && s.bornTick[i] < t) {
        ring.add(i);
      }
    }
    if (bloomOrder == BloomOrder.topDown) {
      ring.sort(); // 칸 번호 = 줄 × 폭 + 열 이라 번호 순이 곧 위→아래, 왼→오른
    } else if (bloomOrder == BloomOrder.rowByRow) {
      ring.sort();
      if (ring.isNotEmpty) {
        // 내려가던 줄(sweep) 이상에서 가장 윗줄, 아래에 없으면 맨 위로 돌아가서 가장 윗줄 (왼→오른)
        final from = s.sweep[d.color];
        final top = ring.firstWhere((i) => i ~/ w >= from, orElse: () => ring.first) ~/ w;
        ring.removeWhere((i) => i ~/ w != top);
        // 양이 모자라 줄이 남으면 다음에 그 줄부터 이어서, 다 피우면 그 아랫줄부터
        s.sweep[d.color] = ring.length > d.amount ? top : top + 1;
      }
    } else if (bloomOrder == BloomOrder.cellByCell) {
      ring.sort();
      if (ring.isNotEmpty) {
        final from = s.sweep[d.color];
        final pick = ring.firstWhere((i) => i >= from, orElse: () => ring.first);
        ring
          ..clear()
          ..add(pick);
        s.sweep[d.color] = pick + 1;
      }
    } else if (bloomOrder == BloomOrder.nearest) {
      ring.sort();
      if (ring.isNotEmpty) {
        final last = s.sweep[d.color] - 1;
        final pick = last < 0 ? ring.first : nearestTo(last, ring, w);
        ring
          ..clear()
          ..add(pick);
        s.sweep[d.color] = pick + 1;
      }
    } else if (bloomOrder == BloomOrder.blend) {
      if (ring.isNotEmpty) {
        final pick = blendPick(level, s, ring, d.color);
        ring
          ..clear()
          ..add(pick);
        s.sweep[d.color] = pick + 1;
      }
    } else if (bloomOrder == BloomOrder.surrounded && ring.length > d.amount) {
      // 이 슬롯이 피우기 직전의 보드로 센다 (앞 슬롯이 이번 틱에 피운 칸은 포함)
      final nb = {for (final i in ring) i: bloomedNeighbors(level, s, i)};
      ring.sort((a, b) {
        final c = nb[b]! - nb[a]!;
        return c != 0 ? c : s.seq[a] - s.seq[b];
      });
    } else {
      ring.sort((a, b) => s.seq[a] - s.seq[b]);
    }
    final bloomed = ring.length > d.amount ? ring.sublist(0, d.amount) : ring;
    for (final i in bloomed) {
      s.cell[i] = bloom;
      s.sproutCount[d.color]--;
      s.remaining--;
      final x = i % w, y = i ~/ w;
      for (final (dx, dy) in dir8) {
        final nx = x + dx, ny = y + dy;
        if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
        final j = ny * w + nx;
        if (s.cell[j] == seed) {
          s.cell[j] = sprout;
          s.seq[j] = s.nextSeq++;
          s.bornTick[j] = t;
          s.sproutCount[cells[j]]++;
          ev.sprouted.add(j);
        }
      }
    }
    d.amount -= bloomed.length;
    if (bloomed.isNotEmpty) ev.blooms.add(SlotBloom(si, d.color, bloomed));
    if (d.amount == 0) {
      s.slots[si] = null;
      ev.emptied.add(si);
    }
  }
  s.tick++;
  _judge(s);
  return ev;
}

/// 안정될 때까지 틱을 돌린다. 이번 틱에 막 발아한 칸은 다음 틱 링에 들어가므로 항상 진행이 있다.
List<TickEvent> runUntilStable(Level level, State s) {
  final evs = <TickEvent>[];
  while (s.status == Status.playing && isActive(s)) {
    evs.add(tick(level, s));
  }
  return evs;
}

List<TickEvent> applyAction(
  Level level,
  State s,
  Action a, [
  Options opt = defaultOptions,
]) {
  if (s.status != Status.playing) throw StateError('game is over');
  switch (a) {
    case Tick():
      if (!isActive(s)) throw StateError('nothing to tick');
      return [tick(level, s)];
    case Deploy(:final lane):
      if (isActive(s) && !opt.realtime) {
        throw StateError('wait for the wave to finish');
      }
      deploy(level, s, lane);
      return opt.realtime ? const [] : runUntilStable(level, s);
  }
}

// ───────── 아이템 효과 (2026-11-04) ─────────
// 규칙을 바꾸는 효과는 여기(엔진)에 둔다. 화면은 결과만 그린다.

/// 활성 슬롯 1칸 추가 (이번 판만). 실패 판정을 다시 한다
void addSlot(State s) {
  s.slots.add(null);
  _judge(s);
}

/// 대기열의 남은 물방울을 줄과 상관없이 모두 섞어 다시 나눠 담는다 (줄마다 개수는 그대로, 맨 앞 포함)
void shuffleLanes(State s, int Function(int max) nextInt) {
  final all = [for (final l in s.lanes) ...l];
  for (var i = all.length - 1; i > 0; i--) {
    final j = nextInt(i + 1);
    final t = all[i];
    all[i] = all[j];
    all[j] = t;
  }
  var k = 0;
  s.lanes = [
    for (final l in s.lanes) [for (var n = 0; n < l.length; n++) all[k++]],
  ];
  _judge(s);
}

/// set 마다 묶인 물방울이 서로 다른 줄에 있나 (한 줄에 둘이면 영영 함께 맨 앞에 올 수 없다 — 섞기 후 확인용)
bool setsSplit(State s) {
  final seen = <int, Set<int>>{};
  for (var l = 0; l < s.lanes.length; l++) {
    for (final d in s.lanes[l]) {
      if (d.set == null) continue;
      if (!(seen[d.set!] ??= <int>{}).add(l)) return false;
    }
  }
  return true;
}

/// 지금 퍼질 수 없는(같은 색 발아 칸이 없는) 물방울이 든 슬롯 번호들
List<int> stuckSlots(State s) => [
  for (var i = 0; i < s.slots.length; i++)
    if (s.slots[i] != null &&
        s.slots[i]!.amount > 0 &&
        s.sproutCount[s.slots[i]!.color] == 0)
      i,
];

/// slot 의 물방울이 바닥날 때까지 같은 색의 아직 피지 않은 칸을 무작위로 골라 즉시 개화시킨다.
/// 개화한 칸은 보통 규칙대로 8방향 씨앗을 발아시킨다. 물방울 총량 = 칸 수라 늘 칸이 충분하다.
/// 반환: 개화한 칸 순서와 새로 발아한 칸 (연출용)
TickEvent forceBloom(
  Level level,
  State s,
  int slot,
  int Function(int max) nextInt,
) {
  final d = s.slots[slot];
  if (d == null) throw StateError('empty slot');
  final ev = TickEvent(s.tick);
  final w = level.width, h = level.height, cells = level.cells;
  final bloomed = <int>[];
  while (d.amount > 0) {
    final cand = [
      for (var i = 0; i < s.cell.length; i++)
        if (cells[i] == d.color && (s.cell[i] == seed || s.cell[i] == sprout))
          i,
    ];
    if (cand.isEmpty) break;
    final i = cand[nextInt(cand.length)];
    if (s.cell[i] == sprout) s.sproutCount[d.color]--;
    s.cell[i] = bloom;
    s.remaining--;
    d.amount--;
    bloomed.add(i);
    final x = i % w, y = i ~/ w;
    for (final (dx, dy) in dir8) {
      final nx = x + dx, ny = y + dy;
      if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
      final j = ny * w + nx;
      if (s.cell[j] == seed) {
        s.cell[j] = sprout;
        s.seq[j] = s.nextSeq++;
        s.bornTick[j] = s.tick - 1; // 다음 틱 링부터 바로 들어간다
        s.sproutCount[cells[j]]++;
        ev.sprouted.add(j);
      }
    }
  }
  if (bloomed.isNotEmpty) ev.blooms.add(SlotBloom(slot, d.color, bloomed));
  if (d.amount == 0) {
    s.slots[slot] = null;
    ev.emptied.add(slot);
  }
  _judge(s);
  return ev;
}

/// 실패 상태 메모용 키. 발아 칸의 상대 순서와 "막 발아함" 여부가 이후 결과를 바꾸므로 키에 포함
String stateKey(State s) {
  final sprouts = <int>[];
  for (var i = 0; i < s.cell.length; i++) {
    if (s.cell[i] == sprout) sprouts.add(i);
  }
  sprouts.sort((a, b) => s.seq[a] - s.seq[b]);
  final b = StringBuffer();
  for (var i = 0; i < s.cell.length; i++) {
    b.writeCharCode(s.cell[i] + 66);
  }
  b.write('|');
  for (var k = 0; k < sprouts.length; k++) {
    final i = sprouts[k];
    if (k > 0) b.write(',');
    b.write(i);
    if (s.bornTick[i] == s.tick - 1) b.write("'");
  }
  b.write('|');
  for (var k = 0; k < s.lanes.length; k++) {
    if (k > 0) b.write('.');
    b.write(s.lanes[k].length);
  }
  b.write('|');
  for (var k = 0; k < s.slots.length; k++) {
    if (k > 0) b.write(',');
    final d = s.slots[k];
    b.write(d == null ? '_' : '${d.color}:${d.amount}');
  }
  // 줄·칸 단위 규칙은 색별 진행 위치가 이후 순서를 바꾸므로 키에 포함
  if (bloomOrder == BloomOrder.rowByRow ||
      bloomOrder == BloomOrder.cellByCell ||
      bloomOrder == BloomOrder.nearest ||
      bloomOrder == BloomOrder.blend) {
    b.write('|${s.sweep.join(',')}');
  }
  return b.toString();
}

/// 디버그용 텍스트 렌더: 색상은 a,b,c..., 상태는 - * @
String render(Level level, State s) {
  final rows = <String>[];
  for (var y = 0; y < level.height; y++) {
    final row = StringBuffer();
    for (var x = 0; x < level.width; x++) {
      final i = y * level.width + x;
      final c = s.cell[i];
      row.write(
        c == empty
            ? ' . '
            : '${String.fromCharCode(97 + level.cells[i])}${'-*@'[c]} ',
      );
    }
    rows.add(row.toString());
  }
  String fmt(Drop? d) =>
      d == null ? '__' : '${String.fromCharCode(97 + d.color)}${d.amount}';
  rows.add(
    'slots[${s.slots.map(fmt).join(' ')}]  lanes: '
    '${s.lanes.map((l) => l.isEmpty ? '-' : l.map(fmt).join(' ')).join(' | ')}  status=${s.status.name}',
  );
  return rows.join('\n');
}
