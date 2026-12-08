// 씨앗 뿌리기 → [플레이] → 흙 덮기 (2026-12-08 기획 변경)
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
    expect(fx.awaitingPlay, isFalse);
    for (var i = 0; i < level.cells.length; i++) {
      expect(fx.seedFall(i), 0);
      expect(fx.cover(i), 0);
    }
  });

  test('씨앗을 다 뿌린 뒤 [플레이] 전까지는 흙이 덮이지 않는다', () {
    final fx = make()..startSow();
    adv(fx, 5000);
    expect(fx.awaitingPlay, isTrue);
    for (var i = 0; i < level.cells.length; i++) {
      expect(fx.seedFall(i), 1);
      expect(fx.cover(i), 0);
    }
    // 시작 발아 칸도 아직 싹이 돋지 않는다
    final s0 = level.starts.first;
    expect(fx.animStart[s0], greaterThan(fx.now));
  });

  test('[플레이]를 누르면 위 줄부터 흙이 덮이고, 다 덮이면 빈 칸까지 전부 흙', () {
    final fx = make()..startSow();
    adv(fx, 1000);
    fx.startCover();
    expect(fx.awaitingPlay, isFalse);
    final s0 = level.starts.first;
    expect(fx.animStart[s0], fx.now + GameFx.coverTotalMs);
    adv(fx, 300);
    expect(fx.cover(0), greaterThan(fx.cover(level.cells.length - 1)));
    adv(fx, GameFx.coverTotalMs);
    expect(fx.covering, isFalse);
    for (var i = 0; i < level.cells.length; i++) {
      expect(
        fx.cover(i),
        1,
        reason: 'cell $i (${level.cells[i] == empty ? '빈 칸' : '그림 칸'})',
      );
    }
  });

  test('덮이는 중에 물방울을 넣으면 바로 다 덮는다', () {
    final fx = make()..startSow();
    fx.startCover();
    adv(fx, 100);
    fx.finishCover();
    expect(fx.covering, isFalse);
    expect(fx.animStart[level.starts.first], fx.now);
    for (var i = 0; i < level.cells.length; i++) {
      expect(fx.cover(i), 1);
    }
  });

  test('재시작하면 빈 흙부터 다시 뿌리고 [플레이]를 기다린다', () {
    final fx = make()..startSow();
    fx.startCover();
    adv(fx, 2000);
    fx.syncBoard(GameController(level, manual: true).state);
    expect(fx.sowStart, isNull);
    expect(fx.coverStart, isNull);
  });
}
