// 수족관 테마 (기본 테마): 뚜껑 달린 원통 수족관 + 물고기 7종. 글자는 밝게.
// 평소에는 뚜껑이 열려 있고 (tank_top_open: 뚜껑을 테두리째 떼고 금색 띠 뒤쪽을 그려 넣은 입구),
// 다 차면 뚜껑(tank_lid: 파란 테두리 + 유리 + 손잡이)이 내려와 닫힌다.
// 그림 파일(assets/themes/aquarium/, 2026-12-12 손그림)을 쓰고, 못 읽었을 때만 코드로 그린 바닷속 그림을 쓴다.
//  - 수족관은 세 조각: 위(뚜껑·수면) / 가운데(물 한 줄 — 칸 수만큼 늘린다) / 아래(수초·모래·받침).
// 게임 오버: 물고기가 기운 없이 기울며 색을 잃고 가라앉은 뒤 불이 꺼진다.
import 'dart:math' as math;

import 'package:feature_puzzle_meta/feature_puzzle_meta.dart';
import 'package:flutter/material.dart';

import '../domain/sort.dart';
import 'sort_theme.dart';
import 'theme_art.dart';

class SeaTheme extends SortTheme {
  const SeaTheme();

  static const _def = SkinDef(
    id: 'sea', // 저장에 남는 id — 이름이 수족관으로 바뀌어도 그대로
    ko: '수족관',
    en: 'Aquarium',
    color: 0x2F7FC1,
    isDefault: true,
  );

  /// 그림 파일 ([loadThemeArt] 가 읽는다)
  static final art = ThemeArt('assets/themes/aquarium', {
    'bg': 'background.jpg',
    'top': 'tank_top.png',
    'topOpen': 'tank_top_open.png',
    'lid': 'tank_lid.png',
    'mid': 'tank_mid.png',
    'bottom': 'tank_bottom.png',
    for (var i = 0; i < maxKinds; i++) 'fish$i': 'fish_$i.png',
  });

  static const _fishFrames = 6;
  static const _frameMs = 180.0; // 한 프레임 시간 (6프레임 한 바퀴 약 1.1초)

  // 수족관 그림 안의 자리 (그림 픽셀, aquarium_full.png 기준 폭 704)
  static const _imgW = 704.0;
  static const _glassL = 56.0, _glassW = 591.0; // 유리 몸통 = 화분 폭 pw
  static const _topH = 440.0; // 위 조각 높이
  static const _botStart = 799.0, _botH = 609.0; // 아래 조각 (원본에서 잘라 낸 위치·높이)
  static const _floor = 1085.0; // 모래 윗면 = 물고기가 놓이는 바닥 (원본 기준)

  static const _surface = 330.0; // 수면 (위 조각 안)
  static const _lidH = 243.0; // 뚜껑 조각 높이 (위 조각의 맨 위부터, 폭은 같다)

  /// 바닥에서 수족관 맨 위까지, 화분 폭 배수: 맨 위 칸 바로 위가 수면.
  /// 평소엔 뚜껑이 열려 있어 (뚜껑 없는 입구) 들어 올린 물고기가 입구로 나온다. 다 차면 뚜껑이 내려와 닫힌다
  static double get _tankTop => potCap * .82 + .08 + _surface / _glassW;

  // 수족관은 받침이 좁아서 (몸통의 1.07배) 더 붙여 놓을 수 있다
  @override
  double get potSpan => art.ready ? 1.17 : 1.35;

  @override
  double get potHeadroom => art.ready ? _tankTop - potCap * .82 : 0;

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
    if (art.ready) {
      drawCover(canvas, art['bg'], size);
      // 위 글자가 잘 보이게 위쪽을 살짝 어둡게
      final r = Offset.zero & size;
      canvas.drawRect(
        r,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x66061C33), Color(0x00061C33), Color(0x00061C33), Color(0x33061C33)],
            stops: [0, .2, .8, 1],
          ).createShader(r),
      );
      return;
    }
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
    double doneT = 1,
  }) {
    if (art.ready) {
      _paintTank(canvas, box, selected: selected, done: done, end: end, doneT: doneT);
      return;
    }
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

  /// 그림 수족관: 고르면 노란 빛, 다 차면 맑은 빛과 반짝임이 수족관 둘레에
  void _paintTank(
    Canvas canvas,
    PotBox box, {
    required bool selected,
    required bool done,
    required double end,
    required double doneT,
  }) {
    final c = box.base, pw = box.pw;
    final s = pw / _glassW;
    final left = c.dx - (_glassL + _glassW / 2) * s, w = _imgW * s;
    final topY = c.dy - _tankTop * pw;
    final botY = c.dy - (_floor - _botStart) * s;
    final midTop = topY + _topH * s;
    final glass = RRect.fromRectAndRadius(
      Rect.fromLTRB(c.dx - pw * .56, topY + pw * .02, c.dx + pw * .56, c.dy + pw * .5),
      Radius.circular(pw * .3),
    );
    if (selected || (done && end == 0)) {
      canvas.drawRRect(
        glass,
        Paint()
          ..color = selected ? const Color(0xEEFFE04A) : const Color(0xAAE6FFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = pw * .12
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, pw * .07),
      );
    }
    // 다 차서 뚜껑이 다 내려왔으면 닫힌 그림, 아니면 열린 그림 (+ 내려오는 뚜껑)
    final closed = done && doneT >= 1;
    final top = art[closed ? 'top' : 'topOpen'], mid = art['mid'], bottom = art['bottom'];
    // 가운데 물을 먼저 (위·아래 조각과 1px 겹쳐 이음매를 숨긴다)
    drawPart(
      canvas,
      mid,
      Rect.fromLTWH(0, 2, _imgW, mid.height - 4.0),
      Rect.fromLTRB(left, midTop - 1, left + w, botY + 1),
    );
    drawPart(canvas, top, Rect.fromLTWH(0, 0, _imgW, _topH), Rect.fromLTWH(left, topY, w, _topH * s));
    drawPart(canvas, bottom, Rect.fromLTWH(0, 0, _imgW, _botH), Rect.fromLTWH(left, botY, w, _botH * s));
    if (done && !closed && doneT > 0) {
      // 뚜껑이 위에서 내려와 통통 튀며 닫힌다
      final drop = (1 - Curves.bounceOut.transform(doneT)) * pw * .9;
      drawPart(
        canvas,
        art['lid'],
        const Rect.fromLTWH(0, 0, _imgW, _lidH),
        Rect.fromLTWH(left, topY - drop, w, _lidH * s),
      );
    }
    if (done && end == 0) {
      final star = Paint()..color = const Color(0xF0FFFFFF);
      for (final (dx, dy, k) in const [(-.62, .1, .1), (.6, .35, .08), (-.5, -.12, .06)]) {
        canvas.drawPath(
          starPath(Offset(c.dx + dx * pw, topY + dy * pw), pw * k, points: 4, inner: .35),
          star,
        );
      }
    }
  }

  @override
  void paintItem(Canvas canvas, int kind, Offset c, double r, {double fade = 0, int seed = 0}) {
    if (art.ready) {
      final img = art['fish${kind % maxKinds}'];
      // 물고기 그림 = 가로 [_fishFrames]칸 (꼬리를 흔드는 6프레임). 하나하나 엇갈리게, 게임 오버 땐 멈춘다
      final phase = (seed * 0.37) % 1;
      final t = fade > 0 ? 0.0 : SortTheme.animMs / _frameMs + phase * _fishFrames;
      final f = t.floor() % _fishFrames;
      final bob = fade > 0 ? 0.0 : math.sin((SortTheme.animMs / 900 + phase) * math.pi * 2) * r * .05;
      final cw = img.width / _fishFrames, chh = img.height.toDouble();
      final box = Rect.fromCenter(center: c + Offset(0, bob), width: r * 2.6, height: r * 2.1);
      final sc = math.min(box.width / cw, box.height / chh);
      drawFaded(
        canvas,
        box.inflate(r * .2),
        fade * .8,
        const Color(0xFF8FA3B8),
        () => drawPart(
          canvas,
          img,
          Rect.fromLTWH(f * cw, 0, cw, chh),
          Rect.fromCenter(center: box.center, width: cw * sc, height: chh * sc),
        ),
      );
      return;
    }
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
