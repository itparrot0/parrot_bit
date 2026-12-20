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

/// 저장본을 고쳐서 되살린다 (칸 추가·바꾸기용).
ForestGame edit(
  ForestGame g,
  void Function(Map<String, Object?> json, List<Object?> cells) change, {
  List<double> rolls = const [0.99],
}) {
  final json = g.toJson();
  change(json, json['cells']! as List<Object?>);
  return ForestGame.fromJson(json, random: FixedRandom(rolls))!;
}

/// [cells]에서 (col,row) 칸을 [code]로 바꾼다 (없으면 더한다).
void put(List<Object?> cells, int col, int row, String code) {
  cells.removeWhere((c) => (c! as List)[0] == col && (c as List)[1] == row);
  cells.add(<Object>[col, row, code]);
}

/// 보드를 비우고 지정한 칸만 채운다 (요정 위치는 유지).
void clearItems(ForestGame g) {
  for (final p in g.cells.keys.toList()) {
    if (g.at(p) is ItemPiece) g.sell(p);
  }
  g.coins = 0;
}

void main() {
  group('시작 상태', () {
    test('6x8 보드, 묶인 칸 22개, 요정·연구소 칸·그루터기·나뭇가지 2개·잃어버린 시약', () {
      final g = newGame();
      final cells = g.cells.values;
      expect(cells.whereType<LockedPiece>(), hasLength(22));
      expect(cells.whereType<FairyPiece>(), hasLength(1));
      expect(cells.whereType<LabPiece>(), hasLength(1));
      expect(g.at(startLab), isA<LabPiece>());
      expect(cells.whereType<GeneratorPiece>(), hasLength(1));
      expect(cells.whereType<ItemPiece>(), hasLength(2));
      expect(cells.whereType<ReagentPiece>(), hasLength(1));
      expect(g.emptyCount, 48 - 28);
      expect(g.energy, maxEnergy);
      expect(g.labLevel, 1);
      expect(g.fusionOn, isFalse);
    });

    test('첫 부탁은 1막 첫 스토리 주문', () {
      final g = newGame();
      expect(g.orders.single.template.id, 's1_1');
      expect(g.act, 1);
      expect(g.goalRevealed, isFalse);
    });

    test('체인 1~2단계는 재료, 3~7단계는 정령', () {
      expect(const ItemPiece(Chain.wood, 2).isSpirit, isFalse);
      expect(const ItemPiece(Chain.wood, 3).isSpirit, isTrue);
      expect(itemName(Chain.wood, 3), '꼬마 나무 정령');
      expect(itemName(Chain.flower, 7), '화관 정령');
      expect(itemName(Chain.stone, 7), '산맥 정령');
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
      expect((r.item as ItemPiece).level, 2);
    });

    test('보드가 꽉 차면 막히고 에너지는 그대로', () {
      final g = edit(newGame(), (_, cells) {
        put(cells, startStump.col, startStump.row, 'g:wood:1:99:-');
      });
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
    test('같은 아이템을 묶인 칸에 겹치면 머지되면서 칸이 열린다', () {
      final g = newGame();
      const locked = (col: 0, row: 7); // 나뭇가지(1단계)가 묶여 있다
      expect(g.at(locked), isA<LockedPiece>());
      expect(g.isReachable(locked), isTrue);
      final r = g.drop((col: 1, row: 5), locked) as Merged;
      expect(r.unlocked, isTrue);
      expect(r.result, const ItemPiece(Chain.wood, 2));
      expect(g.at(locked), const ItemPiece(Chain.wood, 2));
      expect(g.at((col: 1, row: 5)), isNull);
      expect(g.lockedCount, 21);
      expect(g.mergeCount, 1);
    });

    test('다른 아이템은 묶인 칸에 놓을 수 없다', () {
      final g = newGame();
      const locked = (col: 0, row: 3); // 장작(2단계)
      expect(g.drop((col: 1, row: 5), locked), isA<Rejected>());
      expect(g.at(locked), isA<LockedPiece>());
      expect(g.at((col: 1, row: 5)), const ItemPiece(Chain.wood, 1));
    });

    test('열린 칸과 맞닿지 않은 묶인 칸은 아직 풀 수 없다', () {
      final json = newGame().toJson();
      (json['cells']! as List).add(<Object>[1, 4, 'i:wood:3']);
      final g = ForestGame.fromJson(json)!;
      // (0,1)은 통나무(3단계)가 묶여 있지만 맞닿은 칸이 모두 묶인 칸이다
      expect(g.at((col: 1, row: 2)), isA<LockedPiece>());
      expect(g.isReachable((col: 0, row: 1)), isFalse);
      expect(g.drop((col: 1, row: 4), (col: 0, row: 1)), isA<Rejected>());
      // 바로 아래 줄은 열린 칸과 맞닿아 있다
      expect(g.isReachable((col: 1, row: 2)), isTrue);
    });

    test('2단계 재료 둘을 합치면 정령이 깨어나고, 처음 한 번 대사가 나온다', () {
      final g = edit(newGame(), (_, cells) {
        put(cells, 1, 4, 'i:wood:2');
        put(cells, 2, 4, 'i:wood:2');
      });
      final r = g.drop((col: 1, row: 4), (col: 2, row: 4)) as Merged;
      expect(r.awakened, isTrue);
      expect(r.result, const ItemPiece(Chain.wood, 3));
      expect(g.spiritIntroShown, isTrue);
      expect(g.scene, isNotEmpty);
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

    test('첫 융합은 3막 끝에 공개되기 전엔 받지 않는다', () {
      final json = newGame().toJson();
      (json['cells']! as List).add(<Object>[1, 4, 'i:stone:7']);
      final g = ForestGame.fromJson(json)!;
      expect(g.drop((col: 1, row: 4), g.fairyPos), isA<Rejected>());
    });

    test('순수한 원석 + 요정의 화관을 바치면 첫 융합(축복받은 광석) 완성', () {
      final json = newGame().toJson()..['storyDone'] = storyOrders.length;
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
      expect(g.scene.map((l) => l.speaker), contains(Speaker.dwarf));
    });
  });

  group('해금', () {
    test('꽃밭은 나뭇잎 20, 열리면 요정 근처에 놓이고 꽃 주문이 섞일 수 있다', () {
      final g = newGame()..leaves = 20;
      expect(g.unlockBlocker(Chain.flower), contains('이야기'));
      g.storyDone = storiesPerAct; // 1막 스토리 3개를 마쳤다
      final pos = g.unlockGenerator(Chain.flower)!;
      expect(g.at(pos), isA<GeneratorPiece>());
      expect(g.leaves, 0);
      expect(g.unlockedGenerators, contains(Chain.flower));
      expect(g.act, 2);
      expect(g.scene, isNotEmpty);
      final gen = g.at(pos)! as GeneratorPiece;
      expect(gen.level, 1);
      expect(gen.uses, inInclusiveRange(6, 10));
    });

    test('이끼 낀 바위는 나뭇잎 60 + 보드의 꼬마 나무 정령 1마리, 열리면 용광로 예고', () {
      final json = newGame().toJson()
        ..['leaves'] = 60
        ..['storyDone'] = 2 * storiesPerAct
        ..['generators'] = ['wood', 'flower'];
      final g = ForestGame.fromJson(json)!;
      expect(g.unlockBlocker(Chain.stone), contains('꼬마 나무 정령'));
      final json2 = g.toJson();
      (json2['cells']! as List).add([1, 4, 'i:wood:3']);
      final h = ForestGame.fromJson(json2)!;
      expect(h.unlockBlocker(Chain.stone), isNull);
      expect(h.furnaceTeased, isFalse);
      h.unlockGenerator(Chain.stone);
      expect(h.furnaceTeased, isTrue);
      expect(h.act, 3);
      expect(h.leaves, 0);
      expect(h.cells.values, isNot(contains(const ItemPiece(Chain.wood, 3))));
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

  group('이야기 흐름', () {
    ItemPiece need(ForestGame g, int i) {
      final n = g.orders.single.template.needs[i];
      return ItemPiece(n.chain, n.level);
    }

    /// 지금 주문을 아이템을 직접 놓아 채운다.
    void fulfil(ForestGame g) {
      final t = g.orders.single.template;
      for (var i = 0; i < t.needs.length; i++) {
        for (var k = 0; k < t.needs[i].count; k++) {
          final json = g.toJson();
          final item = need(g, i);
          (json['cells']! as List).add(<Object>[
            2,
            4,
            'i:${item.chain.name}:${item.level}',
          ]);
          final h = ForestGame.fromJson(json, random: FixedRandom([0.99]))!;
          h.drop((col: 2, row: 4), h.fairyPos);
          g
            ..orders.clear()
            ..orders.addAll(h.orders)
            ..scene.addAll(h.scene.skip(g.scene.length))
            ..leaves = h.leaves
            ..stone = h.stone
            ..energy = h.energy
            ..storyDone = h.storyDone
            ..dailyLeft = h.dailyLeft;
        }
      }
    }

    test('스토리 주문 1개 → 일상 주문 2개 → 다음 스토리, 일상만 ↻ 가능', () {
      final g = newGame();
      expect(g.orders.single.template.id, 's1_1');
      g.skipOrder();
      expect(g.orders.single.template.id, 's1_1'); // 스토리는 바꿀 수 없다
      fulfil(g);
      expect(g.storyDone, 1);
      expect(g.scene.first.text, contains('따뜻해'));
      expect(g.orders.single.template.isStory, isFalse);
      fulfil(g);
      expect(g.orders.single.template.isStory, isFalse);
      fulfil(g);
      expect(g.orders.single.template.id, 's1_2');
    });

    test('막의 스토리를 다 마치면 해금 전까지 일상 주문만 나온다', () {
      final json = newGame().toJson()
        ..['storyDone'] = storiesPerAct
        ..['orders'] = <Object>[];
      final g = ForestGame.fromJson(json)!;
      expect(g.actComplete, isTrue);
      expect(g.orders.single.template.isStory, isFalse);
      g.leaves = 20;
      g.unlockGenerator(Chain.flower);
      // 손대지 않은 일상 주문은 다음 막 첫 스토리로 바로 바뀐다
      expect(g.orders.single.template.id, 's2_1');
    });

    test('대사는 탭으로 하나씩 넘어간다', () {
      final g = newGame()
        ..scene.addAll(const [
          Line(Speaker.fairy, 'a'),
          Line(Speaker.dwarf, 'b'),
        ]);
      g.advanceScene();
      expect(g.scene.single.text, 'b');
    });

    test('풀린 칸은 기록된다 (이음돌로 빛줄기)', () {
      final g = newGame();
      g.drop((col: 1, row: 5), (col: 0, row: 7));
      expect(g.freed, {(col: 0, row: 7)});
      expect(ForestGame.fromJson(g.toJson())!.freed, g.freed);
    });
  });

  group('균사 생산', () {
    test('상하좌우로 붙은 정령 하나마다 +20%, 대각선은 안 치고 체인은 섞여도 된다', () {
      final g = edit(newGame(), (_, cells) {
        put(cells, 2, 4, 'i:wood:3'); // 가운데
        put(cells, 1, 4, 'i:flower:3'); // 왼쪽
        put(cells, 3, 4, 'i:stone:3'); // 오른쪽
        put(cells, 1, 3, 'i:wood:3'); // 왼쪽 위 (가운데와 대각선)
      });
      const mid = (col: 2, row: 4);
      expect(g.spiritNeighbors(mid), 2);
      expect(
        g.spiritOutput(mid),
        closeTo(spiritProduction[3]! * 1.4 * conversionStart, 1e-9),
      );
      expect(g.myceliumLinks, hasLength(3)); // 가운데-왼쪽, 가운데-오른쪽, 왼쪽-왼쪽 위
    });

    test('이웃은 최대 4마리, +80%', () {
      final g = edit(newGame(), (_, cells) {
        put(cells, 2, 4, 'i:wood:7');
        put(cells, 1, 4, 'i:wood:3');
        put(cells, 3, 4, 'i:wood:3');
        put(cells, 2, 3, 'i:wood:3');
        put(cells, 2, 5, 'i:wood:3');
      });
      expect(g.spiritNeighbors((col: 2, row: 4)), 4);
      expect(
        g.spiritOutput((col: 2, row: 4)),
        closeTo(10 * 1.8 * conversionStart, 1e-9),
      );
    });

    test('정령은 10분마다 생산하고 전력이 가득이면 쉰다', () {
      final t0 = DateTime(2026);
      final g = edit(ForestGame(random: FixedRandom([0.99]), now: t0), (
        json,
        cells,
      ) {
        json['energy'] = 50;
        put(cells, 2, 4, 'i:wood:7'); // 10 × 변환율 50% = 10분에 5
      });
      expect(g.productionPerPeriod, closeTo(5, 1e-9));
      g.lastRegen = t0.add(const Duration(days: 1)); // 예비 발전기는 빼고 본다
      g.tick(t0.add(const Duration(minutes: 20)));
      expect(g.energy, 60);
      g.tick(t0.add(const Duration(hours: 10)));
      expect(g.energy, g.energyCap);
      expect(g.energyBank, 0);
    });

    test('보드에 정령이 둘 생기면 균사 안내가 한 번 나온다', () {
      final g = edit(newGame(), (_, cells) {
        put(cells, 1, 4, 'i:wood:3');
        put(cells, 2, 4, 'i:wood:2');
        put(cells, 3, 4, 'i:wood:2');
      });
      g.drop((col: 3, row: 4), (col: 2, row: 4));
      expect(g.myceliumHintShown, isTrue);
      expect(g.scene.last.text, contains('균사'));
    });
  });

  group('생성기 횟수', () {
    test('레벨 범위 안의 횟수를 다 쓰면 30분 쉬고, 끝나면 횟수를 새로 뽑는다', () {
      final t0 = DateTime(2026);
      final g = ForestGame(random: FixedRandom([0.99]), now: t0);
      var gen = g.at(startStump)! as GeneratorPiece;
      expect(gen.uses, generatorLevels[0].minUses); // FixedRandom.nextInt → 0
      for (var i = 0; i < 6; i++) {
        expect(g.tapGenerator(startStump), isA<Spawned>());
      }
      gen = g.at(startStump)! as GeneratorPiece;
      expect(gen.uses, 0);
      expect(gen.cooldownUntil, t0.add(generatorCooldown));
      final blocked = g.tapGenerator(startStump) as SpawnBlocked;
      expect(blocked.reason, contains('쉬는 중'));

      g.tick(t0.add(const Duration(minutes: 29)));
      expect((g.at(startStump)! as GeneratorPiece).cooling, isTrue);
      g.tick(t0.add(const Duration(minutes: 30)));
      gen = g.at(startStump)! as GeneratorPiece;
      expect(gen.cooling, isFalse);
      expect(gen.uses, 6);
    });

    test('정령을 쓰면 그 체인 생성기 횟수가 1 돌아오고, 쉬는 중이어도 바로 한 번 쓸 수 있다', () {
      final t0 = DateTime(2026);
      final g = edit(ForestGame(random: FixedRandom([0.99]), now: t0), (
        json,
        cells,
      ) {
        put(
          cells,
          startStump.col,
          startStump.row,
          'g:wood:1:0:${t0.add(generatorCooldown).millisecondsSinceEpoch}',
        );
        put(cells, 1, 4, 'i:wood:3');
      });
      g.clock = t0;
      final r = g.drop((col: 1, row: 4), startLab) as Researched;
      expect(r.restored, startStump);
      final gen = g.at(startStump)! as GeneratorPiece;
      expect(gen.uses, 1);
      expect(gen.cooling, isTrue);
      expect(g.tapGenerator(startStump), isA<Spawned>());
      expect(g.tapGenerator(startStump), isA<SpawnBlocked>());
    });

    test('정령을 주문에 내도 생성기 횟수가 돌아온다', () {
      final g = edit(newGame(), (json, cells) {
        put(cells, startStump.col, startStump.row, 'g:wood:1:2:-');
        put(cells, 1, 4, 'i:wood:3');
        json['orders'] = [
          {
            'id': 'one_log',
            'delivered': [0],
          },
        ];
      });
      final r = g.drop((col: 1, row: 4), g.fairyPos) as Delivered;
      expect(r.completed?.id, 'one_log');
      expect(r.restored, startStump);
      expect((g.at(startStump)! as GeneratorPiece).uses, 3);
    });

    test('나뭇잎으로 사고, 살수록 값이 오른다. 깨우지 않은 체인은 못 산다', () {
      final g = newGame()..leaves = 100;
      expect(g.generatorPrice(Chain.wood), generatorBasePrice[Chain.wood]);
      expect(g.buyBlocker(Chain.flower), contains('깨워야'));
      final pos = g.buyGenerator(Chain.wood)!;
      expect(g.at(pos), isA<GeneratorPiece>());
      expect(g.leaves, 100 - generatorBasePrice[Chain.wood]!);
      expect(g.generatorPrice(Chain.wood), generatorBasePrice[Chain.wood]! * 2);
    });

    test('같은 종류·같은 레벨 생성기 둘을 겹치면 레벨업, 상한은 연구소 레벨로 오른다', () {
      final g = edit(newGame(), (_, cells) {
        put(cells, 1, 4, 'g:wood:1:0:-');
        put(cells, 2, 4, 'g:wood:2:3:-');
        put(cells, 3, 4, 'g:wood:2:3:-');
        put(cells, 4, 4, 'g:flower:1:3:-');
      });
      final r = g.drop((col: 1, row: 4), startStump) as GeneratorMerged;
      expect(r.result.level, 2);
      expect(r.result.uses, generatorLevels[1].minUses); // 새 레벨 범위로 다시 뽑는다
      expect(g.at((col: 1, row: 4)), isNull);
      // 종류가 다르면 자리만 바뀐다
      expect(g.drop((col: 4, row: 4), startStump), isA<Swapped>());
      // 연구소 Lv1~3은 Lv2까지
      expect(g.generatorCap, 2);
      expect(g.drop((col: 2, row: 4), (col: 3, row: 4)), isA<Rejected>());
      g.researchData = labLevels[3].data; // 연구소 Lv4
      expect(g.generatorCap, 3);
      final up = g.drop((col: 2, row: 4), (col: 3, row: 4)) as GeneratorMerged;
      expect(up.result.level, 3);
    });

    test('높은 레벨일수록 2단계가 자주 나온다', () {
      final g = edit(newGame(rolls: [0.25]), (_, cells) {
        put(cells, startStump.col, startStump.row, 'g:wood:3:5:-');
      }, rolls: [0.25]);
      final r = g.tapGenerator(startStump) as Spawned;
      expect((r.item as ItemPiece).level, 2); // Lv3은 30%
      final h = edit(newGame(), (_, cells) {}, rolls: [0.25]);
      expect(
        ((h.tapGenerator(startStump) as Spawned).item as ItemPiece).level,
        1,
      );
    });
  });

  group('연구소', () {
    test('정령만 연구소 칸에 보낼 수 있고, 단계별 연구 데이터와 숲 분석도가 쌓인다', () {
      final g = edit(newGame(), (_, cells) {
        put(cells, 1, 4, 'i:wood:2');
        put(cells, 2, 4, 'i:flower:5');
      });
      expect(g.drop((col: 1, row: 4), startLab), isA<Rejected>());
      final r = g.drop((col: 2, row: 4), startLab) as Researched;
      expect(r.data, spiritResearch[5]);
      expect(g.researchData, spiritResearch[5]);
      expect(g.forestAnalysis, spiritResearch[5]);
      expect(g.at((col: 2, row: 4)), isNull);
      expect(g.at(startLab), isA<LabPiece>());
      expect(g.conversionRate, greaterThan(conversionStart));
    });

    test('연구소 레벨: Lv2 동시 주문 2개, Lv3 전력 최대 120', () {
      final g = edit(newGame(), (json, cells) {
        json['researchData'] = 28;
        put(cells, 1, 4, 'i:wood:3');
      });
      expect(g.labLevel, 1);
      expect(g.orders, hasLength(1));
      final r = g.drop((col: 1, row: 4), startLab) as Researched;
      expect(r.levelUp, 2);
      expect(g.labLevel, 2);
      expect(g.orders, hasLength(2));
      expect(g.orders.first.template.id, 's1_1'); // 이야기 주문은 그대로 첫 칸
      expect(g.orders.last.extra, isTrue);
      expect(g.scene.last.speaker, Speaker.scientist);
      g.researchData = labLevels[2].data;
      expect(g.labLevel, 3);
      expect(g.energyCap, 120);
    });
  });

  test('저장하고 되살리면 같은 상태', () {
    final g = newGame();
    g.tapGenerator(startStump);
    g.leaves = 7;
    g.orders.first.delivered[0] = 1;
    g.researchData = 40; // 주문 2칸
    g.fusionOn = true;
    g.generatorsBought[Chain.wood] = 1;
    final h = ForestGame.fromJson(g.toJson())!;
    expect(h.orders, hasLength(2)); // 되살릴 때 늘어난 칸을 채운다
    final k = ForestGame.fromJson(h.toJson())!;
    expect(k.toJson(), h.toJson());
    expect(k.toJson()['cells'], g.toJson()['cells']);
  });

  test('새 게임은 과학자가 숲에 떨어지는 장면으로 시작한다', () {
    final g = ForestGame(random: FixedRandom([0.9]), intro: true);
    expect(g.scene, isNotEmpty);
    expect(g.scene.map((l) => l.speaker), contains(Speaker.scientist));
    expect(ForestGame(random: FixedRandom([0.9])).scene, isEmpty);
  });

  test('시약: 꽃 생성기의 무지개 시약 + 보라 시약 → 흑색, 흑색을 연구소 칸에 → 융합 장치', () {
    final g = newGame(rolls: [0.01])
      ..leaves = 20
      ..storyDone = storiesPerAct;
    expect(g.at(startReagent), const ReagentPiece(ReagentKind.purple));
    expect(g.fusionUnlocked, isFalse);
    final gen = g.unlockGenerator(Chain.flower)!;
    g.scene.clear();

    final first = g.tapGenerator(gen) as Spawned;
    expect(first.item, const ReagentPiece(ReagentKind.rainbow));
    expect(g.rainbowSpawned, isTrue);
    expect(g.scene.map((l) => l.speaker), contains(Speaker.scientist));
    // 무지개 시약은 한 번만
    expect((g.tapGenerator(gen) as Spawned).item, isA<ItemPiece>());

    final mixed = g.drop(first.pos, startReagent) as Combined;
    expect(mixed.result, const ReagentPiece(ReagentKind.black));
    expect(g.at(first.pos), isNull);

    // 흑색 시약을 연구소 칸에 부으면 융합 장치가 켜진다
    expect(g.drop(startReagent, startLab), isA<FusionStarted>());
    expect(g.at(startLab), isA<LabPiece>());
    expect(g.at(startReagent), isNull);
    expect(g.fusionUnlocked, isTrue);
    expect(ForestGame.fromJson(g.toJson())!.fusionUnlocked, isTrue);
  });
}
