// 화분 테마 (기본): 유리 화분 + 테라코타 받침, 꽃 8종.
// 게임 오버: 위쪽 꽃부터 차례로 갈색으로 시들며 고개를 떨구고, 화분 밖으로 떨어진다.
import 'dart:math' as math;

import 'package:feature_puzzle_meta/feature_puzzle_meta.dart';
import 'package:flutter/material.dart';

import '../domain/sort.dart';
import 'sort_theme.dart';

class GardenTheme extends SortTheme {
  const GardenTheme();

  static const _def = SkinDef(
    id: 'garden',
    ko: '화분',
    en: 'Flower Pots',
    color: 0xC8693C,
  );

  @override
  SkinDef get def => _def;

  @override
  int get endingMs => 2200;

  @override
  void paintBackground(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawRect(
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF7F3EA), Color(0xFFEDE5D4)],
        ).createShader(r),
    );
    // 옅은 잎사귀 무늬
    final leaf = Paint()..color = const Color(0x1446A758);
    final rng = math.Random(3);
    for (var i = 0; i < 14; i++) {
      final c = Offset(rng.nextDouble() * size.width, rng.nextDouble() * size.height);
      final w = size.shortestSide * (.06 + rng.nextDouble() * .05);
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(rng.nextDouble() * math.pi);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: w, height: w * .45), leaf);
      canvas.restore();
    }
  }

  @override
  void paintPot(
    Canvas canvas,
    PotBox box, {
    required bool selected,
    required bool done,
    double end = 0,
    double doneT = 1,
  }) {
    final c = box.base, pw = box.pw, sh = box.sh;
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(c.dx - pw / 2, c.dy - potCap * sh - 14, pw, potCap * sh + 14),
      Radius.circular(pw * .28),
    );
    canvas.drawRRect(body, Paint()..color = const Color(0x40FFFFFF));
    canvas.drawRRect(
      body,
      Paint()
        ..color = selected ? const Color(0xFFFFB800) : const Color(0x55A67650)
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected ? 8 : 4,
    );
    final base = Path()
      ..moveTo(c.dx - pw * .62, c.dy)
      ..lineTo(c.dx + pw * .62, c.dy)
      ..lineTo(c.dx + pw * .46, c.dy + pw * .42)
      ..lineTo(c.dx - pw * .46, c.dy + pw * .42)
      ..close();
    canvas.drawPath(base, Paint()..color = const Color(0xFFC8693C));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(c.dx - pw * .66, c.dy - 4, pw * 1.32, pw * .14),
        const Radius.circular(8),
      ),
      Paint()..color = const Color(0xFFA9532D),
    );
    if (done) {
      final leaf = Paint()..color = const Color(0xFF3F9A46);
      for (final d in const [-1.0, 1.0]) {
        canvas.save();
        canvas.translate(c.dx + d * pw * .42, c.dy - potCap * sh - 10);
        canvas.rotate(d * .6);
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: pw * .52, height: pw * .24),
          leaf,
        );
        canvas.restore();
      }
    }
  }

  @override
  void paintItem(Canvas canvas, int kind, Offset c, double r, {double fade = 0, int seed = 0}) {
    drawFaded(
      canvas,
      Rect.fromCircle(center: c, radius: r * 1.3),
      fade,
      const Color(0xFFB08A55),
      () => paintFlower(canvas, kind, c, r),
    );
  }

  @override
  EndPose endPose(
    double t, {
    required int pot,
    required int k,
    required int pots,
    required PotBox box,
    required Size board,
  }) {
    // 위쪽 꽃부터, 화분마다 조금씩 늦게
    final d = pot * .035 + (potCap - 1 - k) * .05;
    final side = (pot + k).isEven ? 1.0 : -1.0;
    final wilt = Curves.easeInOut.transform(seg(t, d, d + .35));
    final fall = seg(t, d + .38, d + .78);
    final drop = fall * fall * (board.height - box.base.dy + box.sh * 3);
    return EndPose(
      offset: Offset(side * fall * box.pw * .5, wilt * box.sh * .12 + drop),
      rot: side * (wilt * .7 + fall * 1.6),
      sx: 1 - wilt * .08,
      sy: 1 - wilt * .18,
      alpha: 1 - seg(t, d + .62, d + .78),
      fade: wilt,
    );
  }

  @override
  void paintEndingOverlay(Canvas canvas, Size board, double t) {
    // 떨어지는 꽃잎
    final rng = math.Random(11);
    final petal = Paint();
    for (var i = 0; i < 18; i++) {
      final start = rng.nextDouble() * .5;
      final p = seg(t, start, start + .5);
      if (p <= 0 || p >= 1) continue;
      final x = rng.nextDouble() * board.width + math.sin(p * 6 + i) * 30;
      final y = p * board.height;
      petal.color = Color.lerp(
        const Color(0xFFE5A0A8),
        const Color(0xFFB08A55),
        p,
      )!.withValues(alpha: 1 - p);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p * 8 + i);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 22, height: 12), petal);
      canvas.restore();
    }
  }
}
