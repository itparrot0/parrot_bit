// 물뿌리개 웨이브 (2026-11-29): 윗줄부터 물을 주고, 물이 닿은 칸이 피고, 그 꽃 때문에 발아한 이웃은 그 뒤에 돋는다
import 'package:bloom_wave/domain/engine.dart';
import 'package:bloom_wave/game/game_fx.dart';
import 'package:bloom_wave/game/game_layout.dart';
import 'package:flutter_test/flutter_test.dart';

/// 4×4, 모두 색 0
Level _level() => Level(
  id: 't',
  width: 4,
  height: 4,
  palette: const ['#E5484D'],
  cells: List.filled(16, 0),
  starts: const [0],
  lanes: [
    [Drop(0, 1)],
  ],
);

void main() {
  test('윗줄 칸이 아랫줄 칸보다 먼저 피고, 물뿌리개가 생겼다가 물을 다 쓰면 사라진다', () {
    final l = _level();
    final fx = GameFx(l, GameLayout(l));
    // 슬롯 0 이 1행(4,5)과 3행(13) 칸을 피운다. 14 는 13 옆이라 발아
    final ev = TickEvent(0)
      ..blooms.add(const SlotBloom(0, 0, [13, 5, 4]))
      ..sprouted.add(14)
      ..emptied.add(0);
    fx.onTick(ev, 450);
    expect(fx.cans.keys, [0]);

    double bloomedAt(int i) {
      final f = GameFx(l, GameLayout(l))..onTick(ev, 450);
      for (var t = 0.0; t < 1000; t += 5) {
        f.update(5);
        if (f.vis[i] == bloom) return t;
      }
      return double.infinity;
    }

    final t4 = bloomedAt(4), t5 = bloomedAt(5), t13 = bloomedAt(13);
    expect(t4, lessThan(t5)); // 같은 줄은 왼쪽부터
    expect(t5, lessThan(t13)); // 윗줄이 먼저
    expect(t13, lessThan(450)); // 다음 틱 전에 끝난다

    // 발아는 그 칸을 발아시킨 꽃(13)이 핀 뒤
    final f = GameFx(l, GameLayout(l))..onTick(ev, 450);
    var sproutAt = double.infinity;
    for (var t = 0.0; t < 1000; t += 5) {
      f.update(5);
      if (f.vis[14] == sprout && sproutAt.isInfinite) sproutAt = t;
    }
    expect(sproutAt, greaterThan(t13));

    // 물을 다 쓴 슬롯의 물뿌리개는 사라진다
    for (var t = 0; t < 200; t++) {
      fx.update(10);
    }
    expect(fx.cans, isEmpty);
  });

  test('물뿌리개는 한 칸씩 옮겨 가며 칸마다 멈춰 붓는다', () {
    final l = _level();
    final fx = GameFx(l, GameLayout(l));
    fx.onTick(TickEvent(0)..blooms.add(const SlotBloom(0, 0, [6, 5, 4])), 675);
    final can = fx.cans[0]!;
    // 물줄기가 시작되는 시각마다 꼭지가 그 칸 바로 위에 있고, 잠깐 그 자리에 머문다
    final pours = [for (final s in fx.streams) (s.start, s.to)];
    expect(pours.length, 3);
    final xs = <double>[];
    for (final (t, to) in pours) {
      final p = can.spoutAt(t);
      expect((can.spoutAt(t + 20) - p).distance, lessThan(0.01));
      xs.add(p.dx);
      expect(p.dy, lessThan(to.dy));
    }
    expect(xs[0], lessThan(xs[1])); // 4 → 5 → 6, 왼쪽부터
    expect(xs[1], lessThan(xs[2]));
  });

  test('늦게 도착한 발아가 이미 핀 칸을 되돌리지 않는다', () {
    final l = _level();
    final fx = GameFx(l, GameLayout(l));
    fx.onTick(TickEvent(0)..sprouted.add(5), 450); // 140ms 뒤 발아 예정
    fx.onTick(
      TickEvent(1)..blooms.add(const SlotBloom(0, 0, [5])),
      450,
    ); // 그보다 먼저 핀다
    for (var t = 0; t < 100; t++) {
      fx.update(10);
    }
    expect(fx.vis[5], bloom);
  });
}
