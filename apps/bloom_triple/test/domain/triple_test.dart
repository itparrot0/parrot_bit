import 'package:bloom_triple/domain/triple.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('1~60 스테이지: 3의 배수 타일, 바구니 7칸 안에서 풀린다', () {
    for (var s = 1; s <= 60; s++) {
      final l = generateTriple(s);
      expect(l.tiles.length % 3, 0, reason: 'stage $s');
      expect(l.tiles.length, greaterThanOrEqualTo(6), reason: 'stage $s');
      final kinds = [for (final t in l.tiles) t.kind];
      expect(
        solveTriple(l.blockers, kinds, budget: 200000),
        isTrue,
        reason: 'stage $s',
      );
      // 꽃마다 3의 배수
      final count = <int, int>{};
      for (final k in kinds) {
        count[k] = (count[k] ?? 0) + 1;
      }
      expect(count.values.every((c) => c % 3 == 0), isTrue, reason: 'stage $s');
    }
  });

  test('같은 스테이지는 언제나 같은 판', () {
    for (final s in [1, 7, 23]) {
      final a = generateTriple(s), b = generateTriple(s);
      expect(
        [for (final t in a.tiles) '${t.x},${t.y},${t.layer},${t.kind}'],
        [for (final t in b.tiles) '${t.x},${t.y},${t.layer},${t.kind}'],
      );
    }
  });

  test('집기: 덮인 타일은 못 집고, 같은 꽃 3개면 사라진다', () {
    final l = generateTriple(5);
    final g = TripleGame(l);
    final covered = [
      for (var i = 0; i < g.total; i++)
        if (!g.isFree(i)) i,
    ];
    expect(covered, isNotEmpty);
    expect(g.pick(covered.first), isNull);

    // 풀이기와 같은 순서가 아니어도: 집을 수 있는 같은 꽃 3개를 찾아 집으면 사라진다
    final free = [
      for (var i = 0; i < g.total; i++)
        if (g.isFree(i)) i,
    ];
    final byKind = <int, List<int>>{};
    for (final i in free) {
      (byKind[g.kinds[i]] ??= []).add(i);
    }
    final three = byKind.values.firstWhere((v) => v.length >= 3, orElse: () => []);
    if (three.isNotEmpty) {
      expect(g.pick(three[0])!.matched, isEmpty);
      expect(g.pick(three[1])!.matched, isEmpty);
      expect(g.pick(three[2])!.matched, hasLength(3));
      expect(g.tray, isEmpty);
      expect(g.bouquets, 1);
    }
  });

  test('되돌리기·꺼내기', () {
    final g = TripleGame(generateTriple(3));
    final i = [for (var k = 0; k < g.total; k++) if (g.isFree(k)) k].first;
    g.pick(i);
    expect(g.tray, [i]);
    g.undo();
    expect(g.tray, isEmpty);
    expect(g.st[i], TileState.board);
    g.pick(i);
    g.takeOut();
    expect(g.held, [i]);
    expect(g.tray, isEmpty);
    expect(g.isFree(i), isTrue);
    g.pick(i);
    expect(g.held, isEmpty);
    expect(g.tray, [i]);
  });

  test('바구니 7칸이 차면 더 집을 수 없다', () {
    final g = TripleGame(generateTriple(12));
    var guard = 0;
    while (!g.stuck && !g.won && guard++ < 500) {
      // 일부러 서로 다른 꽃만 집는다
      final free = [for (var k = 0; k < g.total; k++) if (g.isFree(k)) k];
      final inTray = {for (final j in g.tray) g.kinds[j]};
      final pick = free.firstWhere(
        (k) => !inTray.contains(g.kinds[k]),
        orElse: () => free.first,
      );
      g.pick(pick);
    }
    if (g.stuck) {
      final free = [for (var k = 0; k < g.total; k++) if (g.isFree(k)) k];
      expect(g.pick(free.first), isNull);
    }
  });
}
