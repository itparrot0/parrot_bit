// 씨앗 뿌리기 → 흙 덮기 연출 (2026-12-08 기획 변경): 시작 전엔 빈 흙, 다 덮이면 모든 칸(빈 칸 포함)이 흙
import 'package:bloom_wave/domain/engine.dart';
import 'package:bloom_wave/game/game_controller.dart';
import 'package:bloom_wave/game/game_fx.dart';
import 'package:bloom_wave/game/game_layout.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  final level = pack[19];
  GameFx make() {
    final c = GameController(level, manual: true);
    return GameFx(level, GameLayout(level))..syncBoard(c.state);
  }

  void adv(GameFx fx, double ms) {
    for (var t = 0.0; t < ms; t += 16) {
      fx.update(16);
    }
  }

  test('뿌리기 전에는 씨앗도 흙도 없다', () {
    final fx = make();
    expect(fx.sowStart, isNull);
    for (var i = 0; i < level.cells.length; i++) {
      expect(fx.seedFall(i), 0);
      expect(fx.cover(i), 0);
    }
  });

  test('씨앗이 먼저 떨어지고 흙이 위에서부터 덮인 뒤 빈 칸까지 전부 덮인다', () {
    final fx = make()..startSow();
    adv(fx, GameFx.sowSpreadMs + GameFx.seedFallMs + 20);
    for (var i = 0; i < level.cells.length; i++) {
      expect(fx.seedFall(i), 1);
      expect(fx.cover(i), 0);
    }
    adv(fx, GameFx.coverAtMs - GameFx.sowSpreadMs - GameFx.seedFallMs + 200);
    expect(fx.cover(0), greaterThan(fx.cover(level.cells.length - 1)));
    adv(fx, GameFx.sowTotalMs);
    expect(fx.sowing, isFalse);
    for (var i = 0; i < level.cells.length; i++) {
      expect(
        fx.cover(i),
        1,
        reason: 'cell $i (${level.cells[i] == empty ? '빈 칸' : '그림 칸'})',
      );
    }
  });

  test('시작 발아 칸은 흙이 다 덮인 뒤 싹이 돋는다, 물방울을 넣으면 연출을 바로 끝낸다', () {
    final fx = make()..startSow();
    final s0 = level.starts.first;
    expect(fx.vis[s0], sprout);
    expect(fx.animStart[s0], fx.now + GameFx.sowTotalMs);
    adv(fx, 300);
    fx.finishSow();
    expect(fx.sowing, isFalse);
    expect(fx.animStart[s0], fx.now);
    for (var i = 0; i < level.cells.length; i++) {
      expect(fx.cover(i), 1);
    }
  });

  test('재시작하면 빈 흙부터 다시 뿌린다', () {
    final fx = make()..startSow();
    adv(fx, GameFx.sowTotalMs + 100);
    fx.syncBoard(GameController(level, manual: true).state);
    expect(fx.sowStart, isNull);
  });
}
