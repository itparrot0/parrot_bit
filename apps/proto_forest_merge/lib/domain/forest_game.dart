import 'dart:math';

import 'catalog.dart';

export 'catalog.dart';

/// 칸에 놓인 것.
sealed class Piece {
  const Piece();
}

/// 체인 아이템. 1~2단계는 재료, 3단계부터는 정령([isSpirit]).
final class ItemPiece extends Piece {
  const ItemPiece(this.chain, this.level);
  final Chain chain;
  final int level;

  String get name => itemName(chain, level);

  /// 정령: 보드에 있으면 에너지를 만들고, 주문·연구소로 보내면 보드를 떠난다.
  bool get isSpirit => isSpiritLevel(level);

  @override
  bool operator ==(Object other) =>
      other is ItemPiece && other.chain == chain && other.level == level;
  @override
  int get hashCode => Object.hash(chain, level);
}

/// 생성기. 레벨마다 정해진 범위에서 뽑은 [uses]번 쓸 수 있고, 다 쓰면
/// [cooldownUntil]까지 쉰 뒤 횟수를 새로 뽑는다.
final class GeneratorPiece extends Piece {
  const GeneratorPiece(
    this.chain, {
    this.level = 1,
    this.uses = 0,
    this.cooldownUntil,
  });
  final Chain chain;
  final int level;

  /// 남은 횟수.
  final int uses;

  /// 쉬는 중이면 끝나는 때. 쉬는 중에도 정령이 돌려준 횟수는 바로 쓸 수 있다.
  final DateTime? cooldownUntil;

  GeneratorSpec get spec => generators[chain]!;
  GeneratorLevelSpec get levelSpec => generatorLevelSpec(level);
  bool get cooling => cooldownUntil != null;

  GeneratorPiece copyWith({
    int? level,
    int? uses,
    DateTime? cooldownUntil,
    bool clearCooldown = false,
  }) => GeneratorPiece(
    chain,
    level: level ?? this.level,
    uses: uses ?? this.uses,
    cooldownUntil: clearCooldown ? null : (cooldownUntil ?? this.cooldownUntil),
  );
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

/// 요정 NPC. 보드에 하나, 자유롭게 옮길 수 있다. 주문을 받는 곳.
final class FairyPiece extends Piece {
  const FairyPiece();
}

/// 과학자의 시약. 숲에 떨어질 때 보라 시약 두 병을 놓쳤다.
/// - [ReagentKind.purple]: 처음부터 보드에 떨어져 있는 한 병.
/// - [ReagentKind.rainbow]: 나머지 한 병. 꽃밭의 힘에 물들어 꽃 생성기에서 낮은 확률로 한 번 나온다.
/// - [ReagentKind.black]: 두 병을 섞은 것. 연구소 칸에 부으면 융합 장치가 켜진다.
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

/// 연구소 칸. 연구소는 과학자와 함께 통째로 소환돼 숲 옆에 있고, 보드의 이 칸이
/// 연구소로 가는 입구다. 정령을 끌어다 놓으면 연구 데이터가 쌓인다.
final class LabPiece extends Piece {
  const LabPiece();
}

/// 진행 중인 주문.
class ActiveOrder {
  ActiveOrder(this.template, {List<int>? delivered, this.extra = false})
    : delivered = delivered ?? List.filled(template.needs.length, 0);

  final OrderTemplate template;

  /// needs와 같은 순서로, 지금까지 건넨 개수.
  final List<int> delivered;

  /// 연구소 Lv2부터 늘어난 칸의 일상 주문 (이야기 순서와 따로 돈다).
  final bool extra;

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
  const Merged(this.result, {this.unlocked = false});
  final ItemPiece result;

  /// 묶인 칸에 겹쳐서 그 칸을 풀었는가.
  final bool unlocked;

  /// 2단계 재료 둘이 합쳐져 정령이 깨어났는가.
  bool get awakened => result.level == firstSpiritLevel;
}

/// 같은 종류·같은 레벨 생성기 둘을 합쳤다.
final class GeneratorMerged extends DropResult {
  const GeneratorMerged(this.result);
  final GeneratorPiece result;
}

/// 시약 섞기(보라 + 무지개 → 흑색).
final class Combined extends DropResult {
  const Combined(this.result);
  final Piece result;
}

/// 흑색 시약을 연구소 칸에 부어 융합 장치를 켰다.
final class FusionStarted extends DropResult {
  const FusionStarted();
}

final class Delivered extends DropResult {
  const Delivered(
    this.item, {
    this.completed,
    this.toGoal = false,
    this.restored,
  });
  final ItemPiece item;

  /// 이 납품으로 끝난 주문 (보상은 이미 들어갔다).
  final OrderTemplate? completed;

  /// 목표 아이템 재료로 바쳤는가.
  final bool toGoal;

  /// 정령이 자연으로 돌아가 횟수를 1 돌려준 생성기 칸.
  final Pos? restored;
}

/// 정령을 연구소로 보냈다.
final class Researched extends DropResult {
  const Researched(this.item, this.data, {this.levelUp, this.restored});
  final ItemPiece item;
  final int data;

  /// 이번에 오른 연구소 레벨 (오르지 않았으면 null).
  final int? levelUp;

  /// 횟수를 1 돌려받은 생성기 칸.
  final Pos? restored;
}

/// 생성기 탭 결과.
sealed class SpawnResult {
  const SpawnResult();
}

final class Spawned extends SpawnResult {
  const Spawned(this.pos, this.item);
  final Pos pos;

  /// 나온 것 (보통 재료, 드물게 꽃 생성기의 무지개색 시약).
  final Piece item;
}

final class SpawnBlocked extends SpawnResult {
  const SpawnBlocked(this.reason);
  final String reason;
}

/// 숲 테마 한 판의 상태와 규칙. Flutter 없이 테스트한다.
class ForestGame {
  /// [intro]: 새 게임 첫 장면(연구소째 숲 옆에 떨어지는 장면)을 넣는다.
  ForestGame({Random? random, DateTime? now, bool intro = false})
    : _random = random ?? Random(),
      lastRegen = now ?? DateTime.now(),
      lastProduce = now ?? DateTime.now(),
      clock = now ?? DateTime.now() {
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

  ForestGame._empty(this._random, this.lastRegen, this.lastProduce)
    : clock = lastProduce;

  final Random _random;
  final Map<Pos, Piece> _cells = {};

  int energy = maxEnergy;
  DateTime lastRegen;

  /// 정령 생산을 마지막으로 계산한 때, 그리고 아직 1이 안 된 생산분.
  DateTime lastProduce;
  double energyBank = 0;

  /// 규칙이 아는 지금 시각 ([tick]으로 맞춘다). 생성기 쉬는 시간의 기준.
  DateTime clock;

  int leaves = 0;
  int stone = 0;
  int coins = 0;
  int mergeCount = 0;

  /// 누적 연구 데이터 (연구소 레벨). 모든 지역 공통.
  int researchData = 0;

  /// 숲 분석도: 숲 정령을 연구소에 보내 쌓은 데이터. 숲의 변환율을 올린다.
  int forestAnalysis = 0;

  /// 흑색 시약을 연구소에 부어 융합 장치를 켰나.
  bool fusionOn = false;

  /// 체인별로 나뭇잎으로 산 생성기 수 (값이 오른다).
  final Map<Chain, int> generatorsBought = {};

  /// 첫 정령, 정령 둘(균사 안내) 대사를 이미 보여 줬나.
  bool spiritIntroShown = false;
  bool myceliumHintShown = false;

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

  /// 융합 메뉴(실험 플라스크)가 열렸나. 융합 장치를 켜면 열린다.
  bool get fusionUnlocked => fusionOn;

  /// 돌 생성기가 열리면 드워프가 용광로를 예고한다.
  bool get furnaceTeased => unlockedGenerators.contains(Chain.stone);

  // ── 연구소 ──────────────────────────────────────────────

  int get labLevel {
    var level = 1;
    for (var i = 1; i < labLevels.length; i++) {
      if (researchData >= labLevels[i].data) level = i + 1;
    }
    return level;
  }

  /// 다음 레벨이 되는 누적 데이터 (최고 레벨이면 null).
  int? get nextLabData =>
      labLevel < maxLabLevel ? labLevels[labLevel].data : null;

  int get energyCap => energyCapAt(labLevel);
  int get orderSlots => orderSlotsAt(labLevel);
  int get generatorCap => generatorCapAt(labLevel);

  /// 숲의 에너지를 전력으로 바꾸는 비율 (0.5~1.0).
  double get conversionRate =>
      conversionStart +
      (conversionMax - conversionStart) *
          min(1, forestAnalysis / analysisForFullConversion);

  // ── 조회 ──────────────────────────────────────────────

  Map<Pos, Piece> get cells => Map.unmodifiable(_cells);
  Piece? at(Pos p) => _cells[p];

  static bool inBoard(Pos p) =>
      p.col >= 0 && p.col < boardColumns && p.row >= 0 && p.row < boardRows;

  Pos get fairyPos =>
      _cells.entries.firstWhere((e) => e.value is FairyPiece).key;

  int get emptyCount => boardColumns * boardRows - _cells.length;

  static List<Pos> _sides(Pos p) => [
    (col: p.col, row: p.row - 1),
    (col: p.col - 1, row: p.row),
    (col: p.col + 1, row: p.row),
    (col: p.col, row: p.row + 1),
  ];

  bool _isSpiritAt(Pos p) {
    final piece = _cells[p];
    return piece is ItemPiece && piece.isSpirit;
  }

  int get spiritCount =>
      _cells.values.where((p) => p is ItemPiece && p.isSpirit).length;

  /// 균사로 이어진 이웃 정령 수 (상하좌우, 체인 무관, 최대 4).
  int spiritNeighbors(Pos p) => _sides(p).where(_isSpiritAt).length;

  /// 균사로 이어진 정령 짝 (오른쪽·아래쪽만 세어 한 번씩).
  List<(Pos, Pos)> get myceliumLinks => [
    for (final p in _cells.keys)
      if (_isSpiritAt(p))
        for (final n in [
          (col: p.col + 1, row: p.row),
          (col: p.col, row: p.row + 1),
        ])
          if (_isSpiritAt(n)) (p, n),
  ];

  /// 이 칸의 정령이 [spiritPeriod]마다 만드는 전력 (균사 보너스·변환율 포함).
  double spiritOutput(Pos p) {
    final piece = _cells[p];
    if (piece is! ItemPiece || !piece.isSpirit) return 0;
    return spiritProduction[piece.level]! *
        (1 + myceliumBonus * spiritNeighbors(p)) *
        conversionRate;
  }

  /// 보드 위 정령 전체가 [spiritPeriod]마다 만드는 전력.
  double get productionPerPeriod =>
      [for (final p in _cells.keys) spiritOutput(p)].fold(0.0, (a, b) => a + b);

  // ── 시간 ──────────────────────────────────────────────

  /// 시간이 흐른 만큼 예비 발전기와 정령 생산으로 전력을 채우고,
  /// 쉬는 시간이 끝난 생성기의 횟수를 새로 뽑는다.
  void tick(DateTime now) {
    _regen(now);
    _produce(now);
    _finishCooldowns(now);
    if (now.isAfter(clock)) clock = now;
  }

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

  /// 정령 생산. 전력이 가득이면 쉰다 (넘쳐서 쌓이지 않는다).
  void _produce(DateTime now) {
    final dt = now.difference(lastProduce);
    if (dt <= Duration.zero) return;
    lastProduce = now;
    if (energy >= energyCap) {
      energyBank = 0;
      return;
    }
    energyBank +=
        productionPerPeriod * dt.inMicroseconds / spiritPeriod.inMicroseconds;
    final whole = energyBank.floor();
    if (whole <= 0) return;
    energyBank -= whole;
    energy = min(energyCap, energy + whole);
    if (energy >= energyCap) energyBank = 0;
  }

  void _finishCooldowns(DateTime now) {
    for (final e in _cells.entries.toList()) {
      final g = e.value;
      if (g is! GeneratorPiece) continue;
      final until = g.cooldownUntil;
      if (until == null || now.isBefore(until)) continue;
      _cells[e.key] = g.copyWith(
        uses: g.uses + _rollUses(g.level),
        clearCooldown: true,
      );
    }
  }

  /// 다음 에너지 1까지 남은 시간 (가득이면 null).
  Duration? untilNextEnergy(DateTime now) =>
      energy >= energyCap ? null : energyRegen - now.difference(lastRegen);

  // ── 생성 ──────────────────────────────────────────────

  int _rollUses(int level) {
    final s = generatorLevelSpec(level);
    return s.minUses + _random.nextInt(s.maxUses - s.minUses + 1);
  }

  GeneratorPiece _newGenerator(Chain chain, [int level = 1]) =>
      GeneratorPiece(chain, level: level, uses: _rollUses(level));

  SpawnResult tapGenerator(Pos pos) {
    final g = _cells[pos];
    if (g is! GeneratorPiece) return const SpawnBlocked('생성기가 아니에요');
    if (g.uses <= 0) {
      final left = g.cooldownUntil?.difference(clock) ?? Duration.zero;
      return SpawnBlocked('${g.spec.name}이(가) 쉬는 중이에요 (${_fmt(left)} 남음)');
    }
    final target = _nearestEmpty(pos);
    if (target == null) return const SpawnBlocked('공간이 없어요');
    if (energy < 1) return const SpawnBlocked('에너지가 없어요');
    energy -= 1;
    final uses = g.uses - 1;
    _cells[pos] = g.copyWith(
      uses: uses,
      cooldownUntil: uses == 0 && !g.cooling
          ? clock.add(generatorCooldown)
          : null,
    );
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

  static String _fmt(Duration d) {
    final s = max(0, d.inSeconds);
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  /// 정령이 자연으로 돌아가 자기 체인 생성기 횟수를 1 돌려준다.
  /// 쉬는 중인 생성기 → 횟수가 가장 적은 생성기 순으로 고른다. 돌려받은 칸.
  Pos? _restoreUse(Chain chain) {
    MapEntry<Pos, GeneratorPiece>? best;
    for (final e in _cells.entries) {
      final g = e.value;
      if (g is! GeneratorPiece || g.chain != chain) continue;
      final b = best?.value;
      if (b == null ||
          (g.cooling && !b.cooling) ||
          (g.cooling == b.cooling && g.uses < b.uses)) {
        best = MapEntry(e.key, g);
      }
    }
    if (best == null) return null;
    _cells[best.key] = best.value.copyWith(uses: best.value.uses + 1);
    return best.key;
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
      if (!a.isSpirit) return const Rejected('연구소에는 정령만 보낼 수 있어요');
      return _research(from, a);
    }
    if (_isFusionPour(a, b)) {
      // 시약은 사라지고 연구소 칸은 놓은 자리에 남는다.
      _cells.remove(from);
      _cells[to] = const LabPiece();
      fusionOn = true;
      scene.addAll(labScene);
      return const FusionStarted();
    }
    final combined = _combine(a, b);
    if (combined != null) {
      _cells.remove(from);
      _cells[to] = combined;
      scene.addAll(blackReagentScene);
      return Combined(combined);
    }
    if (a is GeneratorPiece &&
        b is GeneratorPiece &&
        a.chain == b.chain &&
        a.level == b.level) {
      if (a.level >= maxGeneratorLevel) {
        return const Rejected('더 합칠 수 없는 최고 레벨이에요');
      }
      if (a.level >= generatorCap) {
        return Rejected('지금은 생성기를 Lv$generatorCap까지만 합칠 수 있어요 (연구소 레벨로 올라가요)');
      }
      final result = _newGenerator(a.chain, a.level + 1);
      _cells.remove(from);
      _cells[to] = result;
      return GeneratorMerged(result);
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

  static bool _isFusionPour(Piece a, Piece? b) =>
      (a == const ReagentPiece(ReagentKind.black) && b is LabPiece) ||
      (a is LabPiece && b == const ReagentPiece(ReagentKind.black));

  /// [a]를 [b]에 놓으면 시약 조합·융합 장치 켜기가 되는가 (드래그 중 칸 빛내기용).
  static bool canCombine(Piece a, Piece? b) =>
      _combine(a, b) != null || _isFusionPour(a, b);

  /// 시약 섞기. 순서는 상관없다. 조합이 아니면 null.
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
    final result = ItemPiece(a.chain, a.level + 1);
    _cells.remove(from);
    _cells[to] = result;
    mergeCount++;
    if (unlocked) freed.add(to);
    final merged = Merged(result, unlocked: unlocked);
    if (merged.awakened && !spiritIntroShown) {
      spiritIntroShown = true;
      scene.addAll(firstSpiritScene);
    }
    if (spiritCount >= 2 && !myceliumHintShown) {
      myceliumHintShown = true;
      scene.addAll(myceliumScene);
    }
    return merged;
  }

  /// 묶인 칸을 지금 풀 수 있는가: 열린 칸(묶이지 않은 칸)과 상하좌우로 맞닿아 있다.
  bool isReachable(Pos p) =>
      _sides(p).any((n) => inBoard(n) && _cells[n] is! LockedPiece);

  int get lockedCount => _cells.values.whereType<LockedPiece>().length;

  DropResult _research(Pos from, ItemPiece spirit) {
    final before = labLevel;
    final data = spiritResearch[spirit.level]!;
    researchData += data;
    forestAnalysis += data;
    _cells.remove(from);
    final restored = _restoreUse(spirit.chain);
    final after = labLevel;
    if (after > before) {
      for (var l = before + 1; l <= after; l++) {
        scene.add(Line(Speaker.scientist, labLevelUpLine(l)));
      }
      _refillOrders();
    }
    return Researched(
      spirit,
      data,
      levelUp: after > before ? after : null,
      restored: restored,
    );
  }

  DropResult _deliver(Pos from, ItemPiece item) {
    final part = (item.chain, item.level);
    if (goalRevealed &&
        goalParts.contains(part) &&
        !goalDelivered.contains(part)) {
      goalDelivered.add(part);
      _cells.remove(from);
      final restored = item.isSpirit ? _restoreUse(item.chain) : null;
      if (won) scene.addAll(finaleScene);
      return Delivered(item, toGoal: true, restored: restored);
    }
    for (final order in orders) {
      final slot = order.slotFor(item);
      if (slot == null) continue;
      order.delivered[slot]++;
      _cells.remove(from);
      final restored = item.isSpirit ? _restoreUse(item.chain) : null;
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
        return Delivered(item, completed: t, restored: restored);
      }
      return Delivered(item, restored: restored);
    }
    return const Rejected('요정이 지금은 필요 없대요');
  }

  /// 이야기 순서를 따르는 주문 (첫 칸).
  ActiveOrder? get mainOrder => orders.where((o) => !o.extra).firstOrNull;

  /// 주문을 채운다. 첫 칸은 스토리 주문 1개 → 일상 주문 [dailiesBetweenStories]개 → 다음 스토리.
  /// 막을 닫는 해금 전에는 다음 막 스토리가 나오지 않아 일상 주문이 이어진다.
  /// 연구소 레벨로 칸이 늘면 남는 칸은 일상 주문으로 채운다.
  void _refillOrders() {
    if (mainOrder == null) {
      final story = nextStory;
      if (story != null && dailyLeft == 0 && story.act <= act) {
        orders.insert(0, ActiveOrder(story));
      } else {
        final daily = _pickDaily(exclude: _orderIds);
        if (daily != null) {
          orders.insert(0, ActiveOrder(daily));
          if (dailyLeft > 0) dailyLeft--;
        }
      }
    }
    while (orders.length < orderSlots) {
      final daily = _pickDaily(exclude: _orderIds);
      if (daily == null) break;
      orders.add(ActiveOrder(daily, extra: true));
    }
  }

  Set<String> get _orderIds => {for (final o in orders) o.template.id};

  OrderTemplate? _pickDaily({Set<String> exclude = const {}}) {
    final pool = dailyOrders
        .where(
          (t) =>
              !exclude.contains(t.id) &&
              t.chains.every(unlockedGenerators.contains),
        )
        .toList();
    return pool.isEmpty ? null : pool[_random.nextInt(pool.length)];
  }

  // ── 판매 · 해금 · 구매 ───────────────────────────────

  /// 아이템을 팔고 단계만큼 코인을 받는다. 판 코인 수 (못 팔면 null).
  int? sell(Pos p) {
    final piece = _cells[p];
    if (piece is! ItemPiece) return null;
    _cells.remove(p);
    coins += piece.level;
    return piece.level;
  }

  int _smallWoodSpirits() => _cells.values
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
    if (_smallWoodSpirits() < spec.logCost) {
      return '보드에 꼬마 나무 정령이 ${spec.logCost}마리 필요해요';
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
    final current = mainOrder;
    if (current != null &&
        !current.template.isStory &&
        current.delivered.every((d) => d == 0) &&
        dailyLeft == 0) {
      orders.remove(current);
    }
    _refillOrders();
    return pos;
  }

  /// 이 체인 생성기를 하나 더 살 때의 값 (나뭇잎).
  int generatorPrice(Chain chain) =>
      generatorBasePrice[chain]! * ((generatorsBought[chain] ?? 0) + 1);

  /// 생성기를 살 수 없으면 이유, 살 수 있으면 null.
  String? buyBlocker(Chain chain) {
    if (!unlockedGenerators.contains(chain)) return '이야기에서 먼저 깨워야 해요';
    if (leaves < generatorPrice(chain)) {
      return '나뭇잎이 ${generatorPrice(chain)}개 필요해요';
    }
    if (emptyCount < 1) return '공간이 없어요';
    return null;
  }

  /// 나뭇잎으로 Lv1 생성기를 사서 요정 가까운 빈칸에 놓는다. 놓인 칸 (못 사면 null).
  Pos? buyGenerator(Chain chain) {
    if (buyBlocker(chain) != null) return null;
    leaves -= generatorPrice(chain);
    generatorsBought[chain] = (generatorsBought[chain] ?? 0) + 1;
    final pos = _nearestEmpty(fairyPos)!;
    _cells[pos] = _newGenerator(chain);
    return pos;
  }

  /// 주문을 다른 일상 주문으로 바꾼다. 스토리 주문은 바꿀 수 없다.
  void skipOrder([int index = 0]) {
    if (index >= orders.length) return;
    final current = orders[index];
    if (current.template.isStory) return;
    final next = _pickDaily(exclude: _orderIds);
    if (next == null) return;
    orders[index] = ActiveOrder(next, extra: current.extra);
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
    'energyBank': energyBank,
    'leaves': leaves,
    'stone': stone,
    'coins': coins,
    'mergeCount': mergeCount,
    'researchData': researchData,
    'forestAnalysis': forestAnalysis,
    'fusionOn': fusionOn,
    'bought': {for (final e in generatorsBought.entries) e.key.name: e.value},
    'spiritIntroShown': spiritIntroShown,
    'myceliumHintShown': myceliumHintShown,
    'storyDone': storyDone,
    'dailyLeft': dailyLeft,
    'rainbowSpawned': rainbowSpawned,
    'scene': [
      for (final l in scene) [l.speaker.name, l.text],
    ],
    'freed': [
      for (final p in freed) [p.col, p.row],
    ],
    'generators': [for (final c in unlockedGenerators) c.name],
    'goal': [for (final (c, l) in goalDelivered) '${c.name}:$l'],
    'orders': [
      for (final o in orders)
        {'id': o.template.id, 'delivered': o.delivered, 'extra': o.extra},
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
      :final uses,
      :final cooldownUntil,
    ) =>
      'g:${chain.name}:$level:$uses:${cooldownUntil?.millisecondsSinceEpoch ?? '-'}',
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
        level: parts.length > 2 ? int.parse(parts[2]) : 1,
        uses: parts.length > 3 ? int.parse(parts[3]) : 0,
        cooldownUntil: parts.length < 5 || parts[4] == '-'
            ? null
            : DateTime.fromMillisecondsSinceEpoch(int.parse(parts[4])),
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
            ..energy = json['energy']! as int
            ..energyBank = (json['energyBank']! as num).toDouble()
            ..leaves = json['leaves']! as int
            ..stone = json['stone']! as int
            ..coins = json['coins']! as int
            ..mergeCount = json['mergeCount']! as int
            ..researchData = json['researchData']! as int
            ..forestAnalysis = json['forestAnalysis']! as int
            ..fusionOn = json['fusionOn']! as bool
            ..spiritIntroShown = json['spiritIntroShown']! as bool
            ..myceliumHintShown = json['myceliumHintShown']! as bool
            ..storyDone = json['storyDone']! as int
            ..dailyLeft = json['dailyLeft']! as int
            ..rainbowSpawned = json['rainbowSpawned']! as bool;
      (json['bought']! as Map).forEach(
        (k, v) =>
            g.generatorsBought[Chain.values.byName(k as String)] = v as int,
      );
      for (final l in json['scene']! as List) {
        final [sp, text] = l as List;
        g.scene.add(Line(Speaker.values.byName(sp as String), text as String));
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
          ActiveOrder(
            orderById(m['id'] as String),
            delivered: [for (final d in m['delivered'] as List) d as int],
            extra: m['extra'] as bool? ?? false,
          ),
        );
      }
      for (final c in json['cells']! as List) {
        final [col, row, code] = c as List;
        g._cells[(col: col as int, row: row as int)] = _decode(code as String);
      }
      if (g._cells.values.whereType<FairyPiece>().length != 1) return null;
      g._refillOrders();
      return g;
    } on Object {
      return null;
    }
  }
}
