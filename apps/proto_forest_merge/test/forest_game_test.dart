import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:proto_forest_merge/domain/forest_game.dart';

/// 정해진 순서로 값을 내는 Random (보너스·생성 확률을 고정한다).
class FixedRandom implements Random {
  FixedRandom(this.doubles);
  final List<double> doubles;
  var _i = 0;
  @override
  double nextDouble() => doubles[_i++ % doubles.length];
  @override
  int nextInt(int max) => 0;
  @override
  bool nextBool() => false;
}

ForestGame newGame({List<double> rolls = const [0.99]}) =>
    ForestGame(random: FixedRandom(rolls), now: DateTime(2026));

/// 보드를 비우고 지정한 칸만 채운다 (요정 위치는 유지).
void clearItems(ForestGame g) {
  for (final p in g.cells.keys.toList()) {
    if (g.at(p) is ItemPiece) g.sell(p);
  }
  g.coins = 0;
}

void main() {
  group('시작 상태', () {
    test('6x8 보드, 장애물 22칸, 요정·그루터기·나뭇가지 2개', () {
      final g = newGame();
      final cells = g.cells.values;
      expect(cells.whereType<ObstaclePiece>(), hasLength(22));
      expect(cells.whereType<FairyPiece>(), hasLength(1));
      expect(cells.whereType<GeneratorPiece>(), hasLength(1));
      expect(cells.whereType<ItemPiece>(), hasLength(2));
      expect(g.emptyCount, 48 - 26);
      expect(g.energy, maxEnergy);
    });

    test('요정은 주문을 하나씩 요청하고, 처음 세 개는 정해진 순서', () {
      final g = newGame();
      expect(g.orders, hasLength(1));
      final seen = <String>[];
      for (var i = 0; i < startOrders.length; i++) {
        seen.add(g.orders.single.template.id);
        g.skipOrder(0);
      }
      expect(seen, startOrders);
      expect(g.orders.single.template.chains, {Chain.wood});
    });
  });

  group('생성기', () {
    test('탭하면 에너지 1을 쓰고 가장 가까운 빈칸에 1단계가 나온다', () {
      final g = newGame();
      final r = g.tapGenerator(startStump) as Spawned;
      expect(r.item, const ItemPiece(Chain.wood, 1));
      final d = max(
        (r.pos.col - startStump.col).abs(),
        (r.pos.row - startStump.row).abs(),
      );
      expect(d, 1);
      expect(g.energy, maxEnergy - 1);
    });

    test('가끔 2단계가 나온다', () {
      final g = newGame(rolls: [0.01]);
      final r = g.tapGenerator(startStump) as Spawned;
      expect(r.item.level, 2);
    });

    test('보드가 꽉 차면 막히고 에너지는 그대로', () {
      final g = newGame();
      while (g.emptyCount > 0) {
        g.tapGenerator(startStump);
      }
      final before = g.energy;
      final r = g.tapGenerator(startStump);
      expect(r, isA<SpawnBlocked>());
      expect((r as SpawnBlocked).reason, '공간이 없어요');
      expect(g.energy, before);
    });

    test('에너지가 0이면 막힌다', () {
      final g = newGame()..energy = 0;
      expect(g.tapGenerator(startStump), isA<SpawnBlocked>());
    });
  });

  group('머지', () {
    test('머지는 맞닿은 장애물 하나만 1씩 깎고, 내구도가 0이 되면 열린다', () {
      final g = newGame();
      clearItems(g);
      // (1,3): 위 (1,2) 덤불, 왼쪽 (0,3) 덤불
      const at = (col: 1, row: 3), from = (col: 1, row: 4);
      Merged mergeAt() {
        final a = (g.tapGenerator(startStump) as Spawned).pos;
        g.drop(a, from);
        final b = (g.tapGenerator(startStump) as Spawned).pos;
        g.drop(b, at);
        final r = g.drop(from, at) as Merged;
        g.sell(at);
        return r;
      }

      final first = mergeAt();
      expect(first.result, const ItemPiece(Chain.wood, 2));
      expect(first.hit, (col: 1, row: 2));
      expect(first.cleared, isEmpty);
      expect((g.at((col: 1, row: 2))! as ObstaclePiece).hp, 2);
      // 두 번째는 덜 깎인 쪽이 아니라 더 깎인 쪽(위)을 또 친다
      expect(mergeAt().hit, (col: 1, row: 2));
      final third = mergeAt();
      expect(third.cleared, [(col: 1, row: 2)]);
      expect(g.at((col: 1, row: 2)), isNull);
      expect(g.at((col: 0, row: 3)), isA<ObstaclePiece>());
      expect(g.mergeCount, 3);
    });

    test('요정 주변 8칸에서 합치면 확률적으로 한 단계 더 올라간다', () {
      // 생성 2번 (0.99 → 1단계), 머지 1번 (0.01 → 보너스)
      final g = newGame(rolls: [0.99, 0.99, 0.01]);
      clearItems(g);
      final f = g.fairyPos;
      final near = (col: f.col - 1, row: f.row - 1);
      expect(g.fairyAura, contains(near));
      final s1 = (g.tapGenerator(startStump) as Spawned).pos;
      final s2 = (g.tapGenerator(startStump) as Spawned).pos;
      g.drop(s1, near);
      final r = g.drop(s2, near) as Merged;
      expect(r.fairyBonus, isTrue);
      expect(r.result.level, 3);
    });

    test('요정 주변이 아니면 보너스 없음', () {
      final g = newGame(rolls: [0.99, 0.99, 0.01]);
      clearItems(g);
      const far = (col: 0, row: 6);
      expect(g.fairyAura, isNot(contains(far)));
      final s1 = (g.tapGenerator(startStump) as Spawned).pos;
      final s2 = (g.tapGenerator(startStump) as Spawned).pos;
      g.drop(s1, far);
      final r = g.drop(s2, far) as Merged;
      expect(r.fairyBonus, isFalse);
      expect(r.result.level, 2);
    });

    test('최고 단계는 합쳐지지 않는다', () {
      final g = newGame();
      final json = g.toJson();
      (json['cells']! as List).addAll(<List<Object>>[
        [1, 4, 'i:wood:7'],
        [1, 3, 'i:wood:7'],
      ]);
      final h = ForestGame.fromJson(json)!;
      expect(h.drop((col: 1, row: 4), (col: 1, row: 3)), isA<Rejected>());
    });
  });

  group('이동', () {
    test('빈칸으로 옮기기, 다른 것과 자리 바꾸기, 장애물은 거절', () {
      final g = newGame();
      const branch = (col: 1, row: 5);
      expect(g.drop(branch, (col: 1, row: 6)), isA<Moved>());
      expect(g.drop((col: 1, row: 6), startStump), isA<Swapped>());
      expect(g.at(startStump), const ItemPiece(Chain.wood, 1));
      expect(g.drop(startStump, (col: 0, row: 0)), isA<Rejected>());
      expect(g.canDrag((col: 0, row: 0)), isFalse);
    });

    test('요정은 보드 어디로든 자유롭게 옮길 수 있다', () {
      final g = newGame();
      expect(g.drop(startFairy, (col: 2, row: 3)), isA<Moved>());
      expect(g.fairyPos, (col: 2, row: 3));
      // 아이템이 있는 칸이면 자리를 바꾼다
      expect(g.drop((col: 2, row: 3), (col: 1, row: 5)), isA<Swapped>());
      expect(g.fairyPos, (col: 1, row: 5));
      // 주변 8칸도 따라 움직인다 (보드 가장자리에서는 줄어든다)
      g.drop((col: 1, row: 5), (col: 0, row: 6));
      expect(g.fairyAura, hasLength(5));
    });
  });

  group('납품', () {
    test('주문 아이템을 요정에 놓으면 납품, 다 채우면 보상', () {
      final g = newGame();
      g.orders
        ..clear()
        ..add(ActiveOrder(orderById('twigs'))); // 나뭇가지 x3 → 나뭇잎 3
      g.tapGenerator(startStump);
      final items = g.cells.entries
          .where((e) => e.value is ItemPiece)
          .map((e) => e.key)
          .toList();
      expect(items, hasLength(3));
      expect(g.drop(items[0], g.fairyPos), isA<Delivered>());
      expect(g.drop(items[1], g.fairyPos), isA<Delivered>());
      final r = g.drop(items[2], g.fairyPos) as Delivered;
      expect(r.completed?.id, 'twigs');
      expect(g.leaves, 3);
      expect(g.orders, hasLength(activeOrderSlots));
      expect(g.at(items[2]), isNull);
    });

    test('주문에 없는 아이템은 거절하고 제자리', () {
      final g = newGame();
      g.orders
        ..clear()
        ..add(ActiveOrder(orderById('one_log')));
      const branch = (col: 1, row: 5);
      expect(g.drop(branch, g.fairyPos), isA<Rejected>());
      expect(g.at(branch), const ItemPiece(Chain.wood, 1));
    });

    test('순수한 원석 + 요정의 화관을 바치면 축복받은 광석 완성', () {
      final json = newGame().toJson();
      (json['cells']! as List).addAll(<List<Object>>[
        [1, 4, 'i:stone:7'],
        [1, 3, 'i:flower:7'],
      ]);
      final g = ForestGame.fromJson(json)!;
      expect(g.won, isFalse);
      expect(
        (g.drop((col: 1, row: 4), g.fairyPos) as Delivered).toGoal,
        isTrue,
      );
      expect(g.won, isFalse);
      g.drop((col: 1, row: 3), g.fairyPos);
      expect(g.won, isTrue);
    });
  });

  group('해금', () {
    test('꽃밭은 나뭇잎 20, 열리면 요정 근처에 놓이고 꽃 주문이 섞일 수 있다', () {
      final g = newGame();
      expect(g.unlockBlocker(Chain.flower), isNotNull);
      g.leaves = 20;
      final pos = g.unlockGenerator(Chain.flower)!;
      expect(g.at(pos), isA<GeneratorPiece>());
      expect(g.leaves, 0);
      expect(g.unlockedGenerators, contains(Chain.flower));
    });

    test('이끼 낀 바위는 나뭇잎 60 + 보드의 통나무 1개, 열리면 용광로 예고', () {
      final json = newGame().toJson()..['leaves'] = 60;
      final g = ForestGame.fromJson(json)!;
      expect(g.unlockBlocker(Chain.stone), contains('통나무'));
      final json2 = g.toJson();
      (json2['cells']! as List).add([1, 4, 'i:wood:3']);
      final h = ForestGame.fromJson(json2)!;
      expect(h.unlockBlocker(Chain.stone), isNull);
      expect(h.furnaceTeased, isFalse);
      h.unlockGenerator(Chain.stone);
      expect(h.furnaceTeased, isTrue);
      expect(h.leaves, 0);
      expect(h.cells.values, isNot(contains(const ItemPiece(Chain.wood, 3))));
    });

    test('장애물은 나뭇잎(덤불)·돌(바위) 5개로 걷어낼 수 있다', () {
      final g = newGame();
      const bush = (col: 0, row: 3), rock = (col: 0, row: 0);
      g.leaves = 4;
      expect(g.clearObstacle(bush), isFalse);
      g.leaves = 5;
      expect(g.clearObstacle(bush), isTrue);
      expect(g.at(bush), isNull);
      expect(g.clearObstacle(rock), isFalse);
      g.stone = 5;
      expect(g.clearObstacle(rock), isTrue);
    });

    test('판매하면 단계만큼 코인', () {
      final g = newGame();
      expect(g.sell((col: 1, row: 5)), 1);
      expect(g.coins, 1);
      expect(g.sell(startStump), isNull);
    });
  });

  group('에너지', () {
    test('2분에 1씩 회복, 최대치에서 멈춘다', () {
      final t0 = DateTime(2026);
      final g = ForestGame(random: FixedRandom([0.99]), now: t0)..energy = 90;
      g.tick(t0.add(const Duration(minutes: 5)));
      expect(g.energy, 92);
      expect(
        g.untilNextEnergy(t0.add(const Duration(minutes: 5))),
        const Duration(minutes: 1),
      );
      g.tick(t0.add(const Duration(hours: 3)));
      expect(g.energy, maxEnergy);
    });
  });

  test('저장하고 되살리면 같은 상태', () {
    final g = newGame();
    g.tapGenerator(startStump);
    g.leaves = 7;
    g.orders.first.delivered[0] = 1;
    final h = ForestGame.fromJson(g.toJson())!;
    expect(h.toJson(), g.toJson());
  });
}
