// 사탕 가게 테마: 뚜껑 달린 유리병, 사탕 8종 (색과 모양이 모두 다르다).
// 게임 오버: 사탕이 납작하게 녹아 병 바닥으로 흘러내리고, 병 밑으로 시럽이 뚝뚝 떨어진다.
import 'dart:math' as math;

import 'package:feature_puzzle_meta/feature_puzzle_meta.dart';
import 'package:flutter/material.dart';

import '../domain/sort.dart';
import 'sort_theme.dart';

class CandyTheme extends SortTheme {
  const CandyTheme();

  static const _def = SkinDef(
    id: 'candy',
    ko: '사탕 가게',
    en: 'Candy Shop',
    color: 0xE85D9A,
  );

  @override
  SkinDef get def => _def;

  @override
  Color get text => const Color(0xFF6B2347);
  @override
  Color get softText => const Color(0xFF9C5878);

  @override
  int get endingMs => 2000;

  static const _colors = [
    Color(0xFFE5383B), // 0 빨강 막대사탕
    Color(0xFFFF8C1A), // 1 주황 포장 사탕
    Color(0xFFFFC928), // 2 노랑 별
    Color(0xFF3DBE5A), // 3 초록 젤리
    Color(0xFF3A7BEA), // 4 파랑 캐러멜
    Color(0xFF9B4DDB), // 5 보라 하트
    Color(0xFFFF7EB6), // 6 분홍 도넛
    Color(0xFF2EC4B6), // 7 민트 줄무늬
  ];

  static Color _dark(Color c) => Color.lerp(c, Colors.black, .35)!;

  @override
  void paintBackground(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFFDE8F0));
    final stripe = Paint()
      ..color = const Color(0xFFF9D5E4)
      ..strokeWidth = size.shortestSide * .05;
    final step = size.shortestSide * .14;
    for (var x = -size.height; x < size.width; x += step) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), stripe);
    }
    final dot = Paint()..color = const Color(0x22FFFFFF);
    final rng = math.Random(5);
    for (var i = 0; i < 30; i++) {
      canvas.drawCircle(
        Offset(rng.nextDouble() * size.width, rng.nextDouble() * size.height),
        size.shortestSide * (.01 + rng.nextDouble() * .015),
        dot,
      );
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
    final top = c.dy - potCap * sh - 14;
    // 녹아 흐른 시럽 웅덩이와 방울 (게임 오버)
    if (end > 0) {
      final syrup = Paint()..color = const Color(0xCCE87AA6);
      final pool = seg(end, .3, 1);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(c.dx, c.dy + pw * .3),
          width: pw * (.6 + pool * .9),
          height: pw * (.12 + pool * .16),
        ),
        syrup,
      );
      for (var i = 0; i < 3; i++) {
        final p = seg(end, .25 + i * .2, .65 + i * .2);
        if (p <= 0) continue;
        final x = c.dx + (i - 1) * pw * .28;
        final y = c.dy + pw * .05 + p * sh * 2.2;
        canvas.drawLine(
          Offset(x, c.dy + pw * .05),
          Offset(x, y),
          Paint()
            ..color = syrup.color
            ..strokeWidth = pw * .07
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawCircle(Offset(x, y + pw * .03), pw * .06, syrup);
      }
    }
    final body = RRect.fromRectAndCorners(
      Rect.fromLTWH(c.dx - pw / 2, top, pw, c.dy + pw * .12 - top),
      topLeft: Radius.circular(pw * .22),
      topRight: Radius.circular(pw * .22),
      bottomLeft: Radius.circular(pw * .32),
      bottomRight: Radius.circular(pw * .32),
    );
    canvas.drawRRect(body, Paint()..color = const Color(0x66FFFFFF));
    canvas.drawRRect(
      body,
      Paint()
        ..color = selected ? const Color(0xFFFFB800) : const Color(0x88C76B96)
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected ? 8 : 4,
    );
    // 유리 반짝임
    canvas.drawLine(
      Offset(c.dx - pw * .32, top + sh * .5),
      Offset(c.dx - pw * .32, c.dy - sh * .6),
      Paint()
        ..color = const Color(0x88FFFFFF)
        ..strokeWidth = pw * .06
        ..strokeCap = StrokeCap.round,
    );
    // 뚜껑
    final lid = RRect.fromRectAndRadius(
      Rect.fromLTWH(c.dx - pw * .58, top - pw * .2, pw * 1.16, pw * .24),
      Radius.circular(pw * .1),
    );
    canvas.drawRRect(lid, Paint()..color = const Color(0xFFE85D9A));
    canvas.save();
    canvas.clipRRect(lid);
    final st = Paint()
      ..color = const Color(0x55FFFFFF)
      ..strokeWidth = pw * .07;
    for (var x = -pw; x < pw * 1.4; x += pw * .2) {
      canvas.drawLine(
        Offset(c.dx - pw * .58 + x, top),
        Offset(c.dx - pw * .58 + x + pw * .24, top - pw * .24),
        st,
      );
    }
    canvas.restore();
    if (done) {
      // 완성: 뚜껑 위 리본
      final bow = Paint()..color = const Color(0xFFFFC928);
      final k = Offset(c.dx, top - pw * .22);
      canvas.drawPath(
        Path()
          ..moveTo(k.dx, k.dy)
          ..lineTo(k.dx - pw * .3, k.dy - pw * .16)
          ..lineTo(k.dx - pw * .3, k.dy + pw * .12)
          ..close()
          ..moveTo(k.dx, k.dy)
          ..lineTo(k.dx + pw * .3, k.dy - pw * .16)
          ..lineTo(k.dx + pw * .3, k.dy + pw * .12)
          ..close(),
        bow,
      );
      canvas.drawCircle(k, pw * .07, Paint()..color = const Color(0xFFE0A800));
    }
  }

  @override
  void paintItem(Canvas canvas, int kind, Offset c, double r, {double fade = 0, int seed = 0}) {
    drawFaded(
      canvas,
      Rect.fromCircle(center: c, radius: r * 1.6),
      fade * .55,
      const Color(0xFFF2C3D6),
      () => _candy(canvas, kind % 8, c, r),
    );
  }

  void _candy(Canvas canvas, int kind, Offset c, double r) {
    final col = _colors[kind];
    final fill = Paint()..color = col;
    final edge = Paint()
      ..color = _dark(col)
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .09
      ..strokeJoin = StrokeJoin.round;
    final white = Paint()..color = Colors.white.withValues(alpha: .85);
    void both(Path p) {
      canvas.drawPath(p, fill);
      canvas.drawPath(p, edge);
    }

    switch (kind) {
      case 0: // 막대사탕: 소용돌이
        canvas.drawLine(
          c + Offset(0, r * .5),
          c + Offset(0, r * 1.05),
          Paint()
            ..color = const Color(0xFFF5F0E6)
            ..strokeWidth = r * .16
            ..strokeCap = StrokeCap.round,
        );
        both(Path()..addOval(Rect.fromCircle(center: c - Offset(0, r * .12), radius: r * .72)));
        final sw = Paint()
          ..color = Colors.white.withValues(alpha: .9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * .12
          ..strokeCap = StrokeCap.round;
        final cc = c - Offset(0, r * .12);
        canvas.drawArc(Rect.fromCircle(center: cc, radius: r * .45), 0, math.pi * 1.4, false, sw);
        canvas.drawArc(Rect.fromCircle(center: cc, radius: r * .2), math.pi, math.pi * 1.3, false, sw);
      case 1: // 포장 사탕
        final wrap = Path()
          ..moveTo(c.dx - r * .5, c.dy)
          ..lineTo(c.dx - r * 1.02, c.dy - r * .4)
          ..lineTo(c.dx - r * 1.02, c.dy + r * .4)
          ..close()
          ..moveTo(c.dx + r * .5, c.dy)
          ..lineTo(c.dx + r * 1.02, c.dy - r * .4)
          ..lineTo(c.dx + r * 1.02, c.dy + r * .4)
          ..close();
        both(wrap);
        both(Path()..addOval(Rect.fromCenter(center: c, width: r * 1.3, height: r * .9)));
        canvas.drawOval(
          Rect.fromCenter(center: c + Offset(-r * .2, -r * .18), width: r * .4, height: r * .18),
          white,
        );
      case 2: // 별
        both(starPath(c, r * .95, inner: .5));
        canvas.drawCircle(c + Offset(-r * .2, -r * .15), r * .12, white);
      case 3: // 젤리 (둥근 지붕)
        final p = Path()
          ..moveTo(c.dx - r * .8, c.dy + r * .55)
          ..lineTo(c.dx - r * .8, c.dy)
          ..arcToPoint(Offset(c.dx + r * .8, c.dy), radius: Radius.circular(r * .8))
          ..lineTo(c.dx + r * .8, c.dy + r * .55)
          ..close();
        both(p);
        for (final o in const [Offset(-.35, -.2), Offset(.2, -.45), Offset(.4, .1), Offset(-.1, .25)]) {
          canvas.drawCircle(c + o * r, r * .07, white);
        }
      case 4: // 캐러멜 (네모)
        both(Path()
          ..addRRect(RRect.fromRectAndRadius(
            Rect.fromCenter(center: c, width: r * 1.45, height: r * 1.3),
            Radius.circular(r * .3),
          )));
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(c.dx - r * .5, c.dy - r * .45, r * .5, r * .22),
            Radius.circular(r * .1),
          ),
          white,
        );
      case 5: // 하트
        final p = Path()
          ..moveTo(c.dx, c.dy + r * .8)
          ..cubicTo(c.dx - r * 1.3, c.dy, c.dx - r * .7, c.dy - r * 1.05, c.dx, c.dy - r * .4)
          ..cubicTo(c.dx + r * .7, c.dy - r * 1.05, c.dx + r * 1.3, c.dy, c.dx, c.dy + r * .8)
          ..close();
        both(p);
        canvas.drawCircle(c + Offset(-r * .38, -r * .35), r * .12, white);
      case 6: // 도넛
        final ring = Path()
          ..fillType = PathFillType.evenOdd
          ..addOval(Rect.fromCircle(center: c, radius: r * .85))
          ..addOval(Rect.fromCircle(center: c, radius: r * .3));
        both(ring);
        final rng = math.Random(kind);
        for (var i = 0; i < 9; i++) {
          final a = i * math.pi * 2 / 9 + .3;
          final rr = r * (.45 + rng.nextDouble() * .25);
          canvas.save();
          canvas.translate(c.dx + math.cos(a) * rr, c.dy + math.sin(a) * rr);
          canvas.rotate(a * 2);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset.zero, width: r * .2, height: r * .07),
              Radius.circular(r * .04),
            ),
            Paint()..color = [Colors.white, const Color(0xFFFFE066), const Color(0xFF7BD3F7)][i % 3],
          );
          canvas.restore();
        }
      default: // 7 줄무늬 공
        final ball = Path()..addOval(Rect.fromCircle(center: c, radius: r * .78));
        canvas.drawPath(ball, fill);
        canvas.save();
        canvas.clipPath(ball);
        final st = Paint()
          ..color = Colors.white
          ..strokeWidth = r * .2;
        for (var i = -3; i <= 3; i++) {
          canvas.drawLine(
            c + Offset(i * r * .45 - r, -r),
            c + Offset(i * r * .45 + r, r),
            st,
          );
        }
        canvas.restore();
        canvas.drawPath(ball, edge);
    }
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
    final d = pot * .04;
    final m = Curves.easeIn.transform(seg(t, d, d + .7));
    // 아래로 내려앉으며 납작해진다 (위의 것이 더 많이 내려온다)
    return EndPose(
      offset: Offset(0, k * box.sh * .5 * m + box.sh * .12 * m),
      sx: 1 + m * .45,
      sy: 1 - m * .55,
      rot: math.sin((pot + k) * 1.7) * .15 * m,
      fade: m,
    );
  }
}
