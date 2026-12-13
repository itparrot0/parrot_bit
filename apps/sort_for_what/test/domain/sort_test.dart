import 'package:sort_for_what/domain/sort.dart';
import 'package:sort_for_what/domain/stage_seeds.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('1~60 스테이지: 꽃마다 4송이, 빈 화분 2개, 처음부터 완성된 화분 없음, 풀린다', () {
    for (var s = 1; s <= 60; s++) {
      final l = generateSort(s);
      final n = colorsFor(s);
      expect(l.pots.length, n + emptyPots, reason: 'stage $s');
      expect(l.pots.where((p) => p.isEmpty).length, emptyPots);
      final count = <int, int>{};
      for (final p in l.pots) {
        for (final c in p) {
          count[c] = (count[c] ?? 0) + 1;
        }
      }
      expect(count.length, n, reason: 'stage $s');
      expect(count.values.every((v) => v == potCap), isTrue);
      expect(
        l.pots.any((p) => p.isNotEmpty && p.every((c) => c == p.first)),
        isFalse,
      );
      expect(solveSort(l.pots, limit: 500000), isNotNull, reason: 'stage $s');
    }
  });

  test('같은 스테이지는 언제나 같은 판', () {
    expect(generateSort(17).pots, generateSort(17).pots);
  });

  test('옮기기: 같은 꽃 위나 빈 화분에만, 붙은 같은 꽃은 한꺼번에', () {
    final g = SortGame(SortLevel(1, [
      [0, 1, 1],
      [2, 1],
      [0],
      [],
    ]));
    expect(g.canMove(0, 1), isTrue); // 1 위에 1
    expect(g.canMove(0, 2), isFalse); // 0 위에 1 은 안 됨
    expect(g.move(0, 3), 2); // 1 두 송이를 빈 화분으로
    expect([for (final f in g.pots[3]) g.kind[f]], [1, 1]);
    expect(g.move(1, 3), 1);
    expect(g.full(3), isFalse); // 3송이뿐
    g.undo();
    expect(g.pots[3].length, 2);
    expect(g.canAddPot, isTrue);
    g.addPot();
    expect(g.pots.length, 5);
    expect(g.canAddPot, isFalse);
  });

  test('해법대로 옮기면 완성된다', () {
    final l = generateSort(8);
    final g = SortGame(l);
    // 풀이기와 같은 방식(같은 꽃 위 먼저)으로 끝까지 탐색해 실제로 완성되는지 확인
    final seen = <String>{};
    String key() => (g.pots
            .map((p) => p.map((f) => g.kind[f]).join(','))
            .toList()
          ..sort())
        .join('|');
    bool rec() {
      if (g.won) return true;
      if (!seen.add(key())) return false;
      for (var a = 0; a < g.pots.length; a++) {
        for (var b = 0; b < g.pots.length; b++) {
          if (!g.canMove(a, b)) continue;
          if (g.pots[b].isEmpty && g.run(a) == g.pots[a].length) continue;
          g.move(a, b);
          if (rec()) return true;
          g.undo();
        }
      }
      return false;
    }

    expect(rec(), isTrue);
    expect(g.done, l.colors);
  });

  test('난이도 계획: 1~3판은 쉽고, 10판마다 어려운 판, 종류는 3에서 7까지', () {
    expect([for (var s = 1; s <= 3; s++) planFor(s).tier], everyElement(Tier.easy));
    for (var s = 10; s <= 400; s += 10) {
      expect(planFor(s).tier, Tier.hard, reason: 'stage $s');
    }
    expect(planFor(1).colors, 3);
    expect(planFor(150).colors, maxKinds);
    for (var s = 1; s <= 400; s++) {
      expect(planFor(s).colors, inInclusiveRange(3, maxKinds));
    }
    // 표가 끝난 뒤로는 뒤쪽 100판의 계획과 씨앗을 되풀이한다
    expect(planFor(tableStages + 1), planFor(tableStages - 99));
    expect(seedFor(tableStages + 1), seedFor(tableStages - 99));
    expect(stageSeeds.length, tableStages);
  });
}
