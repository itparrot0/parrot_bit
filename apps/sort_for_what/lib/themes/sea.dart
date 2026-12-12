// 바닷속 테마: 물이 든 유리관 + 모래 받침, 바다 친구 8종. 어두운 배경이라 글자는 밝게.
// 게임 오버: 관의 물이 빠지고, 친구들이 기운 없이 기울며 가라앉은 뒤 바다의 불이 꺼진다.
import 'dart:math' as math;

import 'package:feature_puzzle_meta/feature_puzzle_meta.dart';
import 'package:flutter/material.dart';

import '../domain/sort.dart';
import 'sort_theme.dart';

class SeaTheme extends SortTheme {
  const SeaTheme();

  static const _def = SkinDef(
    id: 'sea',
    ko: '바닷속',
    en: 'Under the Sea',
    color: 0x2F7FC1,
  );

  @override
  SkinDef get def => _def;

  @override
  Color get text => Colors.white;
  @override
  Color get softText => const Color(0xCCDDEEFF);

  @override
  int get endingMs => 2400;

  static const _colors = [
    Color(0xFFFF8A2A), // 0 주황 흰띠 물고기
    Color(0xFFFFD43B), // 1 노랑 물고기
    Color(0xFFFF6FA8), // 2 분홍 불가사리
    Color(0xFFA66BFF), // 3 보라 해파리
    Color(0xFFF4EBDD), // 4 하양 조개
    Color(0xFF4DA3FF), // 5 파랑 복어
    Color(0xFFE8413C), // 6 빨강 게
    Color(0xFF3CC46A), // 7 초록 거북
  ];

  static Color _dark(Color c) => Color.lerp(c, Colors.black, .4)!;

  @override
  void paintBackground(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawRect(
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1C6EA8), Color(0xFF0B3558), Color(0xFF07243D)],
        ).createShader(r),
    );
    // 위에서 내려오는 빛줄기
    final ray = Paint()..color = const Color(0x12FFFFFF);
    for (var i = 0; i < 5; i++) {
      final x = size.width * (.1 + i * .22);
      canvas.drawPath(
        Path()
          ..moveTo(x, 0)
          ..lineTo(x + size.width * .08, 0)
          ..lineTo(x + size.width * .2, size.height * .75)
          ..lineTo(x + size.width * .05, size.height * .75)
          ..close(),
        ray,
      );
    }
    final rng = math.Random(9);
    final bubble = Paint()
      ..color = const Color(0x33FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.shortestSide * .004;
    for (var i = 0; i < 26; i++) {
      canvas.drawCircle(
        Offset(rng.nextDouble() * size.width, rng.nextDouble() * size.height),
        size.shortestSide * (.006 + rng.nextDouble() * .014),
        bubble,
      );
    }
    // 모래 언덕
    final sand = Path()..moveTo(0, size.height);
    for (var x = 0.0; x <= size.width; x += size.width / 20) {
      sand.lineTo(x, size.height * .93 + math.sin(x / size.width * 7) * size.height * .015);
    }
    sand
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(sand, Paint()..color = const Color(0xFFC9A86B));
  }

  @override
  void paintPot(
    Canvas canvas,
    PotBox box, {
    required bool selected,
    required bool done,
    double end = 0,
  }) {
    final c = box.base, pw = box.pw, sh = box.sh;
    final top = c.dy - potCap * sh - 14;
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(c.dx - pw / 2, top, pw, c.dy - top),
      Radius.circular(pw * .45),
    );
    // 물 (게임 오버 때 빠진다)
    final level = 1 - Curves.easeIn.transform(seg(end, 0, .55));
    if (level > 0) {
      final h = (c.dy - top - pw * .1) * level;
      canvas.save();
      canvas.clipRRect(body);
      canvas.drawRect(
        Rect.fromLTRB(c.dx - pw / 2, c.dy - h, c.dx + pw / 2, c.dy),
        Paint()..color = const Color(0x5574D7F2),
      );
      canvas.drawLine(
        Offset(c.dx - pw / 2, c.dy - h),
        Offset(c.dx + pw / 2, c.dy - h),
        Paint()
          ..color = const Color(0x88BFF0FF)
          ..strokeWidth = 4,
      );
      canvas.restore();
    }
    canvas.drawRRect(
      body,
      Paint()
        ..color = selected ? const Color(0xFFFFD84A) : const Color(0x99BFE6FF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected ? 8 : 4,
    );
    // 바위 받침
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(c.dx, c.dy + pw * .2), width: pw * 1.25, height: pw * .38),
        Radius.circular(pw * .19),
      ),
      Paint()..color = const Color(0xFF6E7F8C),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(c.dx - pw * .25, c.dy + pw * .12), width: pw * .4, height: pw * .14),
      Paint()..color = const Color(0x33FFFFFF),
    );
    if (done && end == 0) {
      // 완성: 관 위로 공기방울
      final b = Paint()
        ..color = const Color(0xCCFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3;
      for (var i = 0; i < 3; i++) {
        canvas.drawCircle(
          Offset(c.dx + (i - 1) * pw * .18, top - pw * (.15 + i * .18)),
          pw * (.06 + i * .02),
          b,
        );
      }
    }
  }

  @override
  void paintItem(Canvas canvas, int kind, Offset c, double r, {double fade = 0}) {
    drawFaded(
      canvas,
      Rect.fromCircle(center: c, radius: r * 1.6),
      fade * .8,
      const Color(0xFF8FA3B8),
      () => _creature(canvas, kind % 8, c, r),
    );
  }

  void _eye(Canvas canvas, Offset o, double r) {
    canvas.drawCircle(o, r, Paint()..color = Colors.white);
    canvas.drawCircle(o + Offset(r * .15, 0), r * .55, Paint()..color = const Color(0xFF1B1B1B));
  }

  void _creature(Canvas canvas, int kind, Offset c, double r) {
    final col = _colors[kind];
    final fill = Paint()..color = col;
    final edge = Paint()
      ..color = _dark(col)
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .08
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    void both(Path p) {
      canvas.drawPath(p, fill);
      canvas.drawPath(p, edge);
    }

    switch (kind) {
      case 0: // 주황 물고기 + 흰 띠
      case 1: // 노랑 물고기 (더 둥글고 높다)
        final tall = kind == 1;
        final bw = r * (tall ? 1.15 : 1.35), bh = r * (tall ? 1.15 : .85);
        final tail = Path()
          ..moveTo(c.dx + bw * .38, c.dy)
          ..lineTo(c.dx + bw * .78, c.dy - bh * .45)
          ..lineTo(c.dx + bw * .78, c.dy + bh * .45)
          ..close();
        both(tail);
        final body = Path()..addOval(Rect.fromCenter(center: c - Offset(r * .1, 0), width: bw, height: bh));
        canvas.drawPath(body, fill);
        if (!tall) {
          canvas.save();
          canvas.clipPath(body);
          canvas.drawRect(
            Rect.fromCenter(center: c + Offset(-r * .05, 0), width: r * .22, height: bh),
            Paint()..color = Colors.white,
          );
          canvas.restore();
        } else {
          both(Path()
            ..moveTo(c.dx - r * .3, c.dy - bh * .45)
            ..lineTo(c.dx, c.dy - bh * .75)
            ..lineTo(c.dx + r * .25, c.dy - bh * .4)
            ..close());
        }
        canvas.drawPath(body, edge);
        _eye(canvas, c + Offset(-bw * .3, -bh * .1), r * .14);
      case 2: // 불가사리
        both(starPath(c, r * .98, inner: .48));
        for (var i = 0; i < 5; i++) {
          final a = -math.pi / 2 + i * math.pi * 2 / 5;
          canvas.drawCircle(
            c + Offset(math.cos(a), math.sin(a)) * r * .5,
            r * .07,
            Paint()..color = Colors.white.withValues(alpha: .8),
          );
        }
      case 3: // 해파리
        for (var i = 0; i < 4; i++) {
          final x = c.dx + (i - 1.5) * r * .32;
          final p = Path()..moveTo(x, c.dy);
          for (var k = 1; k <= 3; k++) {
            p.quadraticBezierTo(
              x + (k.isOdd ? r * .14 : -r * .14),
              c.dy + (k - .5) * r * .28,
              x,
              c.dy + k * r * .28,
            );
          }
          canvas.drawPath(p, Paint()
            ..color = _dark(col)
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * .09
            ..strokeCap = StrokeCap.round);
        }
        final dome = Path()
          ..moveTo(c.dx - r * .85, c.dy + r * .05)
          ..arcToPoint(Offset(c.dx + r * .85, c.dy + r * .05), radius: Radius.circular(r * .85))
          ..close();
        both(dome);
        canvas.drawOval(
          Rect.fromCenter(center: c + Offset(-r * .3, -r * .45), width: r * .35, height: r * .18),
          Paint()..color = Colors.white.withValues(alpha: .6),
        );
      case 4: // 조개
        final p = Path()
          ..moveTo(c.dx, c.dy + r * .75)
          ..lineTo(c.dx - r * .95, c.dy - r * .05)
          ..arcToPoint(Offset(c.dx + r * .95, c.dy - r * .05), radius: Radius.circular(r * .98))
          ..close();
        both(p);
        final rib = Paint()
          ..color = const Color(0xFFC9B79F)
          ..strokeWidth = r * .07
          ..strokeCap = StrokeCap.round;
        for (var i = -2; i <= 2; i++) {
          canvas.drawLine(
            c + Offset(0, r * .7),
            c + Offset(i * r * .36, -r * .6 + i.abs() * r * .14),
            rib,
          );
        }
      case 5: // 복어
        final spike = Paint()
          ..color = _dark(col)
          ..strokeWidth = r * .08
          ..strokeCap = StrokeCap.round;
        for (var i = 0; i < 12; i++) {
          final a = i * math.pi / 6;
          canvas.drawLine(
            c + Offset(math.cos(a), math.sin(a)) * r * .7,
            c + Offset(math.cos(a), math.sin(a)) * r * .95,
            spike,
          );
        }
        both(Path()..addOval(Rect.fromCircle(center: c, radius: r * .74)));
        canvas.drawOval(
          Rect.fromCenter(center: c + Offset(0, r * .3), width: r * .9, height: r * .4),
          Paint()..color = const Color(0xFFDDEEFF),
        );
        _eye(canvas, c + Offset(-r * .28, -r * .18), r * .15);
        _eye(canvas, c + Offset(r * .22, -r * .18), r * .15);
      case 6: // 게
        final leg = Paint()
          ..color = _dark(col)
          ..strokeWidth = r * .09
          ..strokeCap = StrokeCap.round;
        for (final s in const [-1.0, 1.0]) {
          for (var i = 0; i < 3; i++) {
            canvas.drawLine(
              c + Offset(s * r * .45, r * (.05 + i * .15)),
              c + Offset(s * r * .95, r * (.25 + i * .22)),
              leg,
            );
          }
          // 집게
          final cl = c + Offset(s * r * .72, -r * .55);
          both(Path()..addOval(Rect.fromCircle(center: cl, radius: r * .26)));
          canvas.drawLine(cl, cl + Offset(s * r * .05, -r * .28), Paint()
            ..color = const Color(0xFFFDE8E8)
            ..strokeWidth = r * .08);
        }
        both(Path()..addOval(Rect.fromCenter(center: c + Offset(0, r * .1), width: r * 1.25, height: r * .85)));
        _eye(canvas, c + Offset(-r * .2, -r * .3), r * .12);
        _eye(canvas, c + Offset(r * .2, -r * .3), r * .12);
      default: // 7 거북
        final flip = Paint()..color = const Color(0xFF9BD67A);
        for (final o in const [Offset(-.62, -.4), Offset(.62, -.4), Offset(-.55, .45), Offset(.55, .45)]) {
          canvas.drawOval(Rect.fromCenter(center: c + o * r, width: r * .5, height: r * .3), flip);
        }
        canvas.drawCircle(c + Offset(0, -r * .82), r * .25, flip);
        final shell = Path()..addOval(Rect.fromCenter(center: c, width: r * 1.3, height: r * 1.4));
        both(shell);
        final hex = Paint()
          ..color = _dark(col)
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * .06;
        canvas.drawPath(starPath(c, r * .32, points: 3, inner: 1, rot: 0), hex);
        canvas.drawCircle(c, r * .28, hex);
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
    final d = pot * .03;
    final sink = Curves.easeOut.transform(seg(t, .15 + d, .65 + d));
    final side = (pot * 3 + k).isEven ? 1.0 : -1.0;
    return EndPose(
      offset: Offset(side * sink * box.pw * .08, sink * box.sh * .15),
      rot: side * sink * .55,
      sy: 1 - sink * .08,
      fade: seg(t, .35, .9),
    );
  }

  @override
  void paintEndingOverlay(Canvas canvas, Size board, double t) {
    // 불이 꺼진다: 판 밖까지 어둡게 덮는다
    final dark = seg(t, .5, 1);
    if (dark <= 0) return;
    final big = (Offset.zero & board).inflate(board.longestSide);
    canvas.drawRect(big, Paint()..color = Color.fromRGBO(2, 10, 20, .55 * dark));
  }
}
