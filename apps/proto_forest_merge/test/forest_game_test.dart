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

/// 저장본에 칸을 덧붙여 되살린다 (지정한 칸이 비어 있어야 한다).
ForestGame place(ForestGame g, Map<Pos, String> codes) {
  final json = g.toJson();
  final cells = json['cells']! as List;
  codes.forEach((p, code) {
    assert(g.at(p) == null, '$p is not empty');
    cells.add([p.col, p.row, code]);
  });
  final random = g.debugRandom;
  return ForestGame.fromJson(json, random: random)!;
}

void main() {
  group('시작 상태', () {
    test('6x8 보드, 묶인 칸 22개, 요정·연구소·그루터기·나뭇가지 2개·잃어버린 시약', () {
      final g = newGame();
      final cells = g.cells.values;
      expect(cells.whereType<LockedPiece>(), hasLength(22));
      expect(cells.whereType<FairyPiece>(), hasLength(1));
      expect(cells.whereType<GeneratorPiece>(), hasLength(1));
      expect(cells.whereType<ItemPiece>(), hasLength(2));
      expect(cells.whereType<ReagentPiece>(), hasLength(1));
      expect(g.at(startLab), isA<LabPiece>());
      expect(g.emptyCount, 48 - 28);
      expect(g.energy, maxEnergy);
    });

    test('첫 부탁은 1막 첫 스토리 주문, 꽃 핀 흙은 처음부터 켜져 있다', () {
      final g = newGame();
      expect(g.orders.single.template.id, 's1_1');
      expect(g.act, 1);
      expect(g.auraActive, fairyAuraFromStart);
      expect(g.fairyAura, hasLength(fairyAuraFromStart ? 8 : 0));
      expect(g.goalRevealed, isFalse);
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
      final g = newGame();
      (g.at(startStump)! as GeneratorPiece).charges = 999;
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

    test('요정 주변 8칸에서 합치면 확률적으로 한 단계 더 올라간다', () {
      // 생성 2번 (0.99 → 1단계), 머지 1번 (0.01 → 보너스)
      final g = newGame(rolls: [0.99, 0.99, 0.01]);
      g.unlockedGenerators.add(Chain.flower); // 꽃밭이 깨어나면 요정의 힘이 돌아온다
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
      g.unlockedGenerators.add(Chain.flower);
      clearItems(g);
      const far = (col: 1, row: 7);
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
      g.unlockedGenerators.add(Chain.flower);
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
      expect(g.auraActive, isTrue);
      expect(g.scene, isNotEmpty);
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

  test('저장하고 되살리면 같은 상태', () {
    final g = newGame();
    g.tapGenerator(startStump);
    g.leaves = 7;
    g.orders.first.delivered[0] = 1;
    final h = ForestGame.fromJson(g.toJson())!;
    expect(h.toJson(), g.toJson());
  });

  test('새 게임은 과학자가 숲에 떨어지는 장면으로 시작한다', () {
    final g = ForestGame(random: FixedRandom([0.9]), intro: true);
    expect(g.scene, isNotEmpty);
    expect(g.scene.map((l) => l.speaker), contains(Speaker.scientist));
    expect(ForestGame(random: FixedRandom([0.9])).scene, isEmpty);
  });

  test('시약: 꽃 생성기의 무지개 시약 + 보라 시약 → 흑색, 흑색 + 연구소 → 융합 장치', () {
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

    // 흑색 시약을 연구소 칸에 붓는다: 시약은 사라지고 연구소는 제자리
    expect(g.canCombine(g.at(startReagent)!, g.at(startLab)), isTrue);
    expect(g.drop(startReagent, startLab), isA<FusionPowered>());
    expect(g.at(startReagent), isNull);
    expect(g.at(startLab), isA<LabPiece>());
    expect(g.fusionUnlocked, isTrue);
    expect(ForestGame.fromJson(g.toJson())!.fusionUnlocked, isTrue);
  });

  test('나무 7단계(숲지기 정령)에 흑색 시약을 부어도 연구소가 생기지 않는다', () {
    final g = place(newGame(), {
      (col: 1, row: 4): 'i:wood:7',
      (col: 2, row: 4): 'r:black',
    });
    expect(g.drop((col: 2, row: 4), (col: 1, row: 4)), isA<Swapped>());
    expect(g.cells.values.whereType<LabPiece>(), hasLength(1));
  });

  group('정령', () {
    test('3단계부터 정령, 이름은 기획 문서의 임시 이름', () {
      expect(const ItemPiece(Chain.wood, 2).isSpirit, isFalse);
      expect(const ItemPiece(Chain.wood, 3).isSpirit, isTrue);
      expect(itemName(Chain.wood, 3), '꼬마 나무 정령');
      expect(itemName(Chain.flower, 7), '화관 정령');
      expect(itemName(Chain.stone, 7), '산맥 정령');
    });

    test('보드에 두면 10분마다 에너지를 만든다 (숲 변환율 50%)', () {
      final t0 = DateTime(2026);
      final g = place(
        ForestGame(random: FixedRandom([0.99]), now: t0)..energy = 50,
        {(col: 1, row: 4): 'i:wood:3'},
      );
      expect(g.conversionRate, 0.5);
      expect(g.powerPerTick, closeTo(0.5, 1e-9));
      g.tick(t0.add(const Duration(minutes: 20)));
      // 예비 발전기 20분 = 10, 정령 1.0
      expect(g.energy, 61);
    });

    test('균사: 상하좌우로 붙은 정령마다 +20%, 대각선은 안 친다', () {
      final g = place(newGame(), {
        (col: 1, row: 4): 'i:wood:3',
        (col: 2, row: 4): 'i:flower:3',
        (col: 3, row: 3): 'i:stone:3', // (2,4)와 대각선
      });
      expect(g.linkedSpirits((col: 1, row: 4)), 1);
      expect(g.linkedSpirits((col: 3, row: 3)), 0);
      expect(g.spiritOutputAt((col: 1, row: 4)), closeTo(1.2, 1e-9));
      // (1.2 + 1.2 + 1.0) x 0.5
      expect(g.powerPerTick, closeTo(1.7, 1e-9));
    });

    test('재료는 생산하지 않고, 축전지 최대치를 넘지 않는다', () {
      final t0 = DateTime(2026);
      final g = place(ForestGame(random: FixedRandom([0.99]), now: t0), {
        (col: 1, row: 4): 'i:wood:2',
        (col: 2, row: 4): 'i:wood:7',
      });
      expect(g.spiritOutputAt((col: 1, row: 4)), 0);
      g.energy = maxEnergy - 1;
      g.tick(t0.add(const Duration(hours: 5)));
      expect(g.energy, maxEnergy);
    });
  });

  group('연구소', () {
    test('정령을 연구소 칸에 놓으면 연구 데이터와 분석도가 오르고 보드를 떠난다', () {
      final g = place(newGame(), {(col: 1, row: 4): 'i:wood:4'});
      final r = g.drop((col: 1, row: 4), startLab) as SentToLab;
      expect(r.research, spiritResearchOf(4));
      expect(r.newLabLevel, isNull);
      expect(g.labResearch, 5);
      expect(g.forestAnalysis, 5);
      expect(g.at((col: 1, row: 4)), isNull);
      expect(g.at(startLab), isA<LabPiece>());
    });

    test('재료는 연구소에 보낼 수 없다', () {
      final g = newGame();
      expect(g.drop((col: 1, row: 5), startLab), isA<Rejected>());
      expect(g.labResearch, 0);
    });

    test('Lv2에서 동시 주문 2개, Lv3에서 전력 최대 120', () {
      final g = place(newGame(), {
        (col: 1, row: 4): 'i:wood:3',
        (col: 2, row: 4): 'i:wood:7',
      })..labResearch = 8;
      g.scene.clear();
      final r = g.drop((col: 1, row: 4), startLab) as SentToLab;
      expect(r.newLabLevel, 2);
      expect(g.labLevel, 2);
      expect(g.orders, hasLength(2));
      expect(g.orders.where((o) => o.template.isStory), hasLength(1));
      expect(g.scene, isNotEmpty);
      expect(g.energyCap, maxEnergy);
      g.drop((col: 2, row: 4), startLab); // +75 → 85
      expect(g.labLevel, 3);
      expect(g.energyCap, 120);
    });

    test('숲 변환율은 분석도에 따라 50%에서 100%까지', () {
      final g = newGame();
      g.forestAnalysis = conversionFullAt ~/ 2;
      expect(g.conversionRate, closeTo(0.75, 1e-9));
      g.forestAnalysis = conversionFullAt * 3;
      expect(g.conversionRate, 1.0);
    });

    test('연구소는 팔 수 없고 요정처럼 옮길 수 있다', () {
      final g = newGame();
      expect(g.sell(startLab), isNull);
      expect(g.drop(startLab, (col: 1, row: 4)), isA<Moved>());
      expect(g.at((col: 1, row: 4)), isA<LabPiece>());
    });
  });

  group('생성기 횟수와 쿨타임', () {
    test('레벨 범위의 횟수를 다 쓰면 쉬고(1막은 짧게), 끝나면 횟수를 새로 정한다', () {
      final t0 = DateTime(2026);
      final g = ForestGame(random: FixedRandom([0.99]), now: t0);
      final stump = g.at(startStump)! as GeneratorPiece;
      expect(stump.level, 1);
      expect(stump.charges, generatorLevels[0].minCharges); // nextInt → 0
      for (var i = 0; i < 6; i++) {
        expect(g.tapGenerator(startStump, now: t0), isA<Spawned>());
      }
      final rest = generatorCooldownForAct(g.act);
      expect(rest, earlyGeneratorCooldown[1]);
      expect(stump.cooldownUntil, t0.add(rest));
      final blocked = g.tapGenerator(startStump, now: t0);
      expect((blocked as SpawnBlocked).reason, contains('쉬는 중'));
      expect(
        g.tapGenerator(
          startStump,
          now: t0.add(rest - const Duration(seconds: 1)),
        ),
        isA<SpawnBlocked>(),
      );
      final later = t0.add(rest);
      expect(g.tapGenerator(startStump, now: later), isA<Spawned>());
      expect(stump.cooldownUntil, isNull);
      expect(stump.charges, 5);
    });

    test('정령을 쓰면 쉬고 있는 그 체인 생성기가 바로 1회 쓸 수 있게 된다', () {
      final t0 = DateTime(2026);
      final g = place(ForestGame(random: FixedRandom([0.99]), now: t0), {
        (col: 1, row: 4): 'i:wood:3',
      });
      final stump = g.at(startStump)! as GeneratorPiece..charges = 1;
      g.tapGenerator(startStump, now: t0);
      final until = stump.cooldownUntil;
      expect(until, isNotNull);
      g.drop((col: 1, row: 4), startLab);
      expect(stump.charges, 1);
      expect(g.tapGenerator(startStump, now: t0), isA<Spawned>());
      expect(g.tapGenerator(startStump, now: t0), isA<SpawnBlocked>());
      expect(stump.cooldownUntil, until);
    });

    test('주문에 정령을 내도 생성기 횟수가 1 회복된다', () {
      final g = place(newGame(), {(col: 1, row: 4): 'i:wood:3'});
      g.orders
        ..clear()
        ..add(ActiveOrder(orderById('one_log')));
      final stump = g.at(startStump)! as GeneratorPiece;
      final before = stump.charges;
      expect(g.drop((col: 1, row: 4), g.fairyPos), isA<Delivered>());
      expect(stump.charges, before + 1);
    });

    test('레벨이 높을수록 2단계가 자주 나온다', () {
      final g = place(newGame(rolls: [0.5]), {
        (col: 1, row: 4): 'g:wood:5:10:',
      });
      final hi = g.tapGenerator((col: 1, row: 4)) as Spawned;
      expect((hi.item as ItemPiece).level, 2); // Lv5 55%
      final lo = g.tapGenerator(startStump) as Spawned;
      expect((lo.item as ItemPiece).level, 1); // Lv1 15%
    });
  });

  group('생성기 사기와 레벨업', () {
    test('나뭇잎으로 열린 체인의 생성기를 산다', () {
      final g = newGame()..leaves = generatorPrice[Chain.wood]!;
      expect(g.buyBlocker(Chain.flower), isNotNull);
      final pos = g.buyGenerator(Chain.wood)!;
      expect(g.at(pos), isA<GeneratorPiece>());
      expect(g.leaves, 0);
      expect(g.buyBlocker(Chain.wood), contains('나뭇잎'));
    });

    test('같은 종류·같은 레벨 둘을 합치면 한 레벨 높은 생성기, 남은 횟수는 합친다', () {
      final g = newGame()..leaves = generatorPrice[Chain.wood]!;
      final bought = g.buyGenerator(Chain.wood)!;
      final r = g.drop(bought, startStump) as GeneratorMerged;
      expect(r.result.level, 2);
      expect(r.result.charges, 2 * generatorLevels[0].minCharges);
      expect(r.result.cooldownUntil, isNull);
      expect(g.at(bought), isNull);
      expect(g.at(startStump), same(r.result));
      expect(g.cells.values.whereType<GeneratorPiece>(), hasLength(1));
    });

    test('레벨이 다르면 자리만 바뀌고, Lv5끼리는 더 합칠 수 없다', () {
      final g = place(newGame(), {
        (col: 1, row: 4): 'g:wood:2:6:',
        (col: 2, row: 4): 'g:wood:5:10:',
        (col: 3, row: 4): 'g:wood:5:10:',
      });
      expect(g.drop((col: 1, row: 4), startStump), isA<Swapped>());
      expect(g.drop((col: 2, row: 4), (col: 3, row: 4)), isA<Rejected>());
    });
  });

  test('저장하고 되살리면 연구소·생성기 쿨타임·정령 생산 상태가 같다', () {
    final t0 = DateTime(2026);
    final g = place(ForestGame(random: FixedRandom([0.99]), now: t0), {
      (col: 1, row: 4): 'i:wood:3',
    });
    final stump = g.at(startStump)! as GeneratorPiece..charges = 1;
    g.tapGenerator(startStump, now: t0);
    g
      ..labResearch = 5
      ..forestAnalysis = 12
      ..energy = 50
      ..tick(t0.add(const Duration(seconds: 40)));
    expect(stump.cooldownUntil, isNotNull);
    final h = ForestGame.fromJson(g.toJson())!;
    expect(h.toJson(), g.toJson());
    expect(
      (h.at(startStump)! as GeneratorPiece).cooldownUntil,
      stump.cooldownUntil,
    );
    expect(h.labLevel, 1);
    expect(h.labResearch, 5);
  });

  test('정령 납품 보상은 단계마다 2배 넘게 오른다', () {
    for (var i = 1; i < spiritOrderLeaves.length; i++) {
      expect(spiritOrderLeaves[i], greaterThan(spiritOrderLeaves[i - 1] * 2));
    }
    for (final t in [...dailyOrders, ...storyOrders]) {
      final spiritLeaves = t.needs
          .where((n) => isSpiritLevel(n.level) && n.level < maxLevel)
          .fold(0, (a, n) => a + spiritOrderLeaves[n.level - 3] * n.count);
      expect(t.leaves, greaterThanOrEqualTo(spiritLeaves), reason: t.id);
    }
  });

  test('연구소 등장 장면을 봤는지와 Lv6 다음 지역 길이 저장된다', () {
    final g = newGame()..labArrived = true;
    expect(g.nextRegionOpen, isFalse);
    g.labResearch = labLevelThresholds.last;
    expect(g.nextRegionOpen, isTrue);
    final h = ForestGame.fromJson(g.toJson())!;
    expect(h.labArrived, isTrue);
    expect(newGame().labArrived, isFalse);
  });

  test('2막은 쉬는 시간이 조금 길고, 3막부터는 기획대로 30분', () {
    expect(generatorCooldownForAct(1), lessThan(generatorCooldownForAct(2)));
    expect(generatorCooldownForAct(2), lessThan(generatorCooldownForAct(3)));
    expect(generatorCooldownForAct(3), generatorCooldown);
    expect(generatorCooldown, const Duration(minutes: 30));
  });

  test('쉬고 있는 생성기를 합치면 쿨타임을 건너뛰지 못한다', () {
    final t0 = DateTime(2026);
    final until = t0.add(const Duration(minutes: 20));
    final g = place(ForestGame(random: FixedRandom([0.99]), now: t0), {
      (col: 1, row: 4): 'g:wood:1:0:${until.toIso8601String()}',
    });
    final stump = g.at(startStump)! as GeneratorPiece..charges = 3;
    final r = g.drop((col: 1, row: 4), startStump) as GeneratorMerged;
    expect(r.result.charges, 3);
    expect(r.result.cooldownUntil, until);
    expect(stump.level, 1);
  });

  test('같은 체인 생성기는 살수록 값이 오른다', () {
    final g = newGame()..leaves = 1000;
    final first = g.generatorPriceNow(Chain.wood);
    expect(first, generatorPrice[Chain.wood]);
    g.buyGenerator(Chain.wood);
    expect(g.leaves, 1000 - first);
    final second = g.generatorPriceNow(Chain.wood);
    expect(second, greaterThan(first));
    expect(
      ForestGame.fromJson(g.toJson())!.generatorPriceNow(Chain.wood),
      second,
    );
  });

  test('연구소 Lv2는 꼬마 정령 5마리면 된다 (첫 세션 안에 레벨업)', () {
    expect(labLevelThresholds[1], lessThanOrEqualTo(5 * spiritResearchOf(3)));
  });

  test('그림 안내: 먼저 정령을 연구소로, 그다음 정령끼리 붙이기, 직접 하면 끝난다', () {
    final g = place(newGame(), {
      (col: 1, row: 4): 'i:wood:3',
      (col: 4, row: 3): 'i:flower:3',
      (col: 2, row: 3): 'i:stone:3',
    });
    final scene = g.scene.length;
    final first = g.dragHint!;
    expect(first.kind, HintKind.lab);
    expect(g.at(first.to), isA<LabPiece>());
    g.noteHints(g.drop((col: 2, row: 3), startLab));
    expect(g.spiritIntroShown, isTrue);
    expect(g.scene.length, scene); // 글 대사는 더 나오지 않는다

    final second = g.dragHint!;
    expect(second.kind, HintKind.mycelium);
    g.noteHints(g.drop(second.from, second.to));
    expect(g.myceliumHintShown, isTrue);
    expect(g.dragHint, isNull);
    final h = ForestGame.fromJson(g.toJson())!;
    expect(h.spiritIntroShown && h.myceliumHintShown, isTrue);
  });

  test('시약도 그림으로 안내한다: 무지개를 보라에, 흑색을 연구소에', () {
    final g = place(newGame(), {(col: 1, row: 4): 'r:rainbow'});
    final mix = g.dragHint!;
    expect(mix.kind, HintKind.mix);
    expect(mix.to, startReagent);
    g.drop(mix.from, mix.to);
    final pour = g.dragHint!;
    expect(pour.kind, HintKind.fusion);
    expect(g.at(pour.to), isA<LabPiece>());
    g.drop(pour.from, pour.to);
    expect(g.fusionOn, isTrue);
    expect(g.dragHint, isNull);
  });

  test('이야기 글은 짧다: 대사 한 줄 40자 이하, 장면은 3줄 이하', () {
    final scenes = [
      mapIntroScene,
      introScene,
      labLevelUpScene,
      rainbowScene,
      blackReagentScene,
      fusionScene,
      finaleScene,
      ...unlockScenes.values,
      for (final o in storyOrders) o.done,
    ];
    for (final scene in scenes) {
      expect(scene.length, lessThanOrEqualTo(3));
      for (final l in scene) {
        expect(l.text.length, lessThanOrEqualTo(40), reason: l.text);
      }
    }
    for (final o in storyOrders) {
      expect(o.request!.length, lessThanOrEqualTo(30), reason: o.id);
    }
  });

  test('예전 판 저장에 남은 긴 대사는 불러올 때 버린다', () {
    final g = ForestGame(random: Random(1), intro: true);
    final json = g.toJson();
    expect(ForestGame.fromJson(json)!.scene.length, introScene.length);
    json['scene'] = [
      ['narrator', '한밤의 연구실. 과학자가 양손에 보라색 시약 두 병을 들고 있다.'],
    ];
    expect(ForestGame.fromJson(json)!.scene, isEmpty);
  });
}
