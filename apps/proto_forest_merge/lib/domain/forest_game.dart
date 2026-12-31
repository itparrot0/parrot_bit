import 'dart:math';

import 'catalog.dart';

export 'catalog.dart';

/// 그림 안내의 종류: 정령을 연구소로, 정령끼리 붙이기, 시약 섞기, 흑색 시약 붓기.
enum HintKind { lab, mycelium, mix, fusion }

/// 칸에 놓인 것.
sealed class Piece {
  const Piece();
}

final class ItemPiece extends Piece {
  const ItemPiece(this.chain, this.level);
  final Chain chain;
  final int level;

  String get name => itemName(chain, level);

  /// 3단계부터는 정령 (보드에 두면 에너지를 만들고, 주문·연구소로 보낼 수 있다).
  bool get isSpirit => isSpiritLevel(level);

  @override
  bool operator ==(Object other) =>
      other is ItemPiece && other.chain == chain && other.level == level;
  @override
  int get hashCode => Object.hash(chain, level);
}

/// 생성기. 레벨마다 정해진 범위에서 랜덤한 횟수만큼 쓸 수 있고, 다 쓰면
/// [generatorCooldown] 동안 쉰다. 같은 종류·같은 레벨 둘을 합치면 레벨이 오른다.
final class GeneratorPiece extends Piece {
  GeneratorPiece(
    this.chain, {
    this.level = 1,
    this.charges = 0,
    this.cooldownUntil,
  });
  final Chain chain;
  final int level;

  /// 지금 쓸 수 있는 횟수. 쿨타임 중에도 정령을 쓰면 1씩 생긴다.
  int charges;

  /// 쿨타임이 끝나는 때 (쉬고 있지 않으면 null).
  DateTime? cooldownUntil;

  GeneratorSpec get spec => generators[chain]!;
  GeneratorLevelSpec get levelSpec => generatorLevelSpec(level);
  bool get coolingDown => cooldownUntil != null;

  /// 쿨타임 남은 시간 (쉬고 있지 않으면 null).
  Duration? cooldownLeft(DateTime now) {
    final until = cooldownUntil;
    if (until == null) return null;
    final left = until.difference(now);
    return left.isNegative ? Duration.zero : left;
  }
}

/// 묶인 칸: 아이템이 하나 묶여 있다. 같은 아이템을 겹쳐 머지하면 풀리고
/// 그 칸에 머지 결과가 남는다. 열린 칸과 상하좌우로 맞닿아 있어야 풀 수 있다.
final class LockedPiece extends Piece {
  const LockedPiece(this.chain, this.level);
  final Chain chain;
  final int level;

  ItemPiece get item => ItemPiece(chain, level);
  String get name => itemName(chain, level);
}

/// 요정 NPC. 보드에 하나, 자유롭게 옮길 수 있다.
final class FairyPiece extends Piece {
  const FairyPiece();
}

/// 과학자의 시약. 숲에 떨어질 때 보라 시약 두 병을 놓쳤다.
/// - [ReagentKind.purple]: 처음부터 보드에 떨어져 있는 한 병.
/// - [ReagentKind.rainbow]: 나머지 한 병. 꽃밭의 힘에 물들어 꽃 생성기에서 낮은 확률로 한 번 나온다.
/// - [ReagentKind.black]: 두 병을 섞은 것. 연구소에 부으면 꺼져 있던 융합 장치가 켜진다.
enum ReagentKind {
  purple('보라색 시약'),
  rainbow('무지개색 시약'),
  black('흑색 시약');

  const ReagentKind(this.label);
  final String label;
}

final class ReagentPiece extends Piece {
  const ReagentPiece(this.kind);
  final ReagentKind kind;

  @override
  bool operator ==(Object other) => other is ReagentPiece && other.kind == kind;
  @override
  int get hashCode => kind.hashCode;
}

/// 연구소 칸: 과학자와 함께 통째로 소환된 연구소. 처음부터 보드에 있고,
/// 정령을 끌어다 놓으면 연구소로 보낸다. 레벨은 [ForestGame.labLevel].
final class LabPiece extends Piece {
  const LabPiece();
}

/// 진행 중인 주문.
class ActiveOrder {
  ActiveOrder(this.template, [List<int>? delivered])
    : delivered = delivered ?? List.filled(template.needs.length, 0);

  final OrderTemplate template;

  /// needs와 같은 순서로, 지금까지 건넨 개수.
  final List<int> delivered;

  bool get done => [
    for (var i = 0; i < template.needs.length; i++)
      delivered[i] >= template.needs[i].count,
  ].every((x) => x);

  int? slotFor(ItemPiece item) {
    for (var i = 0; i < template.needs.length; i++) {
      final need = template.needs[i];
      if (need.chain == item.chain &&
          need.level == item.level &&
          delivered[i] < need.count) {
        return i;
      }
    }
    return null;
  }
}

/// 드롭 결과.
sealed class DropResult {
  const DropResult();
}

final class Rejected extends DropResult {
  const Rejected([this.reason]);
  final String? reason;
}

final class Moved extends DropResult {
  const Moved();
}

final class Swapped extends DropResult {
  const Swapped();
}

final class Merged extends DropResult {
  const Merged(this.result, {required this.fairyBonus, this.unlocked = false});
  final ItemPiece result;

  /// 요정 주변 보너스로 한 단계 더 올라갔는가.
  final bool fairyBonus;

  /// 묶인 칸에 겹쳐서 그 칸을 풀었는가.
  final bool unlocked;
}

/// 시약 섞기(보라 + 무지개 → 흑색).
final class Combined extends DropResult {
  const Combined(this.result);
  final Piece result;
}

/// 흑색 시약을 연구소에 부어 융합 장치를 켰다.
final class FusionPowered extends DropResult {
  const FusionPowered();
}

/// 정령을 연구소로 보냈다.
final class SentToLab extends DropResult {
  const SentToLab(this.spirit, this.research, {this.newLabLevel});
  final ItemPiece spirit;

  /// 이번에 얻은 연구 데이터.
  final int research;

  /// 이번에 연구소 레벨이 올랐으면 새 레벨.
  final int? newLabLevel;
}

/// 같은 생성기 둘을 합쳐 레벨을 올렸다.
final class GeneratorMerged extends DropResult {
  const GeneratorMerged(this.result);
  final GeneratorPiece result;
}

final class Delivered extends DropResult {
  const Delivered(this.item, {this.completed, this.toGoal = false});
  final ItemPiece item;

  /// 이 납품으로 끝난 주문 (보상은 이미 들어갔다).
  final OrderTemplate? completed;

  /// 목표 아이템 재료로 바쳤는가.
  final bool toGoal;
}

/// 생성기 탭 결과.
sealed class SpawnResult {
  const SpawnResult();
}

final class Spawned extends SpawnResult {
  const Spawned(this.pos, this.item);
  final Pos pos;

  /// 나온 것 (보통 아이템, 드물게 꽃 생성기의 무지개색 시약).
  final Piece item;
}

final class SpawnBlocked extends SpawnResult {
  const SpawnBlocked(this.reason);
  final String reason;
}

/// 숲 테마 한 판의 상태와 규칙. Flutter 없이 테스트한다.
class ForestGame {
  /// [intro]: 새 게임 첫 장면(과학자가 숲에 떨어지는 장면)을 넣는다.
  ForestGame({Random? random, DateTime? now, bool intro = false})
    : _random = random ?? Random(),
      lastRegen = now ?? DateTime.now(),
      lastProduce = now ?? DateTime.now() {
    startLocked().forEach((p, e) => _cells[p] = LockedPiece(e.$1, e.$2));
    _cells[startFairy] = const FairyPiece();
    _cells[startLab] = const LabPiece();
    _cells[startStump] = _newGenerator(Chain.wood);
    for (final p in startBranches) {
      _cells[p] = const ItemPiece(Chain.wood, 1);
    }
    _cells[startReagent] = const ReagentPiece(ReagentKind.purple);
    unlockedGenerators.add(Chain.wood);
    _refillOrders();
    if (intro) scene.addAll(introScene);
  }

  ForestGame._empty(this._random, this.lastRegen, this.lastProduce);

  final Random _random;
  final Map<Pos, Piece> _cells = {};

  /// 테스트에서 같은 Random으로 저장본을 되살릴 때 쓴다.
  Random get debugRandom => _random;

  int energy = maxEnergy;
  DateTime lastRegen;

  /// 정령 생산을 마지막으로 계산한 때와, 아직 1이 안 찬 전력 조각.
  DateTime lastProduce;
  double energyCarry = 0;

  /// 누적 연구 데이터 (연구소 레벨, 모든 테마 공통).
  int labResearch = 0;

  /// 숲 분석도: 숲 정령을 연구소로 보내 쌓은 연구 데이터 (숲 변환율).
  int forestAnalysis = 0;
  int leaves = 0;
  int stone = 0;
  int coins = 0;
  int mergeCount = 0;

  /// 마친 스토리 주문 수 (0~9). 다음 스토리 주문은 [storyOrders]의 이 번호.
  int storyDone = 0;

  /// 다음 스토리 주문까지 남은 일상 주문 수.
  int dailyLeft = 0;

  /// 아직 보여 주지 않은 대사. 말풍선을 탭하면 하나씩 넘어간다.
  final List<Line> scene = [];

  /// 묶였다가 풀린 칸 (끊어진 연결이 다시 이어진 곳). 이음돌로 빛줄기가 뻗는다.
  final Set<Pos> freed = {};

  /// 지금 막 (1~3). 막의 끝은 생성기 해금이다.
  int get act =>
      1 +
      (unlockedGenerators.contains(Chain.flower) ? 1 : 0) +
      (unlockedGenerators.contains(Chain.stone) ? 1 : 0);

  /// 이번 막에서 마친 스토리 주문 수 (0~3).
  int get actProgress =>
      (storyDone - (act - 1) * storiesPerAct).clamp(0, storiesPerAct);

  /// 이 막의 스토리 주문을 다 마쳐서 막을 닫는 해금을 할 차례인가.
  bool get actComplete => storyDone >= act * storiesPerAct;

  /// 요정 곁 꽃 핀 흙(머지 보너스)이 켜져 있는가. [fairyAuraFromStart]면 처음부터,
  /// 아니면 1막 끝 꽃밭이 열리면서 켜진다.
  bool get auraActive =>
      fairyAuraFromStart || unlockedGenerators.contains(Chain.flower);

  /// 목표 "첫 융합"은 마지막 스토리 주문(드워프의 시험)을 마치면 공개된다.
  bool get goalRevealed => storyDone >= storyOrders.length;

  OrderTemplate? get nextStory =>
      storyDone < storyOrders.length ? storyOrders[storyDone] : null;

  final Set<Chain> unlockedGenerators = {};
  final List<ActiveOrder> orders = [];

  /// 목표 아이템 재료 중 이미 바친 것.
  final Set<(Chain, int)> goalDelivered = {};

  bool get won => goalDelivered.length == goalParts.length;

  /// 꽃 생성기에서 무지개색 시약이 이미 나왔나 (한 번만 나온다).
  bool rainbowSpawned = false;

  /// 연구소의 융합 장치가 켜졌나 (흑색 시약을 연구소에 부으면).
  bool fusionOn = false;

  /// 월드 지도에서 연구소가 숲 옆에 떨어지는 장면을 봤나.
  bool labArrived = false;

  /// 그림 안내(글 없이 손가락이 끄는 모습)를 마쳤나. 직접 한 번 해 보면 끝난다.
  /// [spiritIntroShown]: 정령을 연구소 칸으로 보내기. [myceliumHintShown]: 정령끼리 붙이기.
  bool spiritIntroShown = false;
  bool myceliumHintShown = false;

  List<Pos> get _spiritCells => [
    for (final MapEntry(key: p, value: v) in _cells.entries)
      if (v is ItemPiece && v.isSpirit) p,
  ];

  /// 지금 보여 줄 그림 안내: 어디서 어디로 끄는지 (없으면 null).
  /// 먼저 정령을 연구소로 보내는 법, 그다음 정령 둘을 붙이는 법.
  ({Pos from, Pos to, HintKind kind})? get dragHint {
    Pos? find(bool Function(Piece) test) =>
        _cells.entries.where((e) => test(e.value)).firstOrNull?.key;
    bool reagent(Piece p, ReagentKind k) => p is ReagentPiece && p.kind == k;
    final lab = find((p) => p is LabPiece)!;
    // 시약: 무지개 → 보라로 섞기, 흑색 → 연구소에 붓기 (글 대신 그림으로).
    final rainbow = find((p) => reagent(p, ReagentKind.rainbow));
    final purple = find((p) => reagent(p, ReagentKind.purple));
    if (rainbow != null && purple != null) {
      return (from: rainbow, to: purple, kind: HintKind.mix);
    }
    final black = find((p) => reagent(p, ReagentKind.black));
    if (black != null && !fusionOn) {
      return (from: black, to: lab, kind: HintKind.fusion);
    }
    final spirits = _spiritCells;
    if (spirits.isEmpty) return null;
    if (!spiritIntroShown) {
      return (from: spirits.first, to: lab, kind: HintKind.lab);
    }
    if (myceliumHintShown || spirits.length < 2) return null;
    if (spirits.any((p) => linkedSpirits(p) > 0)) return null;
    // 정령 하나를 다른 정령 옆 빈칸으로 옮기는 모습.
    for (final b in spirits) {
      for (final n in _orthogonal(b)) {
        if (_cells[n] != null) continue;
        final a = spirits.firstWhere((p) => p != b);
        return (from: a, to: n, kind: HintKind.mycelium);
      }
    }
    return null;
  }

  /// 드롭이 끝난 뒤: 안내한 동작을 직접 했으면 그 안내를 끝낸다.
  void noteHints(DropResult r) {
    if (r is SentToLab || (r is Delivered && r.item.isSpirit)) {
      spiritIntroShown = true;
    }
    if (spiritIntroShown && _spiritCells.any((p) => linkedSpirits(p) > 0)) {
      myceliumHintShown = true;
    }
  }

  /// 연구소 Lv6: 월드 지도에 다음 지역(용광로)으로 가는 길이 열린다.
  bool get nextRegionOpen => labLevel >= labLevelThresholds.length;

  /// 융합 메뉴(실험 플라스크)가 열렸나.
  bool get fusionUnlocked => fusionOn;

  // ── 연구소 ──────────────────────────────────────────────

  /// 연구소 레벨 (1~[labLevelThresholds] 길이).
  int get labLevel {
    var level = 1;
    for (var i = 1; i < labLevelThresholds.length; i++) {
      if (labResearch >= labLevelThresholds[i]) level = i + 1;
    }
    return level;
  }

  /// 다음 레벨까지 필요한 누적 연구 데이터 (최고 레벨이면 null).
  int? get nextLabThreshold => labLevel < labLevelThresholds.length
      ? labLevelThresholds[labLevel]
      : null;

  /// 축전지(에너지) 최대치와 동시 주문 수, 생성기 레벨 상한.
  int get energyCap => maxEnergyForLab(labLevel);
  int get orderSlots => orderSlotsForLab(labLevel);
  int get generatorCap => generatorCapForLab(labLevel);

  /// 숲 변환율: 숲의 에너지를 전력으로 바꾸는 비율 (0.5~1.0).
  double get conversionRate =>
      conversionStart +
      (1 - conversionStart) * min(1, forestAnalysis / conversionFullAt);

  /// [p]의 정령과 균사로 이어진(상하좌우) 정령 수. 정령이 아니면 0.
  int linkedSpirits(Pos p) {
    final piece = _cells[p];
    if (piece is! ItemPiece || !piece.isSpirit) return 0;
    return _orthogonal(p).where((n) {
      final q = _cells[n];
      return q is ItemPiece && q.isSpirit;
    }).length;
  }

  /// 보드 위 정령 하나가 [spiritTick]마다 만드는 숲의 에너지 (균사 보너스 포함, 변환 전).
  double spiritOutputAt(Pos p) {
    final piece = _cells[p];
    if (piece is! ItemPiece || !piece.isSpirit) return 0;
    return spiritProductionOf(piece.level) *
        (1 + myceliumBonusPerNeighbor * linkedSpirits(p));
  }

  /// 정령들이 [spiritTick]마다 축전지에 채우는 전력 (변환율 적용).
  double get powerPerTick {
    var sum = 0.0;
    for (final p in _cells.keys) {
      sum += spiritOutputAt(p);
    }
    return sum * conversionRate;
  }

  static List<Pos> _orthogonal(Pos p) => [
    (col: p.col, row: p.row - 1),
    (col: p.col - 1, row: p.row),
    (col: p.col + 1, row: p.row),
    (col: p.col, row: p.row + 1),
  ].where(inBoard).toList();

  /// 돌 생성기가 열리면 드워프가 용광로를 예고한다.
  bool get furnaceTeased => unlockedGenerators.contains(Chain.stone);

  // ── 조회 ──────────────────────────────────────────────

  Map<Pos, Piece> get cells => Map.unmodifiable(_cells);
  Piece? at(Pos p) => _cells[p];

  static bool inBoard(Pos p) =>
      p.col >= 0 && p.col < boardColumns && p.row >= 0 && p.row < boardRows;

  Pos get fairyPos =>
      _cells.entries.firstWhere((e) => e.value is FairyPiece).key;

  /// 요정 주변 8칸 (보드 안).
  Set<Pos> get fairyAura {
    if (!auraActive) return {};
    final f = fairyPos;
    return {
      for (var dc = -1; dc <= 1; dc++)
        for (var dr = -1; dr <= 1; dr++)
          if (dc != 0 || dr != 0) (col: f.col + dc, row: f.row + dr),
    }.where(inBoard).toSet();
  }

  int get emptyCount => boardColumns * boardRows - _cells.length;

  // ── 에너지 ──────────────────────────────────────────────

  /// 시간이 흐른 만큼 에너지를 채우고(예비 발전기 + 정령 생산),
  /// 쿨타임이 끝난 생성기의 횟수를 되돌린다.
  void tick(DateTime now) {
    _regen(now);
    _produce(now);
    for (final g in _cells.values.whereType<GeneratorPiece>()) {
      _refreshGenerator(g, now);
    }
  }

  /// 예비 발전기: [energyRegen]마다 1. 가득 차 있으면 타이머만 다시 맞춘다.
  void _regen(DateTime now) {
    if (energy >= energyCap) {
      lastRegen = now;
      return;
    }
    final gained =
        now.difference(lastRegen).inMicroseconds ~/ energyRegen.inMicroseconds;
    if (gained <= 0) return;
    energy = min(energyCap, energy + gained);
    lastRegen = energy >= energyCap ? now : lastRegen.add(energyRegen * gained);
  }

  /// 보드 위 정령의 생산: 흐른 시간만큼 전력을 채운다. 축전지 최대치까지만.
  void _produce(DateTime now) {
    final elapsed = now.difference(lastProduce);
    if (elapsed <= Duration.zero) return;
    lastProduce = now;
    if (energy >= energyCap) {
      energyCarry = 0;
      return;
    }
    energyCarry +=
        powerPerTick * elapsed.inMicroseconds / spiritTick.inMicroseconds;
    final whole = energyCarry.floor();
    if (whole <= 0) return;
    energyCarry -= whole;
    energy = min(energyCap, energy + whole);
    if (energy >= energyCap) energyCarry = 0;
  }

  /// 다음 에너지 1까지 남은 시간 (가득이면 null).
  Duration? untilNextEnergy(DateTime now) =>
      energy >= energyCap ? null : energyRegen - now.difference(lastRegen);

  // ── 생성 ──────────────────────────────────────────────

  /// 새 생성기: 레벨 범위에서 횟수를 정한다.
  GeneratorPiece _newGenerator(Chain chain, {int level = 1}) =>
      GeneratorPiece(chain, level: level, charges: _rollCharges(level));

  int _rollCharges(int level) {
    final spec = generatorLevelSpec(level);
    return spec.minCharges +
        _random.nextInt(spec.maxCharges - spec.minCharges + 1);
  }

  /// 쿨타임이 끝났으면 범위 안에서 횟수를 새로 정한다.
  void _refreshGenerator(GeneratorPiece g, DateTime now) {
    final until = g.cooldownUntil;
    if (until == null || now.isBefore(until)) return;
    g.cooldownUntil = null;
    g.charges += _rollCharges(g.level);
  }

  /// 정령을 쓰면(주문·연구소) 그 체인의 생성기 횟수가 1 회복된다.
  /// 쿨타임 중인 생성기(먼저 끝나는 것)부터, 없으면 남은 횟수가 가장 적은 것.
  GeneratorPiece? _recoverGenerator(Chain chain) {
    final gens = _cells.values
        .whereType<GeneratorPiece>()
        .where((g) => g.chain == chain)
        .toList();
    if (gens.isEmpty) return null;
    gens.sort((a, b) {
      final ac = a.cooldownUntil, bc = b.cooldownUntil;
      if (ac != null && bc != null) return ac.compareTo(bc);
      if (ac != null) return -1;
      if (bc != null) return 1;
      return a.charges.compareTo(b.charges);
    });
    gens.first.charges += 1;
    return gens.first;
  }

  SpawnResult tapGenerator(Pos pos, {DateTime? now}) {
    final g = _cells[pos];
    if (g is! GeneratorPiece) return const SpawnBlocked('생성기가 아니에요');
    final at = now ?? DateTime.now();
    _refreshGenerator(g, at);
    final target = _nearestEmpty(pos);
    if (target == null) return const SpawnBlocked('공간이 없어요');
    if (g.charges <= 0) {
      final left = g.cooldownLeft(at) ?? Duration.zero;
      return SpawnBlocked(
        '쉬는 중이에요 (${left.inMinutes}분 ${left.inSeconds % 60}초 남음)',
      );
    }
    if (energy < 1) return const SpawnBlocked('에너지가 없어요');
    energy -= 1;
    g.charges -= 1;
    if (g.charges == 0 && g.cooldownUntil == null) {
      g.cooldownUntil = at.add(generatorCooldownForAct(act));
    }
    if (g.chain == Chain.flower &&
        !rainbowSpawned &&
        _random.nextDouble() < rainbowReagentChance) {
      rainbowSpawned = true;
      const reagent = ReagentPiece(ReagentKind.rainbow);
      _cells[target] = reagent;
      scene.addAll(rainbowScene);
      return Spawned(target, reagent);
    }
    final level = _random.nextDouble() < g.levelSpec.level2Chance ? 2 : 1;
    final item = ItemPiece(g.chain, level);
    _cells[target] = item;
    return Spawned(target, item);
  }

  Pos? _nearestEmpty(Pos from) {
    Pos? best;
    var bestD = 1 << 30;
    for (var row = 0; row < boardRows; row++) {
      for (var col = 0; col < boardColumns; col++) {
        final p = (col: col, row: row);
        if (_cells.containsKey(p)) continue;
        final dc = (col - from.col).abs(), dr = (row - from.row).abs();
        final d = max(dc, dr) * 10 + dc + dr; // 가까운 고리 먼저, 그 안에선 상하좌우 먼저
        if (d < bestD) {
          bestD = d;
          best = p;
        }
      }
    }
    return best;
  }

  // ── 드래그 드롭 ──────────────────────────────────────────

  bool canDrag(Pos p) {
    final piece = _cells[p];
    return piece != null && piece is! LockedPiece;
  }

  DropResult drop(Pos from, Pos to) {
    final a = _cells[from];
    if (a == null || a is LockedPiece) return const Rejected();
    if (!inBoard(to) || from == to) return const Rejected();
    final b = _cells[to];

    if (a is ItemPiece && b is FairyPiece) return _deliver(from, a);
    if (a is ItemPiece && b is LabPiece) {
      if (!a.isSpirit) {
        return const Rejected('연구소에는 정령(3단계부터)만 보낼 수 있어요');
      }
      return _sendToLab(from, a);
    }
    if (canPowerFusion(a, b)) {
      // 시약 칸이 비고, 연구소는 제자리에 남는다.
      _cells.remove(a is ReagentPiece ? from : to);
      fusionOn = true;
      scene.addAll(fusionScene);
      return const FusionPowered();
    }
    if (a is GeneratorPiece &&
        b is GeneratorPiece &&
        a.chain == b.chain &&
        a.level == b.level) {
      if (a.level >= generatorCap) {
        return Rejected(
          a.level >= maxGeneratorLevel
              ? '최고 레벨 생성기예요'
              : '연구소 레벨을 올리면 더 합칠 수 있어요',
        );
      }
      // 남은 횟수는 그대로 합친다 (새로 정하지 않는다: 합치기로 쿨타임을 건너뛰지 못하게).
      // 하나라도 쉬고 있으면 더 늦게 끝나는 쿨타임을 이어받고, 끝나면 새 레벨 범위로 회복한다.
      final cooling = [a.cooldownUntil, b.cooldownUntil].whereType<DateTime>();
      final merged = GeneratorPiece(
        a.chain,
        level: a.level + 1,
        charges: a.charges + b.charges,
        cooldownUntil: cooling.isEmpty
            ? null
            : cooling.reduce((x, y) => x.isAfter(y) ? x : y),
      );
      _cells.remove(from);
      _cells[to] = merged;
      return GeneratorMerged(merged);
    }
    final combined = _combine(a, b);
    if (combined != null) {
      _cells.remove(from);
      _cells[to] = combined;
      scene.addAll(blackReagentScene);
      return Combined(combined);
    }
    if (b is LockedPiece) {
      if (a is! ItemPiece || a != b.item) {
        return Rejected('${b.name}(${b.level}단계)을 겹쳐야 열려요');
      }
      if (!isReachable(to)) return const Rejected('열린 칸과 맞닿은 칸부터 열 수 있어요');
      if (a.level >= maxLevel) return const Rejected('더 합칠 수 없는 최고 단계예요');
      return _merge(from, to, a, unlocked: true);
    }

    if (a is ItemPiece && b is ItemPiece && a == b) {
      if (a.level >= maxLevel) return const Rejected('더 합칠 수 없는 최고 단계예요');
      return _merge(from, to, a);
    }

    if (b == null) {
      _cells.remove(from);
      _cells[to] = a;
      return const Moved();
    }
    _cells[from] = b;
    _cells[to] = a;
    return const Swapped();
  }

  /// [a]를 [b]에 놓으면 시약 조합이 되는가 (드래그 중 칸 빛내기용).
  bool canCombine(Piece a, Piece? b) =>
      _combine(a, b) != null || canPowerFusion(a, b);

  /// 흑색 시약과 연구소를 겹쳤는가 (어느 쪽을 끌어도 된다).
  bool canPowerFusion(Piece a, Piece? b) => !fusionOn && _isBlackAndLab(a, b);

  static bool _isBlackAndLab(Piece a, Piece? b) {
    bool black(Piece? p) => p is ReagentPiece && p.kind == ReagentKind.black;
    return (black(a) && b is LabPiece) || (a is LabPiece && black(b));
  }

  /// 시약 조합. 순서는 상관없다. 조합이 아니면 null.
  static Piece? _combine(Piece a, Piece? b) {
    bool pair(bool Function(Piece) x, bool Function(Piece) y) =>
        b != null && ((x(a) && y(b)) || (x(b) && y(a)));
    bool kind(Piece p, ReagentKind k) => p is ReagentPiece && p.kind == k;
    if (pair(
      (p) => kind(p, ReagentKind.purple),
      (p) => kind(p, ReagentKind.rainbow),
    )) {
      return const ReagentPiece(ReagentKind.black);
    }
    return null;
  }

  Merged _merge(Pos from, Pos to, ItemPiece a, {bool unlocked = false}) {
    var level = a.level + 1;
    var bonus = false;
    if (fairyAura.contains(to) &&
        level < maxLevel &&
        _random.nextDouble() < fairyBonusChance) {
      level += 1;
      bonus = true;
    }
    final result = ItemPiece(a.chain, level);
    _cells.remove(from);
    _cells[to] = result;
    mergeCount++;
    if (unlocked) freed.add(to);
    return Merged(result, fairyBonus: bonus, unlocked: unlocked);
  }

  /// 묶인 칸을 지금 풀 수 있는가: 열린 칸(묶이지 않은 칸)과 상하좌우로 맞닿아 있다.
  bool isReachable(Pos p) => [
    (col: p.col, row: p.row - 1),
    (col: p.col - 1, row: p.row),
    (col: p.col + 1, row: p.row),
    (col: p.col, row: p.row + 1),
  ].any((n) => inBoard(n) && _cells[n] is! LockedPiece);

  int get lockedCount => _cells.values.whereType<LockedPiece>().length;

  DropResult _deliver(Pos from, ItemPiece item) {
    final part = (item.chain, item.level);
    if (goalRevealed &&
        goalParts.contains(part) &&
        !goalDelivered.contains(part)) {
      goalDelivered.add(part);
      _cells.remove(from);
      if (item.isSpirit) _recoverGenerator(item.chain);
      if (won) scene.addAll(finaleScene);
      return Delivered(item, toGoal: true);
    }
    for (final order in orders) {
      final slot = order.slotFor(item);
      if (slot == null) continue;
      order.delivered[slot]++;
      _cells.remove(from);
      if (item.isSpirit) _recoverGenerator(item.chain);
      if (order.done) {
        final t = order.template;
        leaves += t.leaves;
        stone += t.stone;
        energy += t.energy; // 주문 보상은 최대치를 넘을 수 있다
        orders.remove(order);
        if (t.isStory) {
          storyDone++;
          dailyLeft = dailiesBetweenStories;
          scene.addAll(t.done);
        }
        _refillOrders();
        return Delivered(item, completed: t);
      }
      return Delivered(item);
    }
    return const Rejected('요정이 지금은 필요 없대요');
  }

  /// 정령을 연구소로 보낸다: 연구 데이터와 숲 분석도가 오르고, 정령은 숲으로 돌아가
  /// 자기 체인의 생성기 횟수를 1 회복시킨다.
  SentToLab _sendToLab(Pos from, ItemPiece spirit) {
    final before = labLevel;
    final research = spiritResearchOf(spirit.level);
    labResearch += research;
    forestAnalysis += research;
    _cells.remove(from);
    _recoverGenerator(spirit.chain);
    final after = labLevel;
    if (after > before) {
      if (before == 1) scene.addAll(labLevelUpScene);
      _refillOrders(); // Lv2: 동시 주문 2개
    }
    return SentToLab(
      spirit,
      research,
      newLabLevel: after > before ? after : null,
    );
  }

  /// 비어 있으면 다음 주문을 받는다: 스토리 주문 1개 → 일상 주문 [dailiesBetweenStories]개 → 다음 스토리.
  /// 막을 닫는 해금 전에는 다음 막 스토리가 나오지 않아 일상 주문이 이어진다.
  /// 연구소 Lv2부터는 [orderSlots]만큼 동시에 받는다. 스토리 주문은 한 번에 하나.
  void _refillOrders() {
    while (orders.length < orderSlots) {
      final story = nextStory;
      final storyActive = orders.any((o) => o.template.isStory);
      if (!storyActive && story != null && dailyLeft == 0 && story.act <= act) {
        orders.add(ActiveOrder(story));
        continue;
      }
      final daily = _pickDaily();
      if (daily == null) return;
      orders.add(ActiveOrder(daily));
      if (dailyLeft > 0) dailyLeft--;
    }
  }

  OrderTemplate? _pickDaily({String? exclude}) {
    final taken = {for (final o in orders) o.template.id};
    final pool = dailyOrders
        .where(
          (t) =>
              t.id != exclude &&
              !taken.contains(t.id) &&
              t.chains.every(unlockedGenerators.contains),
        )
        .toList();
    return pool.isEmpty ? null : pool[_random.nextInt(pool.length)];
  }

  // ── 판매 · 장애물 · 해금 ───────────────────────────────

  /// 아이템을 팔고 단계만큼 코인을 받는다. 판 코인 수 (못 팔면 null).
  int? sell(Pos p) {
    final piece = _cells[p];
    if (piece is! ItemPiece) return null;
    _cells.remove(p);
    coins += piece.level;
    return piece.level;
  }

  int _logsOnBoard() => _cells.values
      .where((p) => p is ItemPiece && p.chain == Chain.wood && p.level == 3)
      .length;

  /// 해금할 수 없으면 이유, 할 수 있으면 null.
  String? unlockBlocker(Chain chain) {
    final spec = generators[chain]!;
    if (unlockedGenerators.contains(chain)) return '이미 열렸어요';
    if (generators[chain]!.leafCost > 0 &&
        storyDone < (chain == Chain.flower ? 1 : 2) * storiesPerAct) {
      return '아직 이야기가 거기까지 오지 않았어요';
    }
    if (leaves < spec.leafCost) return '나뭇잎이 ${spec.leafCost}개 필요해요';
    if (_logsOnBoard() < spec.logCost) {
      return '보드에 ${itemName(Chain.wood, 3)}이 ${spec.logCost}마리 필요해요';
    }
    if (emptyCount + spec.logCost < 1) return '공간이 없어요';
    return null;
  }

  /// 생성기를 열고 요정 가까운 빈칸에 놓는다. 놓인 칸 (못 열면 null).
  Pos? unlockGenerator(Chain chain) {
    if (unlockBlocker(chain) != null) return null;
    final spec = generators[chain]!;
    leaves -= spec.leafCost;
    var logs = spec.logCost;
    for (final e in _cells.entries.toList()) {
      if (logs == 0) break;
      final p = e.value;
      if (p is ItemPiece && p.chain == Chain.wood && p.level == 3) {
        _cells.remove(e.key);
        logs--;
      }
    }
    final pos = _nearestEmpty(fairyPos)!;
    _cells[pos] = _newGenerator(chain);
    unlockedGenerators.add(chain);
    scene.addAll(unlockScenes[chain] ?? const []);
    // 손대지 않은 일상 주문이 걸려 있고 다음 막 스토리가 기다리면 바로 바꿔 준다.
    if (dailyLeft == 0 && !orders.any((o) => o.template.isStory)) {
      final idle = orders
          .where((o) => !o.template.isStory && o.delivered.every((d) => d == 0))
          .toList();
      if (idle.isNotEmpty) orders.remove(idle.last);
    }
    _refillOrders();
    return pos;
  }

  /// 체인별로 산 생성기 수 (살수록 값이 오른다).
  final Map<Chain, int> generatorsBought = {};

  /// 지금 그 체인 생성기를 하나 더 사는 값.
  int generatorPriceNow(Chain chain) =>
      generatorPriceFor(chain, generatorsBought[chain] ?? 0);

  /// 생성기를 하나 더 산다 (나뭇잎). 열린 체인만. 살 수 없으면 이유.
  String? buyBlocker(Chain chain) {
    if (!unlockedGenerators.contains(chain)) return '아직 깨어나지 않은 생성기예요';
    final price = generatorPriceNow(chain);
    if (leaves < price) return '나뭇잎이 $price개 필요해요';
    if (emptyCount < 1) return '공간이 없어요';
    return null;
  }

  /// 생성기를 사서 요정 가까운 빈칸에 놓는다. 놓인 칸 (못 사면 null).
  Pos? buyGenerator(Chain chain) {
    if (buyBlocker(chain) != null) return null;
    leaves -= generatorPriceNow(chain);
    generatorsBought[chain] = (generatorsBought[chain] ?? 0) + 1;
    final pos = _nearestEmpty(fairyPos)!;
    _cells[pos] = _newGenerator(chain);
    return pos;
  }

  /// 일상 주문을 다른 일상 주문으로 바꾼다. 스토리 주문은 바꿀 수 없다.
  void skipOrder([int index = 0]) {
    if (index >= orders.length) return;
    final current = orders[index];
    if (current.template.isStory) return;
    final next = _pickDaily(exclude: current.template.id);
    if (next == null) return;
    orders[index] = ActiveOrder(next);
  }

  /// 말풍선을 탭해 대사 하나를 넘긴다.
  void advanceScene() {
    if (scene.isNotEmpty) scene.removeAt(0);
  }

  // ── 저장 ──────────────────────────────────────────────

  static const int schema = 7;

  Map<String, Object?> toJson() => {
    'schema': schema,
    'energy': energy,
    'lastRegen': lastRegen.toIso8601String(),
    'lastProduce': lastProduce.toIso8601String(),
    'energyCarry': energyCarry,
    'labResearch': labResearch,
    'forestAnalysis': forestAnalysis,
    'leaves': leaves,
    'stone': stone,
    'coins': coins,
    'mergeCount': mergeCount,
    'storyDone': storyDone,
    'dailyLeft': dailyLeft,
    'rainbowSpawned': rainbowSpawned,
    'fusionOn': fusionOn,
    'generatorsBought': {
      for (final MapEntry(:key, :value) in generatorsBought.entries)
        key.name: value,
    },
    'labArrived': labArrived,
    'spiritIntroShown': spiritIntroShown,
    'myceliumHintShown': myceliumHintShown,
    'scene': [
      for (final l in scene) [l.speaker.name, l.text],
    ],
    'freed': [
      for (final p in freed) [p.col, p.row],
    ],
    'generators': [for (final c in unlockedGenerators) c.name],
    'goal': [for (final (c, l) in goalDelivered) '${c.name}:$l'],
    'orders': [
      for (final o in orders) {'id': o.template.id, 'delivered': o.delivered},
    ],
    'cells': [
      for (final MapEntry(key: p, value: piece) in _cells.entries)
        [p.col, p.row, _encode(piece)],
    ],
  };

  static String _encode(Piece p) => switch (p) {
    ItemPiece(:final chain, :final level) => 'i:${chain.name}:$level',
    GeneratorPiece(
      :final chain,
      :final level,
      :final charges,
      :final cooldownUntil,
    ) =>
      'g:${chain.name}:$level:$charges:${cooldownUntil?.toIso8601String() ?? ''}',
    LockedPiece(:final chain, :final level) => 'l:${chain.name}:$level',
    FairyPiece() => 'f',
    ReagentPiece(:final kind) => 'r:${kind.name}',
    LabPiece() => 'lab',
  };

  static Piece _decode(String s) {
    final parts = s.split(':');
    return switch (parts[0]) {
      'i' => ItemPiece(Chain.values.byName(parts[1]), int.parse(parts[2])),
      'g' => GeneratorPiece(
        Chain.values.byName(parts[1]),
        level: int.parse(parts[2]),
        charges: int.parse(parts[3]),
        // 시각에도 ':'가 들어 있어서 나머지를 다시 붙인다.
        cooldownUntil: parts.length > 4 && parts.sublist(4).join(':').isNotEmpty
            ? DateTime.parse(parts.sublist(4).join(':'))
            : null,
      ),
      'l' => LockedPiece(Chain.values.byName(parts[1]), int.parse(parts[2])),
      'f' => const FairyPiece(),
      'r' => ReagentPiece(ReagentKind.values.byName(parts[1])),
      'lab' => const LabPiece(),
      _ => throw FormatException('알 수 없는 칸: $s'),
    };
  }

  /// 저장본을 되살린다. 스키마가 다르거나 깨졌으면 null.
  static ForestGame? fromJson(Map<String, Object?> json, {Random? random}) {
    try {
      if (json['schema'] != schema) return null;
      final g =
          ForestGame._empty(
              random ?? Random(),
              DateTime.parse(json['lastRegen']! as String),
              DateTime.parse(json['lastProduce']! as String),
            )
            ..energyCarry = (json['energyCarry']! as num).toDouble()
            ..labResearch = json['labResearch']! as int
            ..forestAnalysis = json['forestAnalysis']! as int
            ..energy = json['energy']! as int
            ..leaves = json['leaves']! as int
            ..stone = json['stone']! as int
            ..coins = json['coins']! as int
            ..mergeCount = json['mergeCount']! as int
            ..storyDone = json['storyDone']! as int
            ..dailyLeft = json['dailyLeft']! as int
            ..rainbowSpawned = json['rainbowSpawned']! as bool
            ..fusionOn = json['fusionOn']! as bool
            ..labArrived = json['labArrived']! as bool
            ..spiritIntroShown = json['spiritIntroShown'] as bool? ?? false
            ..myceliumHintShown = json['myceliumHintShown'] as bool? ?? false;
      (json['generatorsBought']! as Map).forEach(
        (k, v) =>
            g.generatorsBought[Chain.values.byName(k as String)] = v as int,
      );
      final saved = [
        for (final l in json['scene']! as List)
          if (l case [final String sp, final String text])
            Line(Speaker.values.byName(sp), text),
      ];
      // 예전 판에서 저장한 긴 대사는 버린다 (대사를 줄인 뒤에도 옛 문장이 뜨지 않게).
      if (saved.every((l) => currentStoryLines.contains(l.text))) {
        g.scene.addAll(saved);
      }
      for (final f in json['freed']! as List) {
        final [col, row] = f as List;
        g.freed.add((col: col as int, row: row as int));
      }
      for (final c in json['generators']! as List) {
        g.unlockedGenerators.add(Chain.values.byName(c as String));
      }
      for (final s in json['goal']! as List) {
        final [c, l] = (s as String).split(':');
        g.goalDelivered.add((Chain.values.byName(c), int.parse(l)));
      }
      for (final o in json['orders']! as List) {
        final m = o as Map;
        g.orders.add(
          ActiveOrder(orderById(m['id'] as String), [
            for (final d in m['delivered'] as List) d as int,
          ]),
        );
      }
      for (final c in json['cells']! as List) {
        final [col, row, code] = c as List;
        g._cells[(col: col as int, row: row as int)] = _decode(code as String);
      }
      if (g._cells.values.whereType<FairyPiece>().length != 1) return null;
      if (g._cells.values.whereType<LabPiece>().length != 1) return null;
      g._refillOrders();
      return g;
    } on Object {
      return null;
    }
  }
}
