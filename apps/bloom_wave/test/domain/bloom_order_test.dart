import 'package:bloom_wave/domain/engine.dart';
import 'package:flutter_test/flutter_test.dart';

/// 3×3, 모두 색 0. 가운데(4)가 시작 칸.
/// 양 1 물방울로 가운데를 피우면 8칸이 남동부터 시계 방향(8,7,6,3,0,1,2,5)으로 발아한다
Level _level(List<int> drops) => Level(
  id: 't',
  width: 3,
  height: 3,
  palette: const ['#000000'],
  cells: List.filled(9, 0),
  starts: const [4],
  lanes: [
    [for (final a in drops) Drop(0, a)],
  ],
);

void main() {
  tearDown(() => bloomOrder = BloomOrder.sprouted);

  List<int> secondBloom(BloomOrder order) {
    bloomOrder = order;
    final l = _level([1, 1, 1]);
    final s = createState(l);
    deploy(l, s);
    tick(l, s); // 가운데 개화, 둘레 8칸 발아
    deploy(l, s);
    final first = tick(l, s).blooms.single.cells; // 남은 8칸 중 하나
    deploy(l, s);
    return [...first, ...tick(l, s).blooms.single.cells];
  }

  test('지금 규칙: 먼저 발아한 칸부터 (남동 8 → 남 7)', () {
    expect(secondBloom(BloomOrder.sprouted), [8, 7]);
  });

  test('새 규칙: 주변에 핀 꽃이 많은 칸부터, 같으면 먼저 발아한 칸', () {
    // 8 다음: 7·5 는 핀 꽃 2개(4, 8), 나머지는 1개 → 둘 중 먼저 발아한 7
    expect(secondBloom(BloomOrder.surrounded), [8, 7]);
    // 4·8·7 이 핀 뒤: 5 는 핀 이웃 3개(4,7,8), 6·3 은 2개, 0·1·2 는 1개 → 지금 규칙이면 6 이지만 새 규칙은 5
    bloomOrder = BloomOrder.surrounded;
    final l = _level([1, 1, 1, 1]);
    final s = createState(l);
    for (var k = 0; k < 4; k++) {
      deploy(l, s);
      final c = tick(l, s).blooms.single.cells.single;
      if (k == 3) expect(c, 5);
    }
  });

  test('윗줄부터: 맨 윗줄 왼쪽부터 한 줄씩 아래로 (0,1,2 → 3,5 → 6,7,8)', () {
    bloomOrder = BloomOrder.topDown;
    final l = _level([1, 3, 2, 3]);
    final s = createState(l);
    final got = <List<int>>[];
    for (var k = 0; k < 4; k++) {
      deploy(l, s);
      got.add(tick(l, s).blooms.single.cells);
    }
    expect(got, [
      [4],
      [0, 1, 2],
      [3, 5],
      [6, 7, 8],
    ]);
  });

  test('양이 링 전체를 덮으면 두 규칙 결과가 같다', () {
    for (final o in BloomOrder.values) {
      bloomOrder = o;
      final l = _level([1, 8]);
      final s = createState(l);
      deploy(l, s);
      tick(l, s);
      deploy(l, s);
      expect(tick(l, s).blooms.single.cells.toSet(), {0, 1, 2, 3, 5, 6, 7, 8});
    }
  });
}
