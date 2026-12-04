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

  test('한 틱에 한 줄씩: 양이 남아도 한 줄만 왼쪽부터, 아래로 내려간 뒤 맨 위로', () {
    bloomOrder = BloomOrder.rowByRow;
    final l = _level([1, 8]);
    final s = createState(l);
    deploy(l, s);
    tick(l, s); // 가운데(4, 1줄) 개화 → 둘레 8칸 발아
    deploy(l, s);
    expect(tick(l, s).blooms.single.cells, [6, 7, 8]); // 내려가던 방향: 아랫줄 먼저
    expect(tick(l, s).blooms.single.cells, [0, 1, 2]); // 바닥까지 왔으니 맨 위로
    expect(tick(l, s).blooms.single.cells, [3, 5]);
    expect(s.status, Status.cleared);
  });

  test('한 틱에 한 줄씩: 내려가는 동안 위에 새로 발아한 칸은 아래까지 다 내려간 뒤에 핀다', () {
    bloomOrder = BloomOrder.rowByRow;
    // 1열 5줄, 가운데(2)에서 시작
    final l = Level(
      id: 't',
      width: 1,
      height: 5,
      palette: const ['#000000'],
      cells: List.filled(5, 0),
      starts: const [2],
      lanes: [
        [Drop(0, 5)],
      ],
    );
    final s = createState(l);
    deploy(l, s);
    final got = [
      for (var k = 0; k < 5; k++) tick(l, s).blooms.single.cells.single,
    ];
    expect(got, [
      2,
      3,
      4,
      1,
      0,
    ]); // 2 가 피며 1·3 발아 → 아래(3, 4) 먼저, 그다음 맨 위로 돌아가 1, 0
    expect(s.status, Status.cleared);
  });

  test('한 틱에 한 줄씩: 양이 모자라 줄이 남으면 다음 물방울이 그 줄부터 잇는다', () {
    bloomOrder = BloomOrder.rowByRow;
    final l = _level([1, 2, 8]);
    final s = createState(l);
    deploy(l, s);
    tick(l, s); // 4 개화 → 둘레 발아
    deploy(l, s);
    expect(tick(l, s).blooms.single.cells, [6, 7]); // 양 2: 줄이 남는다
    deploy(l, s);
    expect(tick(l, s).blooms.single.cells, [8]); // 같은 줄을 잇는다
    expect(tick(l, s).blooms.single.cells, [0, 1, 2]);
    expect(tick(l, s).blooms.single.cells, [3, 5]);
  });

  test('한 틱에 한 칸씩: 슬롯마다 한 칸, 읽는 순서로 이어 가고 끝까지 가면 맨 앞으로', () {
    bloomOrder = BloomOrder.cellByCell;
    final l = _level([1, 8]);
    final s = createState(l);
    deploy(l, s);
    expect(tick(l, s).blooms.single.cells, [4]); // 가운데 개화 → 둘레 8칸 발아
    deploy(l, s);
    final got = [for (var k = 0; k < 8; k++) ...tick(l, s).blooms.single.cells];
    expect(got, [5, 6, 7, 8, 0, 1, 2, 3]); // 4 다음 칸부터, 끝(8) 뒤엔 맨 앞(0)으로
    expect(s.status, Status.cleared);
  });

  test('한 칸씩 규칙: 활성 슬롯마다 같은 틱에 한 칸씩, 계산은 슬롯 순서대로 (같은 칸을 겹쳐 피우지 않는다)', () {
    bloomOrder = BloomOrder.cellByCell;
    final l = Level(
      id: 't',
      width: 3,
      height: 3,
      palette: const ['#000000'],
      cells: List.filled(9, 0),
      starts: const [4],
      lanes: [
        [Drop(0, 1), Drop(0, 4)],
        [Drop(0, 4)],
      ],
    );
    final s = createState(l);
    deploy(l, s); // 슬롯 0
    tick(l, s); // 4 개화 → 둘레 발아
    deploy(l, s); // 슬롯 0
    deploy(l, s, 1); // 슬롯 1
    List<List<String>> run(int n) => [
      for (var k = 0; k < n; k++)
        [for (final b in tick(l, s).blooms) '${b.slot}:${b.cells}'],
    ];
    // 두 슬롯이 같은 틱에 한 칸씩, 슬롯 1 은 슬롯 0 이 피운 칸 다음부터
    expect(run(4), [
      ['0:[5]', '1:[6]'],
      ['0:[7]', '1:[8]'],
      ['0:[0]', '1:[1]'],
      ['0:[2]', '1:[3]'],
    ]);
    expect(s.status, Status.cleared);
  });

  test('가장 가까운 새싹부터: 같은 색 슬롯 둘은 같은 틱에 앞 슬롯이 피운 칸에 이어 붙인다', () {
    bloomOrder = BloomOrder.nearest;
    final l = Level(
      id: 't',
      width: 3,
      height: 3,
      palette: const ['#000000'],
      cells: List.filled(9, 0),
      starts: const [4],
      lanes: [
        [Drop(0, 1), Drop(0, 4)],
        [Drop(0, 4)],
      ],
    );
    final s = createState(l);
    deploy(l, s);
    tick(l, s); // 4
    deploy(l, s);
    deploy(l, s, 1);
    List<String> one() => [
      for (final b in tick(l, s).blooms) '${b.slot}:${b.cells}',
    ];
    expect(one(), ['0:[5]', '1:[8]']); // 4 → 5(오른쪽) → 8(5 의 아래)
    expect(one(), ['0:[7]', '1:[6]']);
    expect(one(), ['0:[3]', '1:[0]']);
    expect(one(), ['0:[1]', '1:[2]']);
    expect(s.status, Status.cleared);
  });

  test('가장 가까운 새싹부터: 한 틱에 한 칸, 상하좌우 먼저, 같으면 오른쪽부터 시계 방향', () {
    bloomOrder = BloomOrder.nearest;
    final l = _level([9]);
    final s = createState(l);
    deploy(l, s);
    final got = [for (var k = 0; k < 9; k++) ...tick(l, s).blooms.single.cells];
    // 가운데 → 오른쪽 → (위·아래 중 시계 방향 먼저인) 아래 → 왼쪽으로 이어 돌며 둥글게 감긴다
    expect(got, [4, 5, 8, 7, 6, 3, 0, 1, 2]);
    expect(s.status, Status.cleared);
  });

  test('무게중심 + 이어 피우기: 한 틱에 한 칸, 안쪽부터 둥글게 번진다', () {
    bloomOrder = BloomOrder.blend;
    final l = Level(
      id: 't',
      width: 7,
      height: 7,
      palette: const ['#000000'],
      cells: List.filled(49, 0),
      starts: const [24],
      lanes: [
        [Drop(0, 49)],
      ],
    );
    final s = createState(l);
    deploy(l, s);
    final got = <int>[];
    while (s.status == Status.playing) {
      got.addAll(tick(l, s).blooms.single.cells);
    }
    expect(got.length, 49);
    // 처음 9칸은 가운데 3×3, 처음 25칸은 가운데에서 거리 √10 이내 (가장 둥근 25칸은 √8) — 한쪽으로 길게 뻗지 않는다
    // (nearest 는 처음 9칸 안에 가장자리까지 한 줄로 뻗는다)
    int d2(int i) => (i % 7 - 3) * (i % 7 - 3) + (i ~/ 7 - 3) * (i ~/ 7 - 3);
    expect(got.take(9).every((i) => d2(i) <= 2), isTrue, reason: '$got');
    expect(got.take(25).every((i) => d2(i) <= 10), isTrue, reason: '$got');
  });

  test('무게중심 + 이어 피우기: 같은 색 슬롯 둘도 같은 틱에 한 칸씩, 같은 칸을 겹쳐 피우지 않는다', () {
    bloomOrder = BloomOrder.blend;
    final l = _level([1, 4, 4]);
    final s = createState(l);
    deploy(l, s);
    tick(l, s); // 4
    deploy(l, s);
    deploy(l, s);
    final seen = <int>{4};
    while (s.status == Status.playing) {
      final ev = tick(l, s);
      expect(ev.blooms.length, 2);
      for (final b in ev.blooms) {
        expect(b.cells.length, 1);
        expect(seen.add(b.cells.single), isTrue);
      }
    }
    expect(s.status, Status.cleared);
  });

  test('양이 링 전체를 덮으면 링을 한꺼번에 피우는 규칙들은 결과가 같다', () {
    // 한 칸씩 피우는 규칙들은 제외 (링을 한꺼번에 피우는 규칙만)
    for (final o in [
      BloomOrder.sprouted,
      BloomOrder.surrounded,
      BloomOrder.topDown,
    ]) {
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
