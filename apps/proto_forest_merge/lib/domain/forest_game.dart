import 'dart:math';

import 'catalog.dart';

export 'catalog.dart';

/// 칸에 놓인 것.
sealed class Piece {
  const Piece();
}

final class ItemPiece extends Piece {
  const ItemPiece(this.chain, this.level);
  final Chain chain;
  final int level;

  String get name => itemName(chain, level);

  @override
  bool operator ==(Object other) =>
      other is ItemPiece && other.chain == chain && other.level == level;
  @override
  int get hashCode => Object.hash(chain, level);
}

final class GeneratorPiece extends Piece {
  const GeneratorPiece(this.chain);
  final Chain chain;
  GeneratorSpec get spec => generators[chain]!;
}

final class ObstaclePiece extends Piece {
  ObstaclePiece(this.kind, [int? hp]) : hp = hp ?? obstacleHp[kind]!;
  final Obstacle kind;

  /// 남은 내구도. 0이 되면 칸이 열린다.
  int hp;
}

/// 요정 NPC. 보드에 하나, 자유롭게 옮길 수 있다.
final class FairyPiece extends Piece {
  const FairyPiece();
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
  const Merged(
    this.result, {
    required this.fairyBonus,
    required this.cleared,
    this.hit,
  });
  final ItemPiece result;

  /// 이 머지로 내구도가 깎인 장애물 칸.
  final Pos? hit;

  /// 요정 주변 보너스로 한 단계 더 올라갔는가.
  final bool fairyBonus;

  /// 이 머지로 열린 장애물 칸 (내구도가 0이 된 것).
  final List<Pos> cleared;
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
  final ItemPiece item;
}

final class SpawnBlocked extends SpawnResult {
  const SpawnBlocked(this.reason);
  final String reason;
}

/// 숲 테마 한 판의 상태와 규칙. Flutter 없이 테스트한다.
class ForestGame {
  ForestGame({Random? random, DateTime? now})
    : _random = random ?? Random(),
      lastRegen = now ?? DateTime.now() {
    startObstacles().forEach((p, o) => _cells[p] = ObstaclePiece(o));
    _cells[startFairy] = const FairyPiece();
    _cells[startStump] = const GeneratorPiece(Chain.wood);
    for (final p in startBranches) {
      _cells[p] = const ItemPiece(Chain.wood, 1);
    }
    unlockedGenerators.add(Chain.wood);
    _refillOrders();
  }

  ForestGame._empty(this._random, this.lastRegen);

  final Random _random;
  final Map<Pos, Piece> _cells = {};

  int energy = maxEnergy;
  DateTime lastRegen;
  int leaves = 0;
  int stone = 0;
  int coins = 0;
  int mergeCount = 0;

  /// 지금까지 받은 주문 수 ([startOrders] 순서를 따라가는 데 쓴다).
  int ordersIssued = 0;

  final Set<Chain> unlockedGenerators = {};
  final List<ActiveOrder> orders = [];

  /// 목표 아이템 재료 중 이미 바친 것.
  final Set<(Chain, int)> goalDelivered = {};

  bool get won => goalDelivered.length == goalParts.length;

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
    final f = fairyPos;
    return {
      for (var dc = -1; dc <= 1; dc++)
        for (var dr = -1; dr <= 1; dr++)
          if (dc != 0 || dr != 0) (col: f.col + dc, row: f.row + dr),
    }.where(inBoard).toSet();
  }

  int get emptyCount => boardColumns * boardRows - _cells.length;

  // ── 에너지 ──────────────────────────────────────────────

  /// 시간이 흐른 만큼 에너지를 채운다. 가득 차 있으면 타이머만 다시 맞춘다.
  void tick(DateTime now) {
    if (energy >= maxEnergy) {
      lastRegen = now;
      return;
    }
    final gained =
        now.difference(lastRegen).inMicroseconds ~/ energyRegen.inMicroseconds;
    if (gained <= 0) return;
    energy = min(maxEnergy, energy + gained);
    lastRegen = energy >= maxEnergy ? now : lastRegen.add(energyRegen * gained);
  }

  /// 다음 에너지 1까지 남은 시간 (가득이면 null).
  Duration? untilNextEnergy(DateTime now) =>
      energy >= maxEnergy ? null : energyRegen - now.difference(lastRegen);

  // ── 생성 ──────────────────────────────────────────────

  SpawnResult tapGenerator(Pos pos) {
    final g = _cells[pos];
    if (g is! GeneratorPiece) return const SpawnBlocked('생성기가 아니에요');
    final target = _nearestEmpty(pos);
    if (target == null) return const SpawnBlocked('공간이 없어요');
    if (energy < 1) return const SpawnBlocked('에너지가 없어요');
    energy -= 1;
    final level = _random.nextDouble() < generatorLevel2Chance ? 2 : 1;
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
    return piece != null && piece is! ObstaclePiece;
  }

  DropResult drop(Pos from, Pos to) {
    final a = _cells[from];
    if (a == null || a is ObstaclePiece) return const Rejected();
    if (!inBoard(to) || from == to) return const Rejected();
    final b = _cells[to];

    if (a is ItemPiece && b is FairyPiece) return _deliver(from, a);
    if (b is ObstaclePiece) return Rejected('${obstacleName[b.kind]}에 막혀 있어요');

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

  Merged _merge(Pos from, Pos to, ItemPiece a) {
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
    final cleared = <Pos>[];
    final hit = _damageNeighbor(to);
    if (hit != null && (_cells[hit]! as ObstaclePiece).hp <= 0) {
      _cells.remove(hit);
      cleared.add(hit);
    }
    return Merged(result, fairyBonus: bonus, cleared: cleared, hit: hit);
  }

  /// 맞닿은 장애물 하나의 내구도를 1 깎는다. 깎은 칸 (없으면 null).
  /// 가장 많이 깎인 것부터 (같으면 위·왼쪽·오른쪽·아래 순).
  Pos? _damageNeighbor(Pos at) {
    Pos? best;
    var bestHp = 1 << 30;
    for (final n in [
      (col: at.col, row: at.row - 1),
      (col: at.col - 1, row: at.row),
      (col: at.col + 1, row: at.row),
      (col: at.col, row: at.row + 1),
    ]) {
      final o = _cells[n];
      if (o is ObstaclePiece && o.hp < bestHp) {
        best = n;
        bestHp = o.hp;
      }
    }
    if (best != null) (_cells[best]! as ObstaclePiece).hp--;
    return best;
  }

  DropResult _deliver(Pos from, ItemPiece item) {
    final part = (item.chain, item.level);
    if (goalParts.contains(part) && !goalDelivered.contains(part)) {
      goalDelivered.add(part);
      _cells.remove(from);
      return Delivered(item, toGoal: true);
    }
    for (final order in orders) {
      final slot = order.slotFor(item);
      if (slot == null) continue;
      order.delivered[slot]++;
      _cells.remove(from);
      if (order.done) {
        final t = order.template;
        leaves += t.leaves;
        stone += t.stone;
        energy += t.energy; // 주문 보상은 최대치를 넘을 수 있다
        orders.remove(order);
        _refillOrders();
        return Delivered(item, completed: t);
      }
      return Delivered(item);
    }
    return const Rejected('요정이 지금은 필요 없대요');
  }

  void _refillOrders({String? exclude}) {
    while (orders.length < activeOrderSlots) {
      final taken = {for (final o in orders) o.template.id, ?exclude};
      final pool = orderTemplates
          .where(
            (t) =>
                !taken.contains(t.id) &&
                t.chains.every(unlockedGenerators.contains),
          )
          .toList();
      if (pool.isEmpty) return;
      final scripted = ordersIssued < startOrders.length
          ? pool.where((t) => t.id == startOrders[ordersIssued]).firstOrNull
          : null;
      orders.add(ActiveOrder(scripted ?? pool[_random.nextInt(pool.length)]));
      ordersIssued++;
    }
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

  /// 장애물 걷어내기 비용이 충분한가.
  bool canClear(Pos p) => switch (_cells[p]) {
    ObstaclePiece(kind: Obstacle.bush) => leaves >= obstacleClearCost,
    ObstaclePiece(kind: Obstacle.rock) => stone >= obstacleClearCost,
    _ => false,
  };

  bool clearObstacle(Pos p) {
    final o = _cells[p];
    if (o is! ObstaclePiece || !canClear(p)) return false;
    if (o.kind == Obstacle.bush) {
      leaves -= obstacleClearCost;
    } else {
      stone -= obstacleClearCost;
    }
    _cells.remove(p);
    return true;
  }

  int _logsOnBoard() => _cells.values
      .where((p) => p is ItemPiece && p.chain == Chain.wood && p.level == 3)
      .length;

  /// 해금할 수 없으면 이유, 할 수 있으면 null.
  String? unlockBlocker(Chain chain) {
    final spec = generators[chain]!;
    if (unlockedGenerators.contains(chain)) return '이미 열렸어요';
    if (leaves < spec.leafCost) return '나뭇잎이 ${spec.leafCost}개 필요해요';
    if (_logsOnBoard() < spec.logCost) {
      return '보드에 통나무가 ${spec.logCost}개 필요해요';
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
    _cells[pos] = GeneratorPiece(chain);
    unlockedGenerators.add(chain);
    _refillOrders();
    return pos;
  }

  /// 주문 하나를 버리고 다른 주문을 받는다 (막혔을 때용). 대신할 주문이 없으면 그대로.
  void skipOrder(int index) {
    if (index < 0 || index >= orders.length) return;
    final old = orders.removeAt(index);
    _refillOrders(exclude: old.template.id);
    if (orders.length < activeOrderSlots) orders.insert(index, old);
  }

  // ── 저장 ──────────────────────────────────────────────

  static const int schema = 2;

  Map<String, Object?> toJson() => {
    'schema': schema,
    'energy': energy,
    'lastRegen': lastRegen.toIso8601String(),
    'leaves': leaves,
    'stone': stone,
    'coins': coins,
    'mergeCount': mergeCount,
    'ordersIssued': ordersIssued,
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
    GeneratorPiece(:final chain) => 'g:${chain.name}',
    ObstaclePiece(:final kind, :final hp) => 'o:${kind.name}:$hp',
    FairyPiece() => 'f',
  };

  static Piece _decode(String s) {
    final parts = s.split(':');
    return switch (parts[0]) {
      'i' => ItemPiece(Chain.values.byName(parts[1]), int.parse(parts[2])),
      'g' => GeneratorPiece(Chain.values.byName(parts[1])),
      'o' => ObstaclePiece(
        Obstacle.values.byName(parts[1]),
        int.parse(parts[2]),
      ),
      'f' => const FairyPiece(),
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
            )
            ..energy = json['energy']! as int
            ..leaves = json['leaves']! as int
            ..stone = json['stone']! as int
            ..coins = json['coins']! as int
            ..mergeCount = json['mergeCount']! as int
            ..ordersIssued = json['ordersIssued']! as int;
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
      g._refillOrders();
      return g;
    } on Object {
      return null;
    }
  }
}
